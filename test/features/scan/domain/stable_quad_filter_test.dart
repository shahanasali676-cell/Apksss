import 'package:flutter_test/flutter_test.dart';
import 'package:scanpro/features/scan/domain/entities/document_quad.dart';
import 'package:scanpro/features/scan/domain/services/stable_quad_filter.dart';

void main() {
  test('stable filter smooths corners and reports stability', () {
    final filter = StableQuadFilter(alpha: 0.5);
    final first = DocumentQuad(
      topLeft: const QuadPoint(0, 0),
      topRight: const QuadPoint(100, 0),
      bottomRight: const QuadPoint(100, 200),
      bottomLeft: const QuadPoint(0, 200),
    );
    final second = first.translated(10, 0);
    filter.update(first);
    final smoothed = filter.update(second)!;
    expect(smoothed.topLeft.x, 5);
    expect(filter.stableFrameCount, 1);
    filter.update(second);
    filter.update(second);
    filter.update(second);
    expect(filter.isStable, isTrue);
  });

  test('stable filter resets when a page disappears', () {
    final filter = StableQuadFilter();
    filter.update(DocumentQuad(
      topLeft: const QuadPoint(0, 0),
      topRight: const QuadPoint(10, 0),
      bottomRight: const QuadPoint(10, 10),
      bottomLeft: const QuadPoint(0, 10),
    ));
    filter.update(null);
    expect(filter.stableFrameCount, 0);
    expect(filter.isStable, isFalse);
  });
}
