import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/spacing/spacing.dart';
import '../../domain/entities/captured_frame.dart';
import '../../domain/entities/detection_result.dart';
import '../../domain/entities/document_quad.dart';
import '../../domain/services/stable_quad_filter.dart';
import '../../platform/platform_document_scanner.dart';
import '../crop/crop_screen.dart';
import '../enhance/enhance_screen.dart';
import '../export/export_screen.dart';

final documentScannerProvider = Provider<PlatformDocumentScanner>(
  (ref) => PlatformDocumentScanner(),
);

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  CameraController? _controller;
  Future<void>? _initializeFuture;
  bool _processing = false;
  bool _detectionPaused = false;
  DateTime _lastDetection = DateTime.fromMillisecondsSinceEpoch(0);
  DetectionResult? _detection;
  final StableQuadFilter _filter = StableQuadFilter();
  final List<Uint8List> _pages = [];
  final List<Uint8List> _originalPages = [];
  bool _batchMode = false;
  FlashMode _flashMode = FlashMode.auto;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializeFuture = _initialize();
  }

  Future<void> _initialize() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera was found on this device.');
      final camera = cameras.where((item) {
        return item.lensDirection == CameraLensDirection.back;
      }).firstOrNull ?? cameras.first;
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );
      _controller = controller;
      await controller.initialize();
      await controller.startImageStream(_onFrame);
      if (!mounted) return;
      setState(() {});
    } on CameraException catch (error) {
      if (mounted) setState(() => _error = error.description ?? error.code);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_processing || _detectionPaused) return;
    final now = DateTime.now();
    if (now.difference(_lastDetection) < const Duration(milliseconds: 80)) return;
    _lastDetection = now;
    _processing = true;
    try {
      final frame = _toFrame(image);
      final result = await ref.read(documentScannerProvider).detect(frame);
      final smoothed = _filter.update(result.quad);
      if (!mounted) return;
      setState(() {
        _detection = DetectionResult(
          quad: smoothed,
          confidence: result.confidence,
          pageType: result.pageType,
          source: result.source,
          hint: result.hint,
        );
      });
    } finally {
      _processing = false;
    }
  }

  CapturedFrame _toFrame(CameraImage image) {
    final plane = image.planes.first;
    final bytes = plane.bytes;
    if (Platform.isIOS) {
      return CapturedFrame(
        bytes: bytes,
        width: image.width,
        height: image.height,
        sourceFormat: 'bgra',
      );
    }
    final output = Uint8List(image.width * image.height);
    final pixelStride = plane.bytesPerPixel ?? 1;
    final rowStride = plane.bytesPerRow ?? image.width;
    for (var y = 0; y < image.height; y++) {
      final sourceStart = y * rowStride;
      final targetStart = y * image.width;
      for (var x = 0; x < image.width; x++) {
        final index = sourceStart + x * pixelStride;
        output[targetStart + x] = index < bytes.length ? bytes[index] : 0;
      }
    }
    return CapturedFrame(
      bytes: output,
      width: image.width,
      height: image.height,
      sourceFormat: 'gray',
    );
  }

  Future<void> _cycleFlash() async {
    final next = switch (_flashMode) {
      FlashMode.auto => FlashMode.always,
      FlashMode.always => FlashMode.torch,
      FlashMode.torch => FlashMode.off,
      _ => FlashMode.auto,
    };
    await _controller?.setFlashMode(next);
    if (mounted) setState(() => _flashMode = next);
  }

  IconData get _flashIcon => switch (_flashMode) {
        FlashMode.always => Icons.flash_on_rounded,
        FlashMode.torch => Icons.flashlight_on_rounded,
        FlashMode.off => Icons.flash_off_rounded,
        _ => Icons.flash_auto_rounded,
      };

  Future<void> _importFromGallery() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    final decoded = img.decodeImage(bytes);
    final result = await ref.read(documentScannerProvider).detect(
          CapturedFrame(
            bytes: bytes,
            width: decoded?.width ?? 1,
            height: decoded?.height ?? 1,
            sourceFormat: 'jpeg',
          ),
        );
    if (!mounted) return;
    final cropped = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute<Uint8List>(
        builder: (_) => CropScreen(
          imageBytes: bytes,
          initialQuad: result.quad,
          imageWidth: decoded?.width ?? 1,
          imageHeight: decoded?.height ?? 1,
          returnResult: _batchMode,
        ),
      ),
    );
    if (_batchMode && cropped != null) {
      setState(() {
        _pages.add(cropped);
        _originalPages.add(bytes);
      });
    }
  }

  Future<void> _finishBatch() async {
    if (_pages.isEmpty) return;
    final choice = await showExportChoiceSheet(context);
    if (choice == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExportScreen(
          title: 'Batch scan',
          imageBytes: List<Uint8List>.from(_pages),
          originalBytes: List<Uint8List>.from(_originalPages),
          initialChoice: choice,
        ),
      ),
    );
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isTakingPicture) return;
    setState(() => _detectionPaused = true);
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);
      final result = await ref.read(documentScannerProvider).detect(
            CapturedFrame(
              bytes: bytes,
              width: decoded?.width ?? 1,
              height: decoded?.height ?? 1,
              sourceFormat: 'jpeg',
            ),
          );
      if (!mounted) return;
      final cropped = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute<Uint8List>(
          builder: (_) => CropScreen(
            imageBytes: bytes,
            initialQuad: result.quad,
            imageWidth: decoded?.width ?? 1,
            imageHeight: decoded?.height ?? 1,
            returnResult: _batchMode,
          ),
        ),
      );
      if (_batchMode && cropped != null) {
        setState(() {
          _pages.add(cropped);
          _originalPages.add(bytes);
        });
      }
    } finally {
      if (mounted) setState(() => _detectionPaused = false);
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      controller.stopImageStream().catchError((_) {});
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initializeFuture,
        builder: (context, snapshot) {
          if (_error != null) return _CameraError(message: _error!);
          if (snapshot.connectionState != ConnectionState.done ||
              _controller == null ||
              !_controller!.value.isInitialized) {
            return const Center(child: CircularProgressIndicator());
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: _controller!.value.aspectRatio,
                  child: CameraPreview(_controller!),
                ),
              ),
              CustomPaint(
                painter: _QuadPainter(
                  quad: _detection?.quad,
                  confidence: _detection?.confidence ?? 0,
                  frameWidth: _controller!.value.previewSize?.width ?? 1,
                  frameHeight: _controller!.value.previewSize?.height ?? 1,
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(Spacing.sm),
                      child: Row(
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'Close camera',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                          const Spacer(),
                          IconButton.filledTonal(
                            tooltip: 'Flash',
                            onPressed: _cycleFlash,
                            icon: Icon(_flashIcon),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    _Hint(hint: _detection?.hint ?? CaptureHint.none),
                    if (_batchMode)
                      Padding(
                        padding: const EdgeInsets.only(top: Spacing.xs),
                        child: Text(
                          '${_pages.length} page${_pages.length == 1 ? '' : 's'}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    const Spacer(),
                    if (_batchMode && _pages.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Spacing.sm),
                        child: FilledButton.icon(
                          onPressed: _finishBatch,
                          icon: const Icon(Icons.check_rounded),
                          label: Text('Create PDF from ${_pages.length} pages'),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          tooltip: 'Import from gallery',
                          onPressed: _importFromGallery,
                          iconSize: 28,
                          color: Colors.white,
                          icon: const Icon(Icons.photo_library_outlined),
                        ),
                        Semantics(
                          button: true,
                          label: 'Capture document',
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _capture,
                            child: Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 4),
                              ),
                              padding: const EdgeInsets.all(5),
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _batchMode ? 'Exit batch mode' : 'Batch mode',
                          onPressed: () => setState(() => _batchMode = !_batchMode),
                          iconSize: 28,
                          color: _batchMode ? const Color(0xFF35D07F) : Colors.white,
                          icon: Icon(
                            _batchMode ? Icons.layers_rounded : Icons.layers_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.lg),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.hint});
  final CaptureHint hint;

  @override
  Widget build(BuildContext context) {
    final text = switch (hint) {
      CaptureHint.moveCloser => 'Move closer',
      CaptureHint.holdSteady => 'Hold steady',
      CaptureHint.tooDark => 'Too dark',
      CaptureHint.reduceGlare => 'Reduce glare',
      CaptureHint.none => 'Finding page…',
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: Container(
        key: ValueKey(text),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter({
    required this.quad,
    required this.confidence,
    required this.frameWidth,
    required this.frameHeight,
  });

  final DocumentQuad? quad;
  final double confidence;
  final int frameWidth;
  final int frameHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final current = quad;
    if (current == null || confidence < 0.15) return;
    final points = current.points.map((point) {
      return Offset(
        point.x / frameWidth * size.width,
        point.y / frameHeight * size.height,
      );
    }).toList();
    final path = Path()..addPolygon(points, true);
    final color = confidence >= 0.55 ? const Color(0xFF35D07F) : const Color(0xFFFFB020);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _QuadPainter oldDelegate) {
    return oldDelegate.quad != quad || oldDelegate.confidence != confidence;
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, size: 56),
            const SizedBox(height: Spacing.md),
            Text('Camera unavailable', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: Spacing.xs),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: Spacing.md),
            FilledButton(onPressed: () {}, child: const Text('Open settings')),
          ],
        ),
      ),
    );
  }
}
