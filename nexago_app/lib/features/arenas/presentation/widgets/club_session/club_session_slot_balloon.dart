import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/club_session_board.dart';
import 'club_session_palette.dart';

/// "Nanda · Vaga 3 · Confirmado", apontando para a vaga tocada.
class ClubSessionSlotBalloon extends StatelessWidget {
  const ClubSessionSlotBalloon({
    super.key,
    required this.slot,
    required this.pointerX,
    required this.isBelow,
  });

  static const double width = 180;
  static const double _tip = 14;

  final ClubSlot slot;

  /// Centro da vaga, contado da esquerda do balão.
  final double pointerX;

  /// Na primeira fileira o balão desce, para não cobrir o cabeçalho.
  final bool isBelow;

  @override
  Widget build(BuildContext context) {
    final summary = slot.summary;
    final origin = Alignment(2 * pointerX / width - 1, isBelow ? -1 : 1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.base,
      curve: const Cubic(0.3, 1.5, 0.5, 1),
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(
          scale: 0.86 + 0.14 * t,
          alignment: origin,
          child: child,
        ),
      ),
      child: SizedBox(
        width: width,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: pointerX - _tip / 2,
              top: isBelow ? -_tip / 2 + 1 : null,
              bottom: isBelow ? null : -_tip / 2 + 1,
              child: Transform.rotate(
                angle: math.pi / 4,
                child: const SizedBox.square(
                  dimension: _tip,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: ClubSessionPalette.balloon,
                      borderRadius: BorderRadius.all(Radius.circular(3)),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: width,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: ClubSessionPalette.balloon,
                borderRadius: BorderRadius.all(Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xB3000000),
                    offset: Offset(0, 16),
                    blurRadius: 30,
                    spreadRadius: -6,
                  ),
                ],
              ),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      summary.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        height: 20 / 16,
                        color: ClubSessionPalette.balloonInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        height: 16 / 12,
                        color: ClubSessionPalette.balloonSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
