import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../entities/document_quad.dart';
import '../entities/rectified_image.dart';

/// Perspective correction using an inverse homography and bilinear sampling.
///
/// Inverse mapping avoids holes in the output when the source page is skewed.
class PerspectiveRectifier {
  const PerspectiveRectifier();

  Future<RectifiedImage> rectify(
    Uint8List bytes,
    DocumentQuad quad, {
    int? outputWidth,
    int? outputHeight,
  }) async {
    final source = img.decodeImage(bytes);
    if (source == null) {
      throw const FormatException('The captured image could not be decoded.');
    }
    final topWidth = quad.topLeft.distanceTo(quad.topRight);
    final bottomWidth = quad.bottomLeft.distanceTo(quad.bottomRight);
    final leftHeight = quad.topLeft.distanceTo(quad.bottomLeft);
    final rightHeight = quad.topRight.distanceTo(quad.bottomRight);
    final averageWidth = (topWidth + bottomWidth) / 2;
    final averageHeight = (leftHeight + rightHeight) / 2;
    final aspect = (averageWidth / math.max(averageHeight, 1)).clamp(0.2, 5.0);
    final width = outputWidth ?? math.max(1, averageWidth.round());
    final height = outputHeight ?? math.max(1, (width / aspect).round());

    final coefficients = _solveHomography(
      destinationWidth: width.toDouble(),
      destinationHeight: height.toDouble(),
      source: quad,
    );
    final output = img.Image(width: width, height: height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final denominator = coefficients[6] * x + coefficients[7] * y + 1;
        final sourceX =
            (coefficients[0] * x + coefficients[1] * y + coefficients[2]) / denominator;
        final sourceY =
            (coefficients[3] * x + coefficients[4] * y + coefficients[5]) / denominator;
        final color = _sampleBilinear(source, sourceX, sourceY);
        output.setPixelRgba(x, y, color[0], color[1], color[2], color[3]);
      }
    }
    final encoded = Uint8List.fromList(img.encodeJpg(output, quality: 94));
    return RectifiedImage(
      bytes: encoded,
      width: source.width,
      height: source.height,
      outputWidth: width,
      outputHeight: height,
    );
  }

  List<int> _sampleBilinear(img.Image source, double x, double y) {
    if (x < 0 || y < 0 || x >= source.width - 1 || y >= source.height - 1) {
      final px = x.clamp(0, source.width - 1).round();
      final py = y.clamp(0, source.height - 1).round();
      final pixel = source.getPixel(px, py);
      return [pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt(), pixel.a.toInt()];
    }
    final x0 = x.floor();
    final y0 = y.floor();
    final dx = x - x0;
    final dy = y - y0;
    final p00 = source.getPixel(x0, y0);
    final p10 = source.getPixel(x0 + 1, y0);
    final p01 = source.getPixel(x0, y0 + 1);
    final p11 = source.getPixel(x0 + 1, y0 + 1);
    return List.generate(4, (index) {
      final top = p00[index] * (1 - dx) + p10[index] * dx;
      final bottom = p01[index] * (1 - dx) + p11[index] * dx;
      return (top * (1 - dy) + bottom * dy).round();
    });
  }

  List<double> _solveHomography({
    required double destinationWidth,
    required double destinationHeight,
    required DocumentQuad source,
  }) {
    final destination = <QuadPoint>[
      const QuadPoint(0, 0),
      QuadPoint(destinationWidth, 0),
      QuadPoint(destinationWidth, destinationHeight),
      QuadPoint(0, destinationHeight),
    ];
    final matrix = List.generate(8, (_) => List<double>.filled(9, 0));
    for (var i = 0; i < 4; i++) {
      final x = destination[i].x;
      final y = destination[i].y;
      final u = source.points[i].x;
      final v = source.points[i].y;
      final row = i * 2;
      matrix[row] = [x, y, 1, 0, 0, 0, -u * x, -u * y, u];
      matrix[row + 1] = [0, 0, 0, x, y, 1, -v * x, -v * y, v];
    }
    final solution = _gaussianSolve(matrix);
    return [...solution, 1];
  }

  List<double> _gaussianSolve(List<List<double>> matrix) {
    for (var pivot = 0; pivot < 8; pivot++) {
      var best = pivot;
      for (var row = pivot + 1; row < 8; row++) {
        if (matrix[row][pivot].abs() > matrix[best][pivot].abs()) best = row;
      }
      final swap = matrix[pivot];
      matrix[pivot] = matrix[best];
      matrix[best] = swap;
      if (matrix[pivot][pivot].abs() < 1e-10) {
        throw const FormatException('The page corners are degenerate.');
      }
      final divisor = matrix[pivot][pivot];
      for (var column = pivot; column < 9; column++) {
        matrix[pivot][column] /= divisor;
      }
      for (var row = 0; row < 8; row++) {
        if (row == pivot) continue;
        final factor = matrix[row][pivot];
        for (var column = pivot; column < 9; column++) {
          matrix[row][column] -= factor * matrix[pivot][column];
        }
      }
    }
    return List.generate(8, (row) => matrix[row][8]);
  }
}
