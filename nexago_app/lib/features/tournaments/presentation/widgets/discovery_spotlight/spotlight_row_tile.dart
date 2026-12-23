import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../data/tournament_inscriptions_repository.dart';
import '../../../domain/discovery_spotlight_logic.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_date_tile.dart';
import 'spotlight_list_status_pill.dart';
import 'spotlight_steps_bar.dart';

/// Linha do modo lista: torneio ou liga. A linha inteira é o alvo do toque.
class SpotlightRowTile extends StatelessWidget {
  const SpotlightRowTile({super.key, required this.row, required this.onTap});

  final SpotlightRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenH,
              vertical: 12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SpotlightDateTile(
                  coverUrl: row.coverUrl,
                  sport: row.sport,
                  dateBig: row.dateBig,
                  dateMonth: row.dateMonth,
                  dimmed: row.dimmed,
                ),
                const SizedBox(width: 14),
                Expanded(child: _RowBody(row: row)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RowBody extends StatelessWidget {
  const _RowBody({required this.row});

  final SpotlightRow row;

  /// Com o texto em 1x a coluna fecha nos 88 da miniatura.
  static const double _gap = 5;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tournament = row.tournament;
    final trailing = row.trailingLabel?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quebra para a linha de baixo quando selo e preço não cabem lado a
        // lado (tela estreita ou texto grande).
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (row.statusLabel.isNotEmpty)
              SpotlightListStatusPill(
                label: row.statusLabel,
                tone: row.statusTone,
              ),
            if (trailing.isNotEmpty)
              Text(
                trailing,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _monoStyle(
                  spotlightListToneColor(context, row.trailingTone),
                ),
              ),
          ],
        ),
        const SizedBox(height: _gap),
        Text(
          row.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 15,
            letterSpacing: -0.2,
            height: 20 / 15,
            color: row.dimmed ? colors.onSurfaceMuted : colors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          row.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            height: 16 / 12,
            color: colors.onSurfaceMuted,
          ),
        ),
        if (row.kind == SpotlightItemKind.tournament && tournament != null)
          _LiveCountsFooter(row: row, tournamentId: tournament.id, topGap: _gap)
        else
          _RowFooter(row: row, topGap: _gap),
      ],
    );
  }
}

/// Rodapé do torneio com a contagem viva de inscritos: os contadores do
/// documento não são mantidos pelo servidor. Carregando ou com erro, vale a
/// linha como veio.
class _LiveCountsFooter extends ConsumerWidget {
  const _LiveCountsFooter({
    required this.row,
    required this.tournamentId,
    required this.topGap,
  });

  final SpotlightRow row;
  final String tournamentId;
  final double topGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref
        .watch(tournamentCategoryEnrollmentCountsProvider(tournamentId))
        .valueOrNull;
    return _RowFooter(
      row: counts == null ? row : spotlightRowWithLiveCounts(row, counts),
      topGap: topGap,
    );
  }
}

/// Uma coisa só embaixo: régua de etapas, nota ou barra de vagas.
class _RowFooter extends StatelessWidget {
  const _RowFooter({required this.row, required this.topGap});

  final SpotlightRow row;
  final double topGap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final note = row.note?.trim() ?? '';
    final fill = row.fill;

    final Widget? content;
    if (row.steps.isNotEmpty) {
      content = _Meter(
        semanticPrefix: 'Etapas',
        valueLabel: row.fillLabel,
        bar: SpotlightStepsBar(steps: row.steps),
      );
    } else if (note.isNotEmpty) {
      content = Text(
        note,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          height: 16 / 12,
          color: row.dimmed ? colors.onSurfaceMuted : colors.onSurface,
        ),
      );
    } else if (fill != null) {
      content = _Meter(
        semanticPrefix: 'Vagas preenchidas',
        valueLabel: row.fillLabel,
        bar: SpotlightFillBar(
          fill: fill,
          color: spotlightToneBarColor(context, row.fillTone),
        ),
      );
    } else {
      content = null;
    }
    if (content == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: topGap),
      child: content,
    );
  }
}

/// Barra lotada é cinza de fundo, não o cinza claro dos textos de apoio.
Color spotlightToneBarColor(BuildContext context, SpotlightTone tone) {
  return tone == SpotlightTone.muted
      ? context.themeColors.onSurfaceMuted
      : spotlightListToneColor(context, tone);
}

class _Meter extends StatelessWidget {
  const _Meter({
    required this.semanticPrefix,
    required this.valueLabel,
    required this.bar,
  });

  final String semanticPrefix;
  final String? valueLabel;
  final Widget bar;

  @override
  Widget build(BuildContext context) {
    final value = valueLabel?.trim() ?? '';
    return Semantics(
      label: value.isEmpty ? null : '$semanticPrefix: $value',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 16),
        child: Row(
          children: [
            Expanded(child: bar),
            if (value.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                value,
                maxLines: 1,
                style: _monoStyle(context.themeColors.onSurface),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

TextStyle _monoStyle(Color color) => AppTypography.mono(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 16 / 12,
      color: color,
    );
