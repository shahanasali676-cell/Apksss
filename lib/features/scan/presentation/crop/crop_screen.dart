import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/design/spacing/spacing.dart';
import '../../domain/entities/captured_frame.dart';
import '../../domain/entities/document_quad.dart';
import '../../domain/services/perspective_rectifier.dart';
import '../camera/camera_screen.dart';
import '../enhance/enhance_screen.dart';

class CropScreen extends ConsumerStatefulWidget {
  const CropScreen({
    super.key,
    required this.imageBytes,
    required this.initialQuad,
    required this.imageWidth,
    required this.imageHeight,
    this.returnResult = false,
  });

  final Uint8List imageBytes;
  final DocumentQuad? initialQuad;
  final int imageWidth;
  final int imageHeight;
  final bool returnResult;

  @override
  ConsumerState<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends ConsumerState<CropScreen> {
  final PerspectiveRectifier _rectifier = const PerspectiveRectifier();
  List<QuadPoint> _points = const [];
  int? _activeCorner;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _points = _initialPoints();
  }

  List<QuadPoint> _initialPoints() {
    final quad = widget.initialQuad;
    if (quad == null) {
      return [
        QuadPoint(0, 0),
        QuadPoint(widget.imageWidth.toDouble(), 0),
        QuadPoint(widget.imageWidth.toDouble(), widget.imageHeight.toDouble()),
        QuadPoint(0, widget.imageHeight.toDouble()),
      ];
    }
    return quad.points;
  }

  void _resetTo(QuadPoint topLeft, QuadPoint topRight, QuadPoint bottomRight,
      QuadPoint bottomLeft) {
    setState(() {
      _points = [topLeft, topRight, bottomRight, bottomLeft];
      _activeCorner = null;
    });
  }

  Future<void> _redetect() async {
    setState(() => _processing = true);
    try {
      final result = await ref.read(documentScannerProvider).detect(
            CapturedFrame(
              bytes: widget.imageBytes,
              width: widget.imageWidth,
              height: widget.imageHeight,
              sourceFormat: 'jpeg',
            ),
          );
      if (!mounted) return;
      final quad = result.quad;
      if (quad != null) _resetTo(quad.topLeft, quad.topRight, quad.bottomRight, quad.bottomLeft);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _apply() async {
    setState(() => _processing = true);
    try {
      final quad = DocumentQuad(
        topLeft: _points[0],
        topRight: _points[1],
        bottomRight: _points[2],
        bottomLeft: _points[3],
      );
      final result = await _rectifier.rectify(widget.imageBytes, quad);
      if (!mounted) return;
      if (widget.returnResult) {
        final enhanced = await Navigator.of(context).push<Uint8List>(
          MaterialPageRoute<Uint8List>(
            builder: (_) => EnhanceScreen(
              originalBytes: [widget.imageBytes],
              rectifiedBytes: [result.bytes],
              returnOnly: true,
            ),
          ),
        );
        if (!mounted || enhanced == null) return;
        Navigator.of(context).pop(enhanced);
      } else {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EnhanceScreen(
              originalBytes: [widget.imageBytes],
              rectifiedBytes: [result.bytes],
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _updateCorner(Offset local, double scale) {
    final index = _activeCorner;
    if (index == null) return;
    final x = (local.dx / scale).clamp(0.0, widget.imageWidth.toDouble());
    final y = (local.dy / scale).clamp(0.0, widget.imageHeight.toDouble());
    setState(() {
      _points = [..._points]..[index] = QuadPoint(x, y);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Adjust edges'),
        actions: [
          TextButton(
            onPressed: _processing ? null : _redetect,
            child: const Text('Re-detect'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale = math.min(
                  constraints.maxWidth / widget.imageWidth,
                  constraints.maxHeight / widget.imageHeight,
                );
                final width = widget.imageWidth * scale;
                final height = widget.imageHeight * scale;
                return Center(
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) {
                        final corner = _nearestCorner(details.localPosition, scale);
                        setState(() => _activeCorner = corner);
                      },
                      onPanStart: (details) {
                        final corner = _nearestCorner(details.localPosition, scale);
                        setState(() => _activeCorner = corner);
                      },
                      onPanUpdate: (details) => _updateCorner(details.localPosition, scale),
                      onPanEnd: (_) => setState(() => _activeCorner = null),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(widget.imageBytes, fit: BoxFit.fill),
                          CustomPaint(
                            painter: _CropPainter(
                              points: _points,
                              scale: scale,
                              activeCorner: _activeCorner,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _processing
                          ? null
                          : () => _resetTo(
                                QuadPoint(0, 0),
                                QuadPoint(widget.imageWidth.toDouble(), 0),
                                QuadPoint(widget.imageWidth.toDouble(), widget.imageHeight.toDouble()),
                                QuadPoint(0, widget.imageHeight.toDouble()),
                              ),
                      child: const Text('Full image'),
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _processing ? null : _apply,
                      icon: _processing
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: const Text('Apply crop'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  int? _nearestCorner(Offset position, double scale) {
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < _points.length; i++) {
      final corner = Offset(_points[i].x * scale, _points[i].y * scale);
      final distance = (corner - position).distance;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return bestDistance <= 56 ? best : null;
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter({
    required this.points,
    required this.scale,
    required this.activeCorner,
  });

  final List<QuadPoint> points;
  final double scale;
  final int? activeCorner;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length != 4) return;
    final polygon = Path()
      ..moveTo(points[0].x * scale, points[0].y * scale)
      ..lineTo(points[1].x * scale, points[1].y * scale)
      ..lineTo(points[2].x * scale, points[2].y * scale)
      ..lineTo(points[3].x * scale, points[3].y * scale)
      ..close();
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      polygon,
    );
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: 0.56));
    canvas.drawPath(
      polygon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF35D07F),
    );
    for (var i = 0; i < points.length; i++) {
      final center = Offset(points[i].x * scale, points[i].y * scale);
      canvas.drawCircle(
        center,
        i == activeCorner ? 13 : 10,
        Paint()..color = const Color(0xFF35D07F),
      );
      canvas.drawCircle(
        center,
        i == activeCorner ? 13 : 10,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.activeCorner != activeCorner;
  }
}
