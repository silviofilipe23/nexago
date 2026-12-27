import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/club_session_board.dart';
import 'club_session_board_layout.dart';
import 'club_session_token.dart';

/// Tempos da ficha entrando e saindo do tabuleiro.
abstract final class ClubSlotMotion {
  /// Queda, anel e a onda que chega até a última vaga.
  static const Duration arrival = Duration(milliseconds: 1500);
  static const Duration departure = Duration(milliseconds: 340);

  static double _ms(Animation<double> animation) =>
      animation.value * arrival.inMilliseconds;
}

/// A ficha cai de cima, bate no poço, quica e assenta.
class ClubSlotFall extends StatelessWidget {
  const ClubSlotFall({super.key, required this.animation, required this.child});

  static const double _fallMs = 760;
  static const double _ringMs = 900;
  static const _segment = Cubic(0.45, 0.05, 0.5, 1);

  static TweenSequence<double> _keys(List<(double at, double value)> keys) =>
      TweenSequence([
        for (var i = 1; i < keys.length; i++)
          TweenSequenceItem(
            tween: Tween(begin: keys[i - 1].$2, end: keys[i].$2)
                .chain(CurveTween(curve: _segment)),
            weight: keys[i].$1 - keys[i - 1].$1,
          ),
      ]);

  static final _drop =
      _keys([(0, -190), (52, 3), (70, -9), (86, 1), (100, 0)]);
  static final _size =
      _keys([(0, 1.75), (52, 0.9), (70, 1.05), (86, 0.985), (100, 1)]);

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (_, child) {
          final ms = ClubSlotMotion._ms(animation);
          final t = (ms / _fallMs).clamp(0.0, 1.0);
          final ring = ((ms / _ringMs - 0.5) / 0.5).clamp(0.0, 1.0);
          return CustomPaint(
            foregroundPainter:
                ring > 0 && ring < 1 ? _ImpactPainter(ring) : null,
            child: Opacity(
              opacity: (t / 0.3).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, _drop.transform(t)),
                child: Transform.scale(
                  scale: _size.transform(t),
                  child: child,
                ),
              ),
            ),
          );
        },
      );
}

/// O anel verde que se abre quando a ficha bate.
class _ImpactPainter extends CustomPainter {
  const _ImpactPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final eased = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      size.center(Offset.zero),
      size.width / 2 * (0.9 + 1.4 * eased),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AppColors.win.withValues(alpha: 0.9 * (1 - eased)),
    );
  }

  @override
  bool shouldRepaint(_ImpactPainter old) => old.t != t;
}

/// O tabuleiro balança com o impacto: cada vaga afunda e volta, mais tarde
/// quanto mais longe ([distance], em células) da ficha que caiu.
class ClubSlotRipple extends StatelessWidget {
  const ClubSlotRipple({
    super.key,
    required this.animation,
    required this.distance,
    required this.child,
  });

  static const double _startMs = 330;
  static const double _perCellMs = 70;
  static const double _lengthMs = 380;

  final Animation<double> animation;

  /// Nulo não balança.
  final double? distance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final latest =
        ClubSlotMotion.arrival.inMilliseconds - _lengthMs - _startMs;
    final delay = _startMs + math.min((distance ?? 0) * _perCellMs, latest);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, child) {
        final t = distance == null
            ? 0.0
            : ((ClubSlotMotion._ms(animation) - delay) / _lengthMs)
                .clamp(0.0, 1.0);
        final dip = Curves.easeOut.transform(t < 0.4 ? t / 0.4 : (1 - t) / 0.6);
        return Transform.translate(
          offset: Offset(0, 3 * dip),
          child: Transform.scale(scale: 1 - 0.05 * dip, child: child),
        );
      },
    );
  }
}

/// A minha ficha saindo do poço depois de "Sair da lista".
class ClubSlotExit extends StatelessWidget {
  const ClubSlotExit({super.key, required this.animation, required this.slot});

  final Animation<double> animation;
  final ClubSlot slot;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: ClubBoardLayout.wellTop),
          child: AnimatedBuilder(
            animation: animation,
            child: SizedBox.square(
              dimension: ClubBoardLayout.wellSize,
              child: ClubSessionToken(
                participant: slot.participant!,
                isMine: true,
              ),
            ),
            builder: (_, child) {
              final t = const Cubic(0.5, 0, 0.8, 0.4)
                  .transform(animation.value);
              return Opacity(
                opacity: 1 - t,
                child: Transform.translate(
                  offset: Offset(0, -64 * t),
                  child: Transform.scale(scale: 1 - 0.45 * t, child: child),
                ),
              );
            },
          ),
        ),
      );
}
