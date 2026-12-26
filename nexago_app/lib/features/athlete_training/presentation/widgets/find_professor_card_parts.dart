import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/public_professor.dart';
import 'find_professor_style.dart';

/// Superfície da carta. Mais baixa que [minHeight] (teclado aberto, celular
/// deitado), rola por dentro em vez de estourar.
class FindProfessorCardShell extends StatelessWidget {
  const FindProfessorCardShell({
    super.key,
    this.minHeight = 0,
    required this.child,
  });

  final double minHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.deckCard,
        borderRadius: BorderRadius.circular(FindProfessorMetrics.cardRadius),
      ),
      foregroundDecoration: colors.isDark
          ? null
          : BoxDecoration(
              borderRadius:
                  BorderRadius.circular(FindProfessorMetrics.cardRadius),
              border: Border.all(color: colors.deckSoft),
            ),
      child: LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: SizedBox(
            height: math.max(box.maxHeight, minHeight),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A nota ocupa a altura que sobrar, até o tamanho do desenho, com as
/// avaliações empilhadas à direita.
class FindProfessorRating extends StatelessWidget {
  const FindProfessorRating({
    super.key,
    required this.professor,
    required this.scale,
  });

  final PublicProfessor professor;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final count = professor.ratingCount;
    final star = Icon(Icons.star_rounded, size: 20, color: colors.onSurface);
    final total = Text(
      '$count',
      style: AppTypography.mono(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        height: 1.2,
        color: colors.onSurface,
      ),
    );
    return LayoutBuilder(
      builder: (_, box) {
        final height = math.min(112 * scale, box.maxHeight);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: _number(height * 150 / 112, colors.onSurface),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              key: Key('find-professor-reviews-${professor.professorUid}'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                star,
                const SizedBox(height: 1),
                total,
                const SizedBox(height: 1),
                Text(
                  findProfessorReviews(count),
                  style: findProfessorSora(
                    12,
                    14,
                    FontWeight.w600,
                    colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _number(double size, Color color) {
    final label = professorRatingLabel(professor.rating!);
    final comma = label.indexOf(',');
    return Transform.translate(
      offset: Offset(size * 0.053, 0),
      child: Text.rich(
        // A vírgula da mono ocupa uma casa inteira: aperta os lados.
        TextSpan(
          children: [
            TextSpan(
              text: label.substring(0, comma),
              style: TextStyle(letterSpacing: -size * 0.217),
            ),
            TextSpan(
              text: ',',
              style: TextStyle(letterSpacing: -size * 0.237),
            ),
            TextSpan(text: label.substring(comma + 1)),
          ],
        ),
        key: Key('find-professor-rating-${professor.professorUid}'),
        softWrap: false,
        overflow: TextOverflow.visible,
        textScaler: TextScaler.noScaling,
        style: AppTypography.mono(
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: -size / 15,
          height: 112 / 150,
          color: color,
        ).copyWith(leadingDistribution: TextLeadingDistribution.even),
      ),
    );
  }
}

/// Quem ainda não tem nota.
class FindProfessorUnrated extends StatelessWidget {
  const FindProfessorUnrated({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final star = 40 * scale;
    return Align(
      alignment: Alignment.bottomLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Transform.translate(
              offset: Offset(-star * 0.1, 0),
              child: Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Icon(
                      Icons.star_outline_rounded,
                      size: star,
                      color: colors.onSurfaceMuted,
                    ),
                ],
              ),
            ),
            SizedBox(height: 10 * scale),
            Text(
              'Sem avaliações\nainda',
              style: findProfessorSora(
                  24, 29, FontWeight.w700, colors.onSurface,
                  spacing: -0.6),
            ),
          ],
        ),
      ),
    );
  }
}

/// Coluna "rótulo / valor" da carta. [mono] para distância e preço.
class FindProfessorFact extends StatelessWidget {
  const FindProfessorFact(this.label, this.value,
      {super.key, this.mono = false});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final style = mono
        ? AppTypography.mono(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.5,
            height: 32 / 26,
            color: colors.onSurface,
          ).copyWith(wordSpacing: -6)
        : findProfessorSora(19, 32, FontWeight.w800, colors.onSurface,
            spacing: -0.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              findProfessorSora(12, 16, FontWeight.w600, colors.onSurfaceMuted),
        ),
        const SizedBox(height: 1),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value.replaceAll('\u00A0', ' '),
            softWrap: false,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// "Contato pedido", no lugar do botão.
class FindProfessorRequested extends StatelessWidget {
  const FindProfessorRequested({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: ShapeDecoration(
          color: colors.pending.withValues(alpha: 0.14),
          shape: const StadiumBorder(),
        ),
        child: Row(
          children: [
            Icon(Icons.check_rounded, size: 24, color: colors.pending),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Contato pedido',
                      style: findProfessorSora(
                          14, 18, FontWeight.w800, colors.pending),
                    ),
                    Text(
                      'Aguardando $name',
                      style: findProfessorSora(
                          11.5, 15, FontWeight.w600, colors.onSurface),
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
