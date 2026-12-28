import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/arena_review_pulso_logic.dart';

/// Banho de luz da foto: ela perde a cor e recebe a tinta do humor por cima.
@immutable
class PulsoTone {
  const PulsoTone({required this.matrix, required this.tint});

  /// Matriz de cor aplicada na foto.
  final List<double> matrix;

  /// Tinta multiplicada sobre a foto, de cima para baixo.
  final LinearGradient tint;

  ColorFilter get filter => ColorFilter.matrix(matrix);

  static const PulsoTone _plain = PulsoTone(
    matrix: [
      1, 0, 0, 0, 0, //
      0, 1, 0, 0, 0, //
      0, 0, 1, 0, 0, //
      0, 0, 0, 1, 0, //
    ],
    tint: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.white, AppColors.white],
      stops: [0, 1],
    ),
  );

  /// Aurora sobre o pôr do sol.
  static final PulsoTone _good = PulsoTone(
    matrix: _grey(brightness: 2, contrast: 1.05),
    tint: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        AppColors.win,
        AppColors.win,
        Color(0xFFA6D873),
        Color(0xFFFFB45C),
        Color(0xFFFF7F30),
      ],
      stops: [0, 0.33, 0.5, 0.64, 1],
    ),
  );

  /// Âmbar seco.
  static final PulsoTone _regular = PulsoTone(
    matrix: _grey(brightness: 1.6),
    tint: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.pending, Color(0xFFEDB64A), Color(0xFFC98F52)],
      stops: [0, 0.41, 0.72],
    ),
  );

  /// Frio, com o vermelho só nas luzes do alto.
  static final PulsoTone _bad = PulsoTone(
    matrix: _grey(brightness: 1.35),
    tint: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFFE8564E),
        Color(0xFFB4606C),
        Color(0xFF7D7F9C),
        Color(0xFF66708E),
      ],
      stops: [0, 0.31, 0.59, 1],
    ),
  );

  factory PulsoTone.of(ArenaPulsoMood mood) => switch (mood) {
        ArenaPulsoMood.none => _plain,
        ArenaPulsoMood.good => _good,
        ArenaPulsoMood.regular => _regular,
        ArenaPulsoMood.bad => _bad,
      };

  /// Tons de cinza com brilho e contraste, nos pesos de luminância do padrão.
  static List<double> _grey({required double brightness, double contrast = 1}) {
    final gain = brightness * contrast;
    final shift = (0.5 - 0.5 * contrast) * 255;
    final row = [0.2126 * gain, 0.7152 * gain, 0.0722 * gain, 0.0, shift];
    return [...row, ...row, ...row, 0, 0, 0, 1, 0];
  }

  static PulsoTone lerp(PulsoTone a, PulsoTone b, double t) => PulsoTone(
        matrix: [
          for (var i = 0; i < a.matrix.length; i++)
            a.matrix[i] + (b.matrix[i] - a.matrix[i]) * t,
        ],
        tint: LinearGradient.lerp(a.tint, b.tint, t)!,
      );
}

class PulsoToneTween extends Tween<PulsoTone> {
  PulsoToneTween({super.end});

  @override
  PulsoTone lerp(double t) => PulsoTone.lerp(begin!, end!, t);
}
