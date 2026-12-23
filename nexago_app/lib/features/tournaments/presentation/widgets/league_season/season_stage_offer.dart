import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../discovery_spotlight/spotlight_steps_bar.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_style.dart';

/// Categoria, preço, prazo e vagas da etapa aberta.
class SeasonStageOffer extends StatelessWidget {
  const SeasonStageOffer({super.key, required this.category});

  final LeagueStageCategoryOffer category;

  @override
  Widget build(BuildContext context) {
    final onSurface = context.themeColors.onSurface;
    final blocked = category.blockedMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          category.categoryName,
          style: SeasonStyle.text(
            14,
            20,
            weight: FontWeight.w700,
            color: onSurface,
          ),
        ),
        _priceLine(context),
        if (category.total > 0) ...[
          const SizedBox(height: 12),
          SeasonSpotsMeter(category: category),
        ],
        const SizedBox(height: 8),
        _spotsLine(context),
        if (blocked != null) ...[
          const SizedBox(height: 8),
          SeasonNoticeLine(
            icon: Icons.block_rounded,
            label: blocked,
            color: posterSecondary(context),
          ),
        ],
      ],
    );
  }

  /// Preço à esquerda e prazo à direita; o prazo desce quando não cabe.
  Widget _priceLine(BuildContext context) {
    final secondary = posterSecondary(context);
    final deadline = category.deadlineLabel;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 8,
      children: [
        Text.rich(
          TextSpan(
            text: category.priceLabel,
            style: SeasonStyle.text(
              24,
              32,
              weight: FontWeight.w800,
              color: context.themeColors.onSurface,
              spacing: -0.8,
            ),
            children: [
              if (category.priceCaption.isNotEmpty)
                TextSpan(
                  text: ' ${category.priceCaption}',
                  style: SeasonStyle.text(13, 20, color: secondary, spacing: 0),
                ),
            ],
          ),
        ),
        if (deadline != null)
          Padding(
            // Alinha a linha de base com a do preço.
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              deadline,
              style: SeasonStyle.text(13, 20, color: secondary),
            ),
          ),
      ],
    );
  }

  Widget _spotsLine(BuildContext context) {
    final counter = category.spotsCounter;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            category.spotsLabel,
            style: SeasonStyle.text(
              13,
              20,
              weight: FontWeight.w700,
              color: spotlightToneColor(context, category.tone),
            ),
          ),
        ),
        if (counter != null) ...[
          const SizedBox(width: 12),
          Text(
            counter,
            style: AppTypography.mono(
              fontSize: 13,
              color: context.themeColors.onSurface,
              height: 20 / 13,
            ),
          ),
        ],
      ],
    );
  }
}

/// Uma marca por vaga até [maxMarks]; acima disso, a barra contínua.
class SeasonSpotsMeter extends StatelessWidget {
  const SeasonSpotsMeter({super.key, required this.category});

  static const int maxMarks = 24;

  /// Com muitas marcas o vão aperta, senão elas viram pontos.
  static const int _denseFrom = 17;
  static const double _height = 12;

  final LeagueStageCategoryOffer category;

  @override
  Widget build(BuildContext context) {
    final color = spotlightToneColor(context, category.tone);
    final total = category.total;
    if (total > maxMarks) {
      return ExcludeSemantics(
        child: SpotlightFillBar(
          fill: (category.enrolled / total).clamp(0, 1).toDouble(),
          color: color,
        ),
      );
    }
    final empty = context.themeColors.onSurface.withValues(alpha: 0.16);
    return Row(
      spacing: total >= _denseFrom ? 2 : 4,
      children: [
        for (var i = 0; i < total; i++)
          Expanded(
            child: Container(
              height: _height,
              decoration: BoxDecoration(
                color: i < category.enrolled ? color : empty,
                borderRadius: AppRadii.pillAll,
              ),
            ),
          ),
      ],
    );
  }
}

/// Ícone e frase curta: situação da inscrição, bloqueio, resultado que conta.
class SeasonNoticeLine extends StatelessWidget {
  const SeasonNoticeLine({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.weight = FontWeight.w600,
  });

  final IconData icon;
  final String label;
  final Color color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, size: 16, color: color),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          label,
          style: SeasonStyle.text(13, 20, weight: weight, color: color),
        ),
      ),
    ],
  );
}

/// A oferta ainda carregando.
class SeasonStageOfferSkeleton extends StatelessWidget {
  const SeasonStageOfferSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando a inscrição',
    child: ExcludeSemantics(
      child: TickerMode(
        enabled: !MediaQuery.disableAnimationsOf(context),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NexaSkeleton(width: 168, height: 16),
            SizedBox(height: 10),
            NexaSkeleton(width: 120, height: 24),
            SizedBox(height: 10),
            NexaSkeleton(height: 12, radius: AppRadii.pillAll),
            SizedBox(height: 12),
            NexaSkeleton(width: 104, height: 14),
          ],
        ),
      ),
    ),
  );
}
