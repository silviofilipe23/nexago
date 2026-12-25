import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';

/// Peças que a linha da classificação, a cápsula de quem olha e a lista de
/// quem já entrou dividem.

/// Sora com a altura de linha em pontos e a folga repartida em cima e embaixo.
TextStyle rankingRowText({
  required double size,
  required double line,
  required FontWeight weight,
  Color color = RankingPalette.ink,
  double letterSpacing = -0.2,
}) => AppTypography.soraRegular(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: line / size,
  letterSpacing: letterSpacing,
).copyWith(leadingDistribution: TextLeadingDistribution.even);

/// O mesmo em JetBrains Mono, para número.
TextStyle rankingRowMono({
  required double size,
  required double line,
  Color color = RankingPalette.ink,
  double letterSpacing = -0.5,
}) => AppTypography.mono(
  fontSize: size,
  color: color,
  height: line / size,
  letterSpacing: letterSpacing,
).copyWith(leadingDistribution: TextLeadingDistribution.even);

/// Conteúdo centrado e limitado no tablet; o fundo fica com quem chama.
class RankingRowWidth extends StatelessWidget {
  const RankingRowWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: RankingMetrics.maxContentWidth,
      ),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// Alça da folha, no alto ao centro. Decorativa.
class RankingRowHandle extends StatelessWidget {
  const RankingRowHandle({super.key});

  static const double topGap = 8;
  static const double _width = 36;
  static const double _height = 4;

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: topGap),
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: RankingPalette.handle,
        shape: StadiumBorder(),
      ),
      child: SizedBox(width: _width, height: _height),
    ),
  );
}

/// Seta e texto de quem ganhou ou perdeu posição. Sem movimento, não desenha.
class RankingRowMove extends StatelessWidget {
  const RankingRowMove({
    super.key,
    required this.delta,
    required this.label,
    this.mono = false,
  });

  static const double _size = 13;
  static const double _line = 18;
  static const double _gap = 2;

  final int? delta;
  final String label;

  /// Só o número, na coluna de posição.
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final delta = this.delta ?? 0;
    if (delta == 0) return const SizedBox.shrink();
    final color = delta > 0 ? RankingPalette.up : RankingPalette.down;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          delta > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          size: _size,
          color: color,
        ),
        const SizedBox(width: _gap),
        Text(
          label,
          maxLines: 1,
          style: mono
              ? rankingRowMono(size: _size, line: _line, color: color)
              : rankingRowText(
                  size: _size,
                  line: _line,
                  weight: FontWeight.w700,
                  color: color,
                ),
        ),
      ],
    );
  }
}

/// Pontos à direita, com a unidade embaixo.
class RankingRowPoints extends StatelessWidget {
  const RankingRowPoints({
    super.key,
    required this.points,
    required this.unit,
    required this.size,
    required this.unitColor,
  });

  static const double _line = 22;

  final int points;
  final String unit;
  final double size;
  final Color unitColor;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(
        '$points',
        maxLines: 1,
        style: rankingRowMono(size: size, line: _line, letterSpacing: -0.8),
      ),
      RankingRowSupport(unit, color: unitColor),
    ],
  );
}

/// Segunda linha: 13/500 em uma linha.
class RankingRowSupport extends StatelessWidget {
  const RankingRowSupport(
    this.text, {
    super.key,
    this.color = RankingPalette.softInk,
    this.weight = FontWeight.w500,
  });

  final String text;
  final Color color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: rankingRowText(size: 13, line: 18, weight: weight, color: color),
  );
}

/// Nome de uma pessoa: 16 em uma linha, com reticências.
class RankingRowName extends StatelessWidget {
  const RankingRowName(this.name, {super.key, this.strong = false});

  /// Altura da linha na escala 1.
  static const double line = 21;

  final String name;
  final bool strong;

  @override
  Widget build(BuildContext context) => Text(
    name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: rankingRowText(
      size: 16,
      line: line,
      weight: strong ? FontWeight.w700 : FontWeight.w600,
      letterSpacing: -0.4,
    ),
  );
}
