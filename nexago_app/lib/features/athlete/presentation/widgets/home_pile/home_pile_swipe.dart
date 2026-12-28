import 'dart:math' as math;

import 'home_pile_card_motion.dart';
import 'home_pile_geometry.dart';
import 'home_pile_spring.dart';

/// O arrasto do cartão da frente e a etiqueta que aparece por baixo dele.
class HomePileSwipe {
  /// O cartão do último arrasto; vale depois de soltar, até a etiqueta sumir.
  String? cardId;
  bool isDragging = false;
  bool canSwipe = false;
  bool acknowledges = false;

  /// 0 sem etiqueta, 1 quando soltar já vale.
  final HomePileSpring tag = HomePileSpring(0, tolerance: 0.01);

  /// O cartão foi para a direita: a etiqueta aparece na esquerda.
  bool tagOnLeft = true;
  bool isArmed = false;

  double _finger = 0;
  double _lift = 0;

  void start(
    HomePileCardMotion motion, {
    required HomePileGeometry geometry,
    required bool canSwipe,
    required bool acknowledges,
  }) {
    cardId = motion.id;
    isDragging = true;
    isArmed = false;
    this.canSwipe = canSwipe;
    this.acknowledges = acknowledges;
    // Pega de onde o cartão está, mesmo no meio da volta.
    final x = motion.x.value;
    _finger = canSwipe ? x : geometry.fingerFor(x);
    _lift = motion.y.value;
  }

  void moveBy(
    HomePileCardMotion motion,
    HomePileGeometry geometry,
    double dx,
    double dy,
  ) {
    _finger += dx;
    _lift += dy * _liftPerPoint;
    final x = canSwipe ? _finger : geometry.resisted(_finger);
    motion.x.hold(x);
    motion.y.hold(_lift);
    if (!canSwipe) return;
    tagOnLeft = x > 0;
    isArmed = x.abs() > HomePileGeometry.swipeDistance;
    tag.hold(math.min(1, x.abs() / HomePileGeometry.swipeDistance));
  }

  /// O cartão mal acompanha o dedo na vertical: o caminho dele é o lado.
  static const _liftPerPoint = 0.12;

  /// Vale por distância ou por peteleco. Peteleco de volta desiste.
  bool commits(HomePileCardMotion motion, double velocity) {
    if (!canSwipe) return false;
    final x = motion.x.value;
    if (velocity.abs() > HomePileGeometry.flickVelocity) {
      return velocity.sign == x.sign &&
          x.abs() > HomePileGeometry.flickDistance;
    }
    return x.abs() > HomePileGeometry.swipeDistance;
  }

  void end() {
    isDragging = false;
    tag.springTo(0);
  }
}
