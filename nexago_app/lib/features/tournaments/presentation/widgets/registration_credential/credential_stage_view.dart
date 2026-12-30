import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_physics.dart';
import 'credential_lanyard.dart';
import 'credential_layout.dart';
import 'credential_look.dart';
import 'credential_motion.dart';

/// A credencial pendurada: gira com o dedo, balança e mostra uma face por vez.
class CredentialHanging extends StatelessWidget {
  const CredentialHanging({
    super.key,
    required this.motion,
    required this.layout,
    required this.backHeight,
    required this.nudge,
    required this.canDrag,
    required this.behind,
    required this.front,
    required this.back,
    required this.lanyard,
  });

  final CredentialMotion motion;
  final CredentialLayout layout;
  final double backHeight;

  /// Quanto a frente recua quando há várias credenciais atrás.
  final double nudge;
  final bool canDrag;
  final Widget behind;
  final Widget front;
  final Widget back;
  final CredentialLanyard lanyard;

  static const double _centerX = 168;

  /// Do que o cordão pende, bem acima da tela.
  static const Offset _hook = Offset(_centerX, -160);

  /// Leva a credencial para o meio da tela quando ela vira.
  static const double _backShift = CredentialLayout.alone;
  static const double _perspective = 1 / 1300;
  static const double _thickness = 3;
  static const double _behindTop = 18;
  static const double _lanyardRise = 160;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: motion,
    builder: (context, _) {
      final physics = motion.physics;
      final p = physics.turned;
      return Transform.translate(
        offset: Offset(lerpDouble(nudge, _backShift, p)!, 0),
        child: Transform.rotate(
          angle: physics.swing * math.pi / CredentialPhysics.halfTurn,
          alignment: Alignment.topLeft,
          origin: _hook,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (p < _behindGone) _behindLayer(p),
              _card(physics, p),
              Positioned(
                left: _centerX - CredentialLanyard.center,
                top: layout.cardTop - _lanyardRise,
                child: ExcludeSemantics(child: IgnorePointer(child: lanyard)),
              ),
            ],
          ),
        ),
      );
    },
  );

  static const double _behindGone = 0.58;

  Widget _behindLayer(double p) => Positioned(
    left: _centerX - CredentialLook.front.width / 2 - 40 * p,
    top: layout.cardTop + _behindTop + 6 * p,
    width: CredentialLook.front.width + 72,
    height: layout.cardHeight - 42,
    child: Opacity(opacity: (1 - p * 1.7).clamp(0.0, 1.0), child: behind),
  );

  Widget _card(CredentialPhysics physics, double p) {
    final width = lerpDouble(
      CredentialLook.front.width,
      CredentialLook.backWidth,
      p,
    )!;
    final height = lerpDouble(layout.cardHeight, backHeight, p)!;
    final isBack = p > 0.5;
    final angle = physics.angle * math.pi / CredentialPhysics.halfTurn;
    final tilt = physics.swingSpeed * -0.012 * math.pi / 180;
    final turn = Matrix4.identity()
      ..setEntry(3, 2, _perspective)
      ..rotateY(angle)
      ..rotateZ(isBack ? -tilt : tilt);
    final isTurning = math.sin(angle).abs() > 0.02;
    return Positioned(
      left: _centerX - width / 2,
      top: layout.cardTop - CredentialLayout.backRise * p,
      width: width,
      height: height,
      child: GestureDetector(
        onHorizontalDragStart: canDrag ? (_) => motion.hold() : null,
        onHorizontalDragUpdate: canDrag ? (d) => motion.drag(d.delta.dx) : null,
        onHorizontalDragEnd: canDrag
            ? (d) => motion.release(d.velocity.pixelsPerSecond.dx)
            : null,
        onHorizontalDragCancel: canDrag ? () => motion.release(0) : null,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // A espessura do cartão, só enquanto ele está de lado.
            if (isTurning)
              Transform(
                alignment: Alignment.center,
                transform: turn.clone()
                  ..translateByDouble(
                    0,
                    0,
                    isBack ? -_thickness : _thickness,
                    1,
                  ),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFB4B4BD),
                    borderRadius: BorderRadius.all(
                      Radius.circular(CredentialLook.frontRadius),
                    ),
                  ),
                ),
              ),
            Transform(
              alignment: Alignment.center,
              transform: isBack ? (turn.clone()..rotateY(math.pi)) : turn,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: isBack
                      ? CredentialLook.backWidth
                      : CredentialLook.front.width,
                  height: isBack ? backHeight : layout.cardHeight,
                  child: isBack ? back : front,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
