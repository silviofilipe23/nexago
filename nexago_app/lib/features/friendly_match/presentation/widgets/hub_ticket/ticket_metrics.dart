import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';

/// Medidas do bilhete, em px do desenho (390 de largura).
abstract final class TicketMetrics {
  static const double radius = 28;

  /// Raio dos recortes do picote.
  static const double notch = 9;

  /// Margem lateral do canhoto e do corpo.
  static const double side = 18;

  /// Escala máxima de texto do sistema: acima dela a hora grande e os
  /// botões já não cabem lado a lado.
  static const double maxTextScale = 1.3;

  static const double buttonHeight = 50;

  /// Respiro entre o corpo e os botões (ou a confirmação).
  static const double actionGap = 15;

  /// Largura da bandeja: até aqui o bilhete segue o dedo.
  static const double tray = 160;
}

abstract final class TicketMotion {
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);

  /// O bilhete assentando na bandeja ou de volta no lugar.
  static const Curve settle = Cubic(0.2, 0.9, 0.25, 1);
  static const Curve fold = Cubic(0.3, 0.85, 0.2, 1);

  static const Duration settleTime = Duration(milliseconds: 420);
  static const Duration foldTime = Duration(milliseconds: 420);
  static const Duration glowTime = Duration(milliseconds: 500);
  static const Duration ringTime = Duration(milliseconds: 1000);
  static const Duration fadeTime = Duration(milliseconds: 180);

  /// [duration], ou zero com "reduzir movimento" ligado.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Sora com a entrelinha em px, como no desenho.
TextStyle ticketSora(
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = -0.2,
  bool tabular = false,
}) =>
    AppTypography.soraRegular(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: line / size,
      color: color,
    ).copyWith(
      leadingDistribution: TextLeadingDistribution.even,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );

/// JetBrains Mono para prazo, data curta e compatibilidade.
TextStyle ticketMono(
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = -0.3,
}) =>
    AppTypography.mono(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: line / size,
      color: color,
    ).copyWith(leadingDistribution: TextLeadingDistribution.even);

/// Limita a escala de texto do sistema ao que o bilhete comporta.
class TicketTextScale extends StatelessWidget {
  const TicketTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: TicketMetrics.maxTextScale,
        child: child,
      );
}
