import 'dart:typed_data';

import '../entities/captured_frame.dart';
import '../entities/detection_result.dart';
import '../entities/rectified_image.dart';

abstract interface class DocumentScanner {
  Future<DetectionResult> detect(CapturedFrame frame);

  Future<RectifiedImage> rectify(
    Uint8List imageBytes,
    DocumentQuad quad, {
    int? outputWidth,
    int? outputHeight,
  });
}
