import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../domain/entities/captured_frame.dart';
import '../domain/entities/detection_result.dart';
import '../domain/entities/document_quad.dart';
import '../domain/entities/rectified_image.dart';
import '../domain/repositories/document_scanner.dart';
import '../domain/services/perspective_rectifier.dart';

class PlatformDocumentScanner implements DocumentScanner {
  PlatformDocumentScanner({
    MethodChannel? channel,
    PerspectiveRectifier? rectifier,
  })  : _channel = channel ?? const MethodChannel('scanpro/document_detector'),
        _rectifier = rectifier ?? const PerspectiveRectifier();

  final MethodChannel _channel;
  final PerspectiveRectifier _rectifier;

  @override
  Future<DetectionResult> detect(CapturedFrame frame) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'detect',
        {
          'bytes': frame.bytes,
          'width': frame.width,
          'height': frame.height,
          'sourceFormat': frame.sourceFormat,
        },
      );
      if (result == null) return const DetectionResult.none();
      final rawQuad = Map<String, Object?>.from(result['quad']! as Map);
      final quad = DocumentQuad.fromJson(rawQuad);
      final confidence = (result['confidence']! as num).toDouble().clamp(0.0, 1.0);
      return DetectionResult(
        quad: quad,
        confidence: confidence,
        pageType: _pageType(result['pageType'] as String?),
        source: DetectionSource.native,
        hint: _hint(result['hint'] as String?),
      );
    } on MissingPluginException {
      return _fallback(frame);
    } on PlatformException {
      return _fallback(frame);
    }
  }

  @override
  Future<RectifiedImage> rectify(
    Uint8List imageBytes,
    DocumentQuad quad, {
    int? outputWidth,
    int? outputHeight,
  }) {
    return _rectifier.rectify(
      imageBytes,
      quad,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
    );
  }

  DetectionResult _fallback(CapturedFrame frame) {
    if (frame.bytes.length < frame.width * frame.height) {
      return const DetectionResult.none();
    }
    final samples = <int>[];
    final borderStep = mathMax(1, frame.height ~/ 40);
    for (var y = 0; y < frame.height; y += borderStep) {
      for (var x = 0; x < frame.width; x += borderStep) {
        samples.add(frame.bytes[y * frame.width + x]);
      }
    }
    if (samples.isEmpty) return const DetectionResult.none();
    final mean = samples.reduce((a, b) => a + b) / samples.length;
    var variance = 0.0;
    for (final sample in samples) {
      variance += (sample - mean) * (sample - mean);
    }
    final deviation = math.sqrt(variance / samples.length);
    final threshold = math.max(22, mean + deviation * 1.45);
    var minX = frame.width;
    var minY = frame.height;
    var maxX = 0;
    var maxY = 0;
    var matches = 0;
    for (var y = 0; y < frame.height; y += 2) {
      for (var x = 0; x < frame.width; x += 2) {
        final value = frame.bytes[y * frame.width + x];
        if ((value - mean).abs() >= threshold) {
          minX = x < minX ? x : minX;
          minY = y < minY ? y : minY;
          maxX = x > maxX ? x : maxX;
          maxY = y > maxY ? y : maxY;
        }
        matches++;
      }
    }
    if (matches == 0 || maxX <= minX || maxY <= minY) {
      return const DetectionResult.none();
    }
    final quad = DocumentQuad(
      topLeft: QuadPoint(minX.toDouble(), minY.toDouble()),
      topRight: QuadPoint(maxX.toDouble(), minY.toDouble()),
      bottomRight: QuadPoint(maxX.toDouble(), maxY.toDouble()),
      bottomLeft: QuadPoint(minX.toDouble(), maxY.toDouble()),
    );
    final areaRatio = quad.area / (frame.width * frame.height);
    if (areaRatio < 0.05) return const DetectionResult.none();
    return DetectionResult(
      quad: quad,
      confidence: 0.28,
      source: DetectionSource.fallback,
      hint: CaptureHint.holdSteady,
    );
  }

  DocumentType _pageType(String? value) => switch (value) {
        'document' => DocumentType.document,
        'book' => DocumentType.book,
        'idCard' => DocumentType.idCard,
        'whiteboard' => DocumentType.whiteboard,
        'receipt' => DocumentType.receipt,
        'businessCard' => DocumentType.businessCard,
        'qr' => DocumentType.qr,
        _ => DocumentType.unknown,
      };

  CaptureHint _hint(String? value) => switch (value) {
        'moveCloser' => CaptureHint.moveCloser,
        'holdSteady' => CaptureHint.holdSteady,
        'tooDark' => CaptureHint.tooDark,
        'reduceGlare' => CaptureHint.reduceGlare,
        _ => CaptureHint.none,
      };
}

