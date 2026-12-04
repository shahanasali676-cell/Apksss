import 'dart:math' as math;

import 'document_quad.dart';

/// Pure geometry used by both the preview detector and manual crop editor.
abstract final class QuadGeometry {
  static double clamp01(double value) => value.clamp(0.0, 1.0);

  static bool isValid(DocumentQuad quad, {double minArea = 0.01}) {
    if (!quad.isConvex) return false;
    if (quad.area < minArea) return false;
    final sides = <double>[
      quad.topLeft.distanceTo(quad.topRight),
      quad.topRight.distanceTo(quad.bottomRight),
      quad.bottomRight.distanceTo(quad.bottomLeft),
      quad.bottomLeft.distanceTo(quad.topLeft),
    ];
    if (sides.any((side) => side < 12)) return false;
    return sides[0] > 0 && sides[1] > 0 && sides[2] > 0 && sides[3] > 0;
  }

  static double normalizedArea(DocumentQuad quad, int width, int height) {
    if (width <= 0 || height <= 0) return 0;
    return quad.area / (width * height);
  }

  static double edgeSimilarity(DocumentQuad previous, DocumentQuad current) {
    var total = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = previous.points[i];
      final b = current.points[i];
      total += math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));
    }
    return total / 4;
  }

  static DocumentQuad orderClockwise(List<QuadPoint> points) {
    if (points.length != 4) {
      throw ArgumentError.value(points.length, 'points.length', 'must be four');
    }
    final center = QuadPoint(
      points.map((p) => p.x).reduce((a, b) => a + b) / 4,
      points.map((p) => p.y).reduce((a, b) => a + b) / 4,
    );
    final sorted = [...points]..sort((a, b) {
        final angleA = math.atan2(a.y - center.y, a.x - center.x);
        final angleB = math.atan2(b.y - center.y, b.x - center.x);
        return angleA.compareTo(angleB);
      });
    // Rotate to the point closest to the origin, then make the winding
    // clockwise in screen coordinates.
    var start = 0;
    var best = double.infinity;
    for (var i = 0; i < sorted.length; i++) {
      final score = sorted[i].x + sorted[i].y;
      if (score < best) {
        best = score;
        start = i;
      }
    }
    final ordered = List.generate(4, (i) => sorted[(start + i) % 4]);
    final area = _signedArea(ordered);
    final quad = DocumentQuad(
      topLeft: ordered[0],
      topRight: ordered[1],
      bottomRight: ordered[2],
      bottomLeft: ordered[3],
    );
    return area > 0 ? _reverse(quad) : quad;
  }

  static DocumentQuad _reverse(DocumentQuad quad) => DocumentQuad(
        topLeft: quad.topLeft,
        topRight: quad.bottomLeft,
        bottomRight: quad.bottomRight,
        bottomLeft: quad.topRight,
      );

  static double _signedArea(List<QuadPoint> p) {
    var area = 0.0;
    for (var i = 0; i < p.length; i++) {
      final a = p[i];
      final b = p[(i + 1) % p.length];
      area += a.x * b.y - b.x * a.y;
    }
    return area / 2;
  }
}
