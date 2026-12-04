import '../entities/document_quad.dart';
import 'quad_geometry.dart';

/// Removes preview jitter while preserving a visible best estimate.
class StableQuadFilter {
  StableQuadFilter({this.alpha = 0.22, this.stableThreshold = 7.0});

  final double alpha;
  final double stableThreshold;
  DocumentQuad? _previous;
  int _stableFrames = 0;

  DocumentQuad? update(DocumentQuad? next) {
    if (next == null) {
      _previous = null;
      _stableFrames = 0;
      return null;
    }
    final previous = _previous;
    if (previous == null) {
      _previous = next;
      return next;
    }
    final smoothed = DocumentQuad(
      topLeft: _blend(previous.topLeft, next.topLeft),
      topRight: _blend(previous.topRight, next.topRight),
      bottomRight: _blend(previous.bottomRight, next.bottomRight),
      bottomLeft: _blend(previous.bottomLeft, next.bottomLeft),
    );
    final movement = QuadGeometry.edgeSimilarity(previous, next);
    _stableFrames = movement <= stableThreshold ? _stableFrames + 1 : 0;
    _previous = smoothed;
    return smoothed;
  }

  bool get isStable => _stableFrames >= 4;
  int get stableFrameCount => _stableFrames;

  void reset() {
    _previous = null;
    _stableFrames = 0;
  }

  QuadPoint _blend(QuadPoint previous, QuadPoint next) => QuadPoint(
        previous.x + (next.x - previous.x) * alpha,
        previous.y + (next.y - previous.y) * alpha,
      );
}
