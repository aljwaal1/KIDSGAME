import 'dart:math' as math;
import 'package:flutter/painting.dart';

enum HockeyEvent { wall, paddle, goal }

/// Both axes are measured in field widths, matching rendered circles.
class HockeySimulation {
  HockeySimulation({required this.height}) { serve(); }
  final double height;
  static const puckRadius = .035;
  static const paddleRadius = .065;
  static const maxSpeed = 1.45;
  static const goalLeft = .31;
  static const goalRight = .69;
  Offset puck = Offset.zero, velocity = Offset.zero;
  Offset bottom = Offset.zero, top = Offset.zero;
  Offset bottomTarget = Offset.zero, topTarget = Offset.zero;
  Offset _bottomVelocity = Offset.zero, _topVelocity = Offset.zero;
  bool bot = true;
  int? scorer;
  double _accumulator = 0, _idle = 0, _reaction = 0;
  final events = <HockeyEvent>[];

  void serve({bool towardTop = true}) {
    puck = Offset(.5, height / 2);
    velocity = Offset(.12, towardTop ? -.46 : .46);
    bottom = bottomTarget = Offset(.5, height * .84);
    top = topTarget = Offset(.5, height * .16);
    _bottomVelocity = _topVelocity = Offset.zero;
    scorer = null;
    _accumulator = _idle = _reaction = 0;
    events.clear();
  }

  static Offset _limit(Offset v, double max) => v.distance > max ? v / v.distance * max : v;
  Offset clampPaddle(Offset p, bool lower) => Offset(
    p.dx.clamp(paddleRadius, 1 - paddleRadius).toDouble(),
    p.dy.clamp(lower ? height / 2 + paddleRadius : paddleRadius,
      lower ? height - paddleRadius : height / 2 - paddleRadius).toDouble(),
  );

  void step(double elapsed) {
    events.clear();
    if (scorer != null || !elapsed.isFinite || elapsed <= 0) return;
    _accumulator += elapsed.clamp(0.0, .1).toDouble();
    const dt = 1 / 240;
    while (_accumulator + 1e-10 >= dt && scorer == null) {
      _accumulator -= dt;
      _advance(dt);
    }
  }

  void _advance(double dt) {
    _reaction -= dt;
    if (bot && _reaction <= 0) {
      _reaction = .10;
      topTarget = Offset(velocity.dy < 0 ? puck.dx + velocity.dx * .12 : .5,
        puck.dy < height * .36 ? puck.dy - .075 : height * .16);
    }
    _bottomVelocity = _steer(bottom, clampPaddle(bottomTarget, true), _bottomVelocity, 1.8, dt);
    _topVelocity = _steer(top, clampPaddle(topTarget, false), _topVelocity, bot ? .68 : 1.8, dt);
    final oldBottom = bottom, oldTop = top;
    bottom = clampPaddle(bottom + _bottomVelocity * dt, true);
    top = clampPaddle(top + _topVelocity * dt, false);
    puck += velocity * dt;
    velocity *= math.exp(-.24 * dt);
    _contact(bottom, (bottom - oldBottom) / dt);
    _contact(top, (top - oldTop) / dt);
    if (puck.dx < puckRadius || puck.dx > 1 - puckRadius) {
      final left = puck.dx < puckRadius;
      puck = Offset(left ? puckRadius : 1 - puckRadius, puck.dy);
      if (left ? velocity.dx < 0 : velocity.dx > 0) {
        velocity = Offset(-velocity.dx * .92, velocity.dy);
        _event(HockeyEvent.wall);
      }
    }
    final opening = puck.dx >= goalLeft + puckRadius && puck.dx <= goalRight - puckRadius;
    if (!opening && (puck.dy < puckRadius || puck.dy > height - puckRadius)) {
      final upper = puck.dy < puckRadius;
      puck = Offset(puck.dx, upper ? puckRadius : height - puckRadius);
      if (upper ? velocity.dy < 0 : velocity.dy > 0) {
        velocity = Offset(velocity.dx, -velocity.dy * .92);
        _event(HockeyEvent.wall);
      }
    }
    velocity = _limit(velocity, maxSpeed);
    if (opening && (puck.dy < -puckRadius || puck.dy > height + puckRadius)) {
      scorer = puck.dy < 0 ? 0 : 1;
      _event(HockeyEvent.goal);
      return;
    }
    _idle = velocity.distance < .08 ? _idle + dt : 0;
    if (_idle > 2) {
      velocity = Offset((.5 - puck.dx) * .2, puck.dy < height / 2 ? .24 : -.24);
      _idle = 0;
    }
  }

  Offset _steer(Offset p, Offset target, Offset current, double speed, double dt) {
    final desired = _limit((target - p) * 12, speed);
    return current + _limit(desired - current, (speed < 1 ? 3.2 : 9) * dt);
  }

  void _contact(Offset paddle, Offset paddleVelocity) {
    final delta = puck - paddle;
    final distance = delta.distance;
    const reach = puckRadius + paddleRadius;
    if (distance >= reach) return;
    final normal = distance > 1e-8 ? delta / distance : const Offset(0, -1);
    puck = paddle + normal * (reach + .0001);
    final relative = velocity - paddleVelocity;
    final approach = relative.dx * normal.dx + relative.dy * normal.dy;
    if (approach >= 0) return;
    velocity = _limit(velocity - normal * (1.85 * approach), maxSpeed);
    if (approach < -.025) _event(HockeyEvent.paddle);
  }

  void _event(HockeyEvent event) { if (!events.contains(event)) events.add(event); }
}
