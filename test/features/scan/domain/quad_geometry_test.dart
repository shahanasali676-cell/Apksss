import 'package:flutter_test/flutter_test.dart';
import 'package:scanpro/features/scan/domain/entities/document_quad.dart';
import 'package:scanpro/features/scan/domain/entities/quad_geometry.dart';

void main() {
  group('QuadGeometry', () {
    test('accepts a convex page and rejects a degenerate quad', () {
      final valid = DocumentQuad(
        topLeft: const QuadPoint(10, 10),
        topRight: const QuadPoint(110, 10),
        bottomRight: const QuadPoint(110, 210),
        bottomLeft: const QuadPoint(10, 210),
      );
      final invalid = DocumentQuad(
        topLeft: const QuadPoint(10, 10),
        topRight: const QuadPoint(110, 10),
        bottomRight: const QuadPoint(10, 210),
        bottomLeft: const QuadPoint(110, 210),
      );
      expect(QuadGeometry.isValid(valid), isTrue);
      expect(QuadGeometry.isValid(invalid), isFalse);
    });

    test('orders arbitrary points clockwise from the top-left', () {
      final ordered = QuadGeometry.orderClockwise(const [
        QuadPoint(100, 200),
        QuadPoint(20, 10),
        QuadPoint(120, 10),
        QuadPoint(20, 200),
      ]);
      expect(ordered.topLeft.x, 20);
      expect(ordered.topLeft.y, 10);
      expect(ordered.topRight.x, 120);
      expect(ordered.topRight.y, 10);
      expect(ordered.bottomRight.x, 100);
      expect(ordered.bottomLeft.x, 20);
      expect(ordered.isConvex, isTrue);
    });

    test('computes normalized area and edge movement', () {
      final quad = DocumentQuad(
        topLeft: const QuadPoint(0, 0),
        topRight: const QuadPoint(50, 0),
        bottomRight: const QuadPoint(50, 100),
        bottomLeft: const QuadPoint(0, 100),
      );
      expect(QuadGeometry.normalizedArea(quad, 100, 200), 0.25);
      final moved = quad.translated(2, 3);
      expect(QuadGeometry.edgeSimilarity(quad, moved), closeTo(2.5, 0.001));
    });
  });
}
