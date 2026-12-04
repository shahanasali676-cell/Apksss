import 'document_quad.dart';

enum DocumentType { document, book, idCard, whiteboard, receipt, businessCard, qr, unknown }

enum DetectionSource { native, fallback, manual }

enum CaptureHint { moveCloser, holdSteady, tooDark, reduceGlare, none }

class DetectionResult {
  const DetectionResult({
    required this.quad,
    required this.confidence,
    this.pageType = DocumentType.unknown,
    this.source = DetectionSource.native,
    this.hint = CaptureHint.none,
  });

  const DetectionResult.none({
    this.confidence = 0,
    this.pageType = DocumentType.unknown,
    this.source = DetectionSource.native,
    this.hint = CaptureHint.moveCloser,
  }) : quad = null;

  final DocumentQuad? quad;
  final double confidence;
  final DocumentType pageType;
  final DetectionSource source;
  final CaptureHint hint;
}
