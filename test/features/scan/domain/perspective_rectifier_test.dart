import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:scanpro/features/scan/domain/entities/document_quad.dart';
import 'package:scanpro/features/scan/domain/services/perspective_rectifier.dart';

void main() {
  test('rectifies a skewed page into a readable image', () async {
    final source = img.Image(width: 120, height: 160);
    img.fill(source, color: img.ColorRgba8(245, 245, 240, 255));
    final bytes = Uint8List.fromList(img.encodeJpg(source));
    final quad = DocumentQuad(
      topLeft: const QuadPoint(12, 8),
      topRight: const QuadPoint(108, 18),
      bottomRight: const QuadPoint(102, 148),
      bottomLeft: const QuadPoint(5, 136),
    );

    final result = await const PerspectiveRectifier().rectify(bytes, quad);
    expect(result.outputWidth, greaterThan(80));
    expect(result.outputHeight, greaterThan(100));
    expect(result.bytes, isNotEmpty);
    final decoded = img.decodeImage(result.bytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, result.outputWidth);
  });
}
