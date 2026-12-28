import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/athlete_home_focus_card_logic.dart';
import '../../../domain/home_pile/home_pile_focus.dart';
import '../../../domain/home_pile/home_pile_providers.dart';

/// A borda do cartão do Focus: enche no sentido horário na última hora antes
/// do jogo; com a partida rolando fica cheia; na chamada da mesa fica
/// vermelha e respira.
class HomePileFocusRing extends ConsumerWidget {
  const HomePileFocusRing({super.key, required this.focus});

  final HomePileFocus focus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (focus.mode) {
      case HomeFocusCardMode.called:
        return const _BreathingRing(color: AppColors.live);
      case HomeFocusCardMode.live:
        return const _Ring(progress: 1, color: AppColors.brand);
      case HomeFocusCardMode.waiting || HomeFocusCardMode.unscheduled:
        return const _Ring(progress: 0, color: AppColors.brand);
      case HomeFocusCardMode.countdown:
        final progress =
            homeFocusFinalHourProgress(
              focus.match?.scheduleTime,
              ref.watch(homePileMinuteProvider),
            ) ??
            0;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: progress),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, value, _) =>
              _Ring(progress: value, color: AppColors.brand),
        );
    }
  }
}

class _BreathingRing extends StatefulWidget {
  const _BreathingRing({required this.color});

  final Color color;

  @override
  State<_BreathingRing> createState() => _BreathingRingState();
}

class _BreathingRingState extends State<_BreathingRing>
    with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath
        ..stop()
        ..value = 1;
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true, min: 0.3, max: 1);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _breath,
    child: _Ring(progress: 1, color: widget.color),
  );
}

class _Ring extends StatelessWidget {
  const _Ring({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: HomePileRingPainter(progress: progress, color: color),
        ),
      ),
    ),
  );
}

class HomePileRingPainter extends CustomPainter {
  const HomePileRingPainter({required this.progress, required this.color});

  /// 0 a 1, a partir do meio do lado de cima.
  final double progress;
  final Color color;

  static const double _inset = 3;
  static const double _radius = 27;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(_inset);
    if (bounds.width <= _radius * 2 || bounds.height <= _radius * 2) return;
    final path = _outlineOf(bounds);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AppColors.white.withValues(alpha: 0.14),
    );
    if (progress <= 0) return;
    final metric = path.computeMetrics().first;
    final done = progress >= 1
        ? path
        : metric.extractPath(0, metric.length * progress);
    canvas
      ..drawPath(
        done,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = color.withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawPath(
        done,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
  }

  /// Retângulo arredondado começando no meio de cima, para a borda encher
  /// como um relógio (o `addRRect` começa num canto).
  Path _outlineOf(Rect r) {
    const corner = Radius.circular(_radius);
    return Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right - _radius, r.top)
      ..arcToPoint(Offset(r.right, r.top + _radius), radius: corner)
      ..lineTo(r.right, r.bottom - _radius)
      ..arcToPoint(Offset(r.right - _radius, r.bottom), radius: corner)
      ..lineTo(r.left + _radius, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - _radius), radius: corner)
      ..lineTo(r.left, r.top + _radius)
      ..arcToPoint(Offset(r.left + _radius, r.top), radius: corner)
      ..close();
  }

  @override
  bool shouldRepaint(HomePileRingPainter old) =>
      old.progress != progress || old.color != color;
}
