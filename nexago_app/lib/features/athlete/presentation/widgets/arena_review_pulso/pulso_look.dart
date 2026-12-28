import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/arena_review_pulso_logic.dart';

/// Cores do palco "Pulso". São fixas: a foto com véu é escura nos dois temas do
/// app, então nada aqui segue o tema claro.
abstract final class PulsoLook {
  PulsoLook._();

  static const Color ground = AppColors.canvas;
  static const Color text = AppColors.onSurface;
  static const Color textSoft = Color(0xFFD2D2D8);
  static const Color textMuted = Color(0xFFB8B8C0);
  static const Color onBrand = Color(0xFF0A0A0A);

  /// Laranja como texto e fio sobre o escuro.
  static const Color brandMark = Color(0xFFFF7B33);
  static const Color brandText = Color(0xFFFF9A5F);

  /// Vermelho legível em texto pequeno (o do app dá pouco contraste no escuro).
  static const Color bad = Color(0xFFFF5A4F);

  /// Fundo da opção marcada: elogio e "o que melhorar".
  static const Color praiseFill = Color(0xFF4A2410);
  static const Color improveFill = Color(0xFF4A1712);

  static const Color glass = Color(0x941C1A1C);
  static const Color glassEdgeTop = Color(0x3DFFFFFF);
  static const Color glassEdgeBottom = Color(0x1FFFFFFF);

  /// Luz do convite, antes da nota.
  static const Color inviteLight = Color(0xFFFFB27A);

  static Color mood(ArenaPulsoMood mood) => switch (mood) {
        ArenaPulsoMood.good => AppColors.win,
        ArenaPulsoMood.regular => AppColors.pending,
        ArenaPulsoMood.bad => bad,
        ArenaPulsoMood.none => textMuted,
      };

  /// Estrela cheia: a marca na nota boa, o tom do humor na regular e na ruim.
  static Color star(ArenaPulsoMood mood) => switch (mood) {
        ArenaPulsoMood.good || ArenaPulsoMood.none => AppColors.brand,
        _ => PulsoLook.mood(mood),
      };

  static Color light(ArenaPulsoMood mood) =>
      mood == ArenaPulsoMood.none ? inviteLight : PulsoLook.mood(mood);

  static Color white(double alpha) => AppColors.white.withValues(alpha: alpha);
  static Color shade(double alpha) => ground.withValues(alpha: alpha);
}

/// Tempos e curvas do palco. Com "reduzir movimento" tudo vai direto ao fim.
abstract final class PulsoMotion {
  PulsoMotion._();

  static const Duration follow = Duration(milliseconds: 60);
  static const Duration press = Duration(milliseconds: 160);
  static const Duration light = Duration(milliseconds: 220);
  static const Duration word = Duration(milliseconds: 260);
  static const Duration lens = Duration(milliseconds: 280);
  static const Duration rise = Duration(milliseconds: 320);
  static const Duration stage = Duration(milliseconds: 460);
  static const Duration wave = Duration(milliseconds: 620);
  static const Duration sending = Duration(milliseconds: 1800);

  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);

  /// Passa um pouco do ponto e volta.
  static const Curve spring = Cubic(0.3, 1.35, 0.5, 1);

  static bool still(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration of(BuildContext context, Duration duration) =>
      still(context) ? Duration.zero : duration;
}

/// Peça que chega: sobe [offset] (negativo desce) enquanto aparece. Troque a
/// chave para repetir.
class PulsoRise extends StatelessWidget {
  const PulsoRise({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = PulsoMotion.rise,
    this.offset = 28,
    this.scale = 1,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offset;

  /// Tamanho no começo da chegada.
  final double scale;

  @override
  Widget build(BuildContext context) {
    if (PulsoMotion.still(context)) return child;
    final total = delay + duration;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: PulsoMotion.ease,
      ),
      child: child,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, offset * (1 - t)),
          child: Transform.scale(
            scale: scale + (1 - scale) * t,
            child: child,
          ),
        ),
      ),
    );
  }
}
