import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/substitution_turn/substitution_turn_copy.dart';
import '../../../domain/substitution_turn/substitution_turn_people.dart';
import '../../../domain/substitution_turn/substitution_turn_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_waiting_ring/waiting_ring_gauge.dart';
import 'substitution_turn_band.dart';
import 'substitution_turn_drag.dart';
import 'substitution_turn_look.dart';
import 'substitution_turn_motion.dart';
import 'substitution_turn_pieces.dart';

/// A peça que gira no palco: os braços, o anel do prazo, quem sai e quem
/// entra.
class SubstitutionTurnPiece extends StatelessWidget {
  const SubstitutionTurnPiece({
    super.key,
    required this.scene,
    required this.motion,
    required this.isDone,
    required this.outY,
    required this.canScroll,
    required this.onProfile,
    required this.onAnother,
  });

  final SubstitutionTurnScene scene;
  final SubstitutionTurnMotion motion;

  /// A troca vale e a peça já parou.
  final bool isDone;

  /// A altura da linha do aviso, aonde vai quem sai.
  final double outY;
  final bool canScroll;
  final ValueChanged<SubstitutionTurnPerson> onProfile;
  final VoidCallback onAnother;

  bool get _isWaiting => scene.stage.isWaiting;
  bool get _isEnded => scene.stage.isEnded;

  AnimatedBuilder _frame(Widget Function() builder) =>
      AnimatedBuilder(animation: motion.frames, builder: (_, _) => builder());

  @override
  Widget build(BuildContext context) => SubstitutionTurnDrag(
    motion: motion,
    isEnabled: _isWaiting,
    canScroll: canScroll,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        if (!isDone) ...[
          _arms(),
          _ring(),
          if (scene.isSent)
            Positioned.fromRect(
              rect: Rect.fromCircle(
                center: SubstitutionTurnPlan.seat,
                radius: SubstitutionTurnPlan.seatRadius - 6,
              ),
              child: SubstitutionTurnWave(
                duration: SubstitutionTurnLook.sentWave,
                color: PartnerSeatLook.amber,
                width: 4,
              ),
            ),
          if (_isEnded) _well(),
          _leaving(),
        ],
        _incoming(),
      ],
    ),
  );

  Widget _arms() => Positioned.fill(
    child: _frame(() {
      final angle = motion.angle;
      final reach = SubstitutionTurnPlan.armAt(angle);
      ({Offset at, double scale}) seat({required bool isIncoming}) =>
          SubstitutionTurnPlan.armSeat(angle, isIncoming: isIncoming);
      Widget plate(double size, {required bool isIncoming}) =>
          SubstitutionTurnAt(
            center: seat(isIncoming: isIncoming).at,
            size: Size.square(size),
            child: SubstitutionTurnArm(size: size),
          );
      const neckLength = 2 * SubstitutionTurnPlan.arm - 80;
      return Opacity(
        opacity: (1 - motion.leaving * 1.4).clamp(0, 1),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            plate(SubstitutionTurnPlan.topArm, isIncoming: false),
            plate(SubstitutionTurnPlan.bottomArm, isIncoming: true),
            Transform.translate(
              offset:
                  SubstitutionTurnPlan.axis -
                  const Offset(
                    SubstitutionTurnPlan.neckWidth / 2,
                    neckLength / 2,
                  ),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationZ(angle * math.pi / 180)
                  ..scaleByDouble(1, (2 * reach - 80) / neckLength, 1, 1),
                child: const SizedBox(
                  width: SubstitutionTurnPlan.neckWidth,
                  height: neckLength,
                  child: SubstitutionTurnArm(size: null),
                ),
              ),
            ),
          ],
        ),
      );
    }),
  );

  Widget _ring() {
    final gauge = IgnorePointer(
      child: WaitingRingGauge(
        lit: scene.time.lit,
        opening: 0,
        isLow: scene.time.lit <= _lowSegments,
        track: SubstitutionTurnPlan.track,
      ),
    );
    return Positioned.fromRect(
      rect: Rect.fromCircle(
        center: SubstitutionTurnPlan.seat,
        radius: SubstitutionTurnPlan.seatRadius,
      ),
      child: Semantics(
        sortKey: const OrdinalSortKey(5),
        container: _isWaiting,
        label: _isWaiting
            ? 'Prazo do convite: ${scene.time.label} para responder'
            : null,
        child: _frame(() {
          final shown = _isEnded
              ? 1 - motion.away * 2
              : 1 - motion.angle.abs() / _ringFade;
          if (shown <= 0) return const SizedBox.shrink();
          return Opacity(
            opacity: shown.clamp(0, 1),
            child: Transform.scale(scale: 1 - 0.28 * motion.away, child: gauge),
          );
        }),
      ),
    );
  }

  /// Quantos graus a peça gira até o anel sumir.
  static const double _ringFade = 40;
  static const int _lowSegments = 6;

  Widget _well() => Positioned.fromRect(
    rect: Rect.fromCenter(
      center: SubstitutionTurnPlan.seat,
      width: SubstitutionTurnPlan.wellSize,
      height: SubstitutionTurnPlan.wellSize,
    ),
    child: _frame(
      () => Opacity(
        opacity: motion.away,
        child: scene.isSeatOpen
            ? substitutionTurnOrdered(5, SubstitutionTurnWell(onTap: onAnother))
            : const Stack(
                fit: StackFit.expand,
                children: [
                  SubstitutionTurnWell(onTap: null),
                  SubstitutionTurnLock(),
                ],
              ),
      ),
    ),
  );

  Widget _leaving() {
    final cast = scene.cast;
    final disc = substitutionTurnOrdered(
      3,
      SubstitutionTurnDisc(
        key: const Key('turn-leaving'),
        person: cast.leaving,
        label: _isWaiting
            ? '${scene.copy.leavingPlate} da ${cast.unit}'
            : '${scene.copy.leavingPlate}, na ${cast.unit}',
        onProfile: onProfile,
      ),
    );
    return _frame(() {
      final seat = SubstitutionTurnPlan.armSeat(
        motion.angle,
        isIncoming: false,
      );
      final out = motion.leaving;
      return SubstitutionTurnAt(
        center: Offset.lerp(
          seat.at,
          Offset(SubstitutionTurnPlan.outX, outY),
          out,
        )!,
        size: const Size.square(SubstitutionTurnPlan.discSize),
        scale: substitutionTurnMix(
          seat.scale,
          SubstitutionTurnPlan.outScale,
          out,
        ),
        child: disc,
      );
    });
  }

  Widget _incoming() {
    final cast = scene.cast;
    final disc = substitutionTurnOrdered(
      4,
      SubstitutionTurnDisc(
        key: const Key('turn-incoming'),
        person: cast.incoming,
        label: switch (scene.stage) {
          SubstitutionTurnStage.waiting =>
            '${scene.copy.incomingPlate}, se aceitar',
          SubstitutionTurnStage.done =>
            '${scene.copy.incomingPlate}, na ${cast.unit}',
          _ => scene.copy.incomingPlate,
        },
        grey: _isEnded ? motion.frames : null,
        greyness: () => motion.away,
        onProfile: onProfile,
      ),
    );
    return _frame(() {
      final seat = SubstitutionTurnPlan.armSeat(motion.angle, isIncoming: true);
      final away = motion.away;
      return SubstitutionTurnAt(
        center: Offset.lerp(seat.at, SubstitutionTurnPlan.away, away)!,
        // Longe, o disco é pequeno: o toque passa da borda dele.
        size: Size.square(
          _isEnded
              ? SubstitutionTurnPlan.awayTarget
              : SubstitutionTurnPlan.discSize,
        ),
        scale: substitutionTurnMix(
          seat.scale,
          SubstitutionTurnPlan.awayScale,
          away,
        ),
        child: disc,
      );
    });
  }
}
