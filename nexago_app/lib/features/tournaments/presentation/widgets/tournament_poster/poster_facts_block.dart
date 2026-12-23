import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_row_tile.dart'
    show spotlightToneBarColor;
import '../discovery_spotlight/spotlight_steps_bar.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'poster_atoms.dart';

const _sidePadding = EdgeInsets.symmetric(horizontal: AppSpacing.screenH);

/// Quando e onde, lado a lado; em tela estreita ou com texto grande, um
/// embaixo do outro.
class PosterFactsBlock extends StatelessWidget {
  const PosterFactsBlock({super.key, required this.facts});

  /// Largura (na escala 1x do texto) em que as duas colunas cabem.
  static const double _twoColumnsWidth = 300;

  /// A data não passa disto, para o local ter espaço.
  static const double _dateMaxShare = 0.6;

  final PosterFacts facts;

  @override
  Widget build(BuildContext context) {
    final when = _Fact(
      title: facts.dateTitle,
      subtitle: facts.dateSubtitle,
      titleSize: 22,
      titleWeight: FontWeight.w800,
    );
    final where = _Fact(
      title: facts.placeTitle,
      subtitle: facts.placeSubtitle,
      titleSize: 16,
      titleWeight: FontWeight.w700,
      titleMaxLines: 2,
    );
    return Padding(
      padding: _sidePadding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          if (width / textScale < _twoColumnsWidth) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [when, const SizedBox(height: 8), where],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width * _dateMaxShare),
                child: when,
              ),
              const SizedBox(width: 24),
              Expanded(child: where),
            ],
          );
        },
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.title,
    required this.subtitle,
    required this.titleSize,
    required this.titleWeight,
    this.titleMaxLines = 1,
  });

  static const double _titleLine = 28;

  final String title;
  final String? subtitle;
  final double titleSize;
  final FontWeight titleWeight;
  final int titleMaxLines;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle?.trim() ?? '';
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: titleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: titleSize,
              fontWeight: titleWeight,
              color: context.themeColors.onSurface,
              letterSpacing: titleSize >= 22 ? -0.5 : null,
              height: _titleLine / titleSize,
            ),
          ),
          if (subtitle.isNotEmpty)
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: posterSecondary(context),
                height: 20 / 13,
              ),
            ),
        ],
      ),
    );
  }
}

/// Vagas do torneio: quantas restam, a barra fina e o prazo.
class PosterCapacityBlock extends StatelessWidget {
  const PosterCapacityBlock({super.key, required this.capacity});

  final PosterCapacity capacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final counter = capacity.counter;
    final fill = capacity.fill;
    final note = capacity.note?.trim() ?? '';
    return Padding(
      padding: _sidePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    capacity.label,
                    style: AppTypography.soraRegular(
                      fontSize: 14,
                      color: colors.onSurface,
                      height: 20 / 14,
                    ),
                  ),
                ),
                if (counter != null) ...[
                  const SizedBox(width: 12),
                  Text(
                    counter,
                    style: AppTypography.mono(
                      fontSize: 13,
                      color: colors.onSurface,
                      height: 20 / 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (fill != null) ...[
            const SizedBox(height: 8),
            SpotlightFillBar(
              fill: fill,
              color: spotlightToneBarColor(context, capacity.tone),
            ),
          ],
          if (note.isNotEmpty) ...[
            SizedBox(height: fill == null ? 4 : 8),
            Text(
              note,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: posterSecondary(context),
                height: 20 / 13,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Situação da inscrição do atleta, no lugar das vagas.
class PosterMyStatusBlock extends StatelessWidget {
  const PosterMyStatusBlock({super.key, required this.status, this.onTap});

  static const double _minHeight = 56;

  final PosterMyStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final detail = status.detail?.trim() ?? '';
    return Padding(
      padding: _sidePadding,
      child: PosterPressable(
        onTap: onTap,
        semanticLabel: [status.title, if (detail.isNotEmpty) detail].join(', '),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _minHeight),
          child: Row(
            children: [
              _StatusDisc(tone: status.tone),
              const SizedBox(width: 12),
              Expanded(
                child: _StatusText(title: status.title, detail: detail),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 12),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 24,
                  color: colors.onSurfaceMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusDisc extends StatelessWidget {
  const _StatusDisc({required this.tone});

  static const double _size = 44;

  final SpotlightTone tone;

  IconData get _icon => switch (tone) {
    SpotlightTone.win => Icons.check_rounded,
    SpotlightTone.pending => Icons.schedule_rounded,
    SpotlightTone.live => Icons.priority_high_rounded,
    SpotlightTone.invite => Icons.person_add_alt_rounded,
    _ => Icons.confirmation_number_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final ink = spotlightToneColor(context, tone);
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ink.withValues(alpha: 0.12),
      ),
      child: Icon(_icon, size: 22, color: ink),
    );
  }
}

class _StatusText extends StatelessWidget {
  const _StatusText({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 16,
            color: context.themeColors.onSurface,
            height: 24 / 16,
          ),
        ),
        if (detail.isNotEmpty)
          Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: posterSecondary(context),
              height: 20 / 13,
            ),
          ),
      ],
    );
  }
}
