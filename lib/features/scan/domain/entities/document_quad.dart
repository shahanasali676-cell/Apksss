import 'dart:math' as math;

class QuadPoint {
  const QuadPoint(this.x, this.y);

  final double x;
  final double y;

  QuadPoint operator +(QuadPoint other) => QuadPoint(x + other.x, y + other.y);
  QuadPoint operator -(QuadPoint other) => QuadPoint(x - other.x, y - other.y);
  QuadPoint operator *(double factor) => QuadPoint(x * factor, y * factor);

  double distanceTo(QuadPoint other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  Map<String, double> toJson() => {'x': x, 'y': y};

  static QuadPoint fromJson(Object? value) {
    final map = Map<String, Object?>.from(value! as Map);
    return QuadPoint((map['x']! as num).toDouble(), (map['y']! as num).toDouble());
  }
}

/// A page boundary ordered clockwise from the top-left corner.
class DocumentQuad {
  const DocumentQuad({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  final QuadPoint topLeft;
  final QuadPoint topRight;
  final QuadPoint bottomRight;
  final QuadPoint bottomLeft;

  List<QuadPoint> get points => [topLeft, topRight, bottomRight, bottomLeft];

  QuadPoint get center {
    final p = points;
    return QuadPoint(
      p.map((v) => v.x).reduce((a, b) => a + b) / 4,
      p.map((v) => v.y).reduce((a, b) => a + b) / 4,
    );
  }

  double get area {
    final p = points;
    var total = 0.0;
    for (var i = 0; i < p.length; i++) {
      final current = p[i];
      final next = p[(i + 1) % p.length];
      total += current.x * next.y - next.x * current.y;
    }
    return total.abs() / 2;
  }

  bool get isConvex => _crossProducts().every((value) => value >= -0.5);

  List<double> _crossProducts() {
    final p = points;
    return List.generate(4, (index) {
      final a = p[index];
      final b = p[(index + 1) % 4];
      final c = p[(index + 2) % 4];
      return (b.x - a.x) * (c.y - b.y) -
          (b.y - a.y) * (c.x - b.x);
    });
  }

  DocumentQuad scaled(double factor) => DocumentQuad(
        topLeft: topLeft * factor,
        topRight: topRight * factor,
        bottomRight: bottomRight * factor,
        bottomLeft: bottomLeft * factor,
      );

  DocumentQuad translated(double dx, double dy) => DocumentQuad(
        topLeft: topLeft + QuadPoint(dx, dy),
        topRight: topRight + QuadPoint(dx, dy),
        bottomRight: bottomRight + QuadPoint(dx, dy),
        bottomLeft: bottomLeft + QuadPoint(dx, dy),
      );

  Map<String, Object?> toJson() => {
        'topLeft': topLeft.toJson(),
        'topRight': topRight.toJson(),
        'bottomRight': bottomRight.toJson(),
        'bottomLeft': bottomLeft.toJson(),
      };

  static DocumentQuad fromJson(Map<String, Object?> json) => DocumentQuad(
        topLeft: QuadPoint.fromJson(json['topLeft']),
        topRight: QuadPoint.fromJson(json['topRight']),
        bottomRight: QuadPoint.fromJson(json['bottomRight']),
        bottomLeft: QuadPoint.fromJson(json['bottomLeft']),
      );

  @override
  bool operator ==(Object other) {
    if (other is! DocumentQuad) return false;
    for (var i = 0; i < 4; i++) {
      final a = points[i];
      final b = other.points[i];
      if (a.x != b.x || a.y != b.y) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(topLeft.x, topLeft.y, topRight.x, topRight.y,
      bottomRight.x, bottomRight.y, bottomLeft.x, bottomLeft.y);
}
