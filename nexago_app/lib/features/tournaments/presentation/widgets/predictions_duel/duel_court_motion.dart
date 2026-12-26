import 'package:flutter/animation.dart';

/// Tempos e curvas da quadra. Com as animações do sistema desligadas, quem usa
/// troca os tempos por zero.
abstract final class DuelCourtMotion {
  /// A rede cedendo.
  static const Duration net = Duration(milliseconds: 320);
  static const Curve netCurve = Cubic(0.2, 0.8, 0.2, 1);

  /// Areia, tinta e aro trocando de cor.
  static const Duration tone = Duration(milliseconds: 220);

  /// A bola se acomodando, com uma passada leve do ponto.
  static const Duration ball = Duration(milliseconds: 340);
  static const Curve ballCurve = Cubic(0.25, 1.35, 0.45, 1);

  /// "Seu palpite" subindo sob a bola.
  static const Duration label = Duration(milliseconds: 240);
}
