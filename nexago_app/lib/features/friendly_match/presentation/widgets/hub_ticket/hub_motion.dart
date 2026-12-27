import 'package:flutter/widgets.dart';

/// Tempos e curvas do hub.
abstract final class HubMotion {
  /// Assenta sem passar do ponto.
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);
  static const Curve pageCurve = Curves.easeOutQuart;

  static const Duration press = Duration(milliseconds: 180);
  static const Duration reveal = Duration(milliseconds: 420);

  /// Quanto a confirmação de "Aceitar" fica no lugar.
  static const Duration confirmHold = Duration(milliseconds: 2400);

  /// O bilhete desliza, some e fecha a altura.
  static const Duration exit = Duration(milliseconds: 380);
  static const Curve exitSize = Cubic(0.3, 0.8, 0.2, 1);
  static const Curve exitSlide = Cubic(0.4, 0, 0.6, 1);

  /// Fração da saída em que o bilhete termina de apagar.
  static const Interval exitFade = Interval(0, 300 / 380);

  static const Duration bounce = Duration(milliseconds: 420);
  static const Duration highlight = Duration(milliseconds: 1050);
  static const Duration clockTick = Duration(minutes: 1);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;

  /// Grupos mais distantes levam um pouco mais.
  static Duration pageTurn(double pages) =>
      Duration(milliseconds: 300 + (pages * 47).round().clamp(0, 160));
}
