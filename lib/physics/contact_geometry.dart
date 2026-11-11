import 'dart:math' as math;
import 'package:flutter/painting.dart';

/// Return the earliest contact along a motion segment.
double? circleContact(Offset start, Offset end, Offset center, double radius) {
  final delta = end - start, relative = start - center;
  final c = relative.distanceSquared - radius * radius;
  if (c <= 0) return 0;
  final a = delta.distanceSquared;
  if (a < 1e-12) return null;
  final b = 2 * (relative.dx * delta.dx + relative.dy * delta.dy);
  final discriminant = b * b - 4 * a * c;
  if (discriminant < 0) return null;
  final t = (-b - math.sqrt(discriminant)) / (2 * a);
  return t >= 0 && t <= 1 ? t : null;
}

Rect penaltyGoal(Size size) => Rect.fromLTWH(
    size.width * .10, size.height * .27, size.width * .80, size.height * .28);

int? penaltyZone(Offset point, Size size) {
  final goal = penaltyGoal(size);
  if (goal.isEmpty || !goal.contains(point)) return null;
  return (((point.dx - goal.left) / goal.width) * 3).floor().clamp(0, 2).toInt();
}

Rect towerStone(Size size, int index) => Rect.fromCenter(
    center: Offset(size.width * .5, size.height * .31 - index * 12),
    width: size.width * (.27 - index * .016), height: 14);

double? stoneContact(Offset start, Offset end, Rect rect, double radius) {
  double? earliest;
  void accept(double? t) {
    if (t != null && (earliest == null || t < earliest!)) earliest = t;
  }
  final nearest = Offset(start.dx.clamp(rect.left, rect.right).toDouble(),
      start.dy.clamp(rect.top, rect.bottom).toDouble());
  if ((start - nearest).distanceSquared <= radius * radius) return 0;
  final d = end - start;
  if (d.dx != 0) {
    for (final x in [rect.left - radius, rect.right + radius]) {
      final t = (x - start.dx) / d.dx;
      final y = start.dy + d.dy * t;
      if (t >= 0 && t <= 1 && y >= rect.top && y <= rect.bottom) accept(t);
    }
  }
  if (d.dy != 0) {
    for (final y in [rect.top - radius, rect.bottom + radius]) {
      final t = (y - start.dy) / d.dy;
      final x = start.dx + d.dx * t;
      if (t >= 0 && t <= 1 && x >= rect.left && x <= rect.right) accept(t);
    }
  }
  for (final corner in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
    accept(circleContact(start, end, corner, radius));
  }
  return earliest;
}
