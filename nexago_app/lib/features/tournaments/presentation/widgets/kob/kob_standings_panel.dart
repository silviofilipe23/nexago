import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';
import 'package:nexago_app/core/ui/nexa_segmented_control.dart';

import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_category.dart';
import '../../../domain/kob/kob_phase_texts.dart';
import '../../../domain/kob/kob_phases_view.dart';
import '../../../domain/kob/kob_round_scores.dart';
import '../../../domain/kob/kob_words.dart';
import '../../../domain/tournament_detail_logic.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import 'kob_overall_card.dart';
import 'kob_table_card.dart';

/// A aba "Tabela" do Rei/Rainha da Praia: só a pontuação individual, para
/// acompanhar rodada a rodada. Os jogos, a final e o pódio ficam em "Fases".
class KobStandingsPanel extends StatefulWidget {
  const KobStandingsPanel({
    super.key,
    required this.offer,
    required this.categoryCards,
    required this.athleteTeamIds,
    this.bottomPadding = AppSpacing.xxl,
  });

  final TournamentCategoryOffer offer;

  /// Só os cards desta categoria.
  final List<TournamentMatchCardViewModel> categoryCards;
  final Set<String> athleteTeamIds;
  final double bottomPadding;

  @override
  State<KobStandingsPanel> createState() => _KobStandingsPanelState();
}

class _KobStandingsPanelState extends State<KobStandingsPanel> {
  /// `null` = acompanha a última fase montada.
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final muted =
        AppTypography.bodyM.copyWith(color: context.themeColors.onSurfaceMuted);
    final words = kobWordsForCategory(widget.offer);
    final view = buildKobPhasesView(
      state: widget.offer.kob ??
          const KobCategoryState(config: KobConfig.fallback),
      categoryMatches: [for (final c in widget.categoryCards) c.match],
      myTeamIds: widget.athleteTeamIds,
    );

    if (!view.hasMatches) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child:
            Text(kobNoMatchesText, textAlign: TextAlign.center, style: muted),
      );
    }

    final stages = view.stages;
    final latest = stages.lastWhere((s) => s.built, orElse: () => stages.first);
    final stage = stages.where((s) => s.stage == _picked).firstOrNull ?? latest;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        0,
        AppSpacing.screenH,
        widget.bottomPadding,
      ),
      children: [
        if (stages.length > 1) ...[
          NexaSegmentedControl<int>(
            segments: [
              for (final s in stages)
                NexaSegment(
                  value: s.stage,
                  label: kobPhaseSegmentLabel(
                    KobPhaseKey.stage(s.stage),
                    phaseCount: stages.length,
                  ),
                ),
            ],
            selected: stage.stage,
            onChanged: (picked) => setState(() => _picked = picked),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        ..._stage(
          context,
          config: view.config,
          stage: stage,
          words: words,
          muted: muted,
        ),
      ],
    );
  }

  List<Widget> _stage(
    BuildContext context, {
    required KobConfig config,
    required KobStageView stage,
    required KobWords words,
    required TextStyle muted,
  }) {
    final colors = context.themeColors;
    final athletes = KobAthletes.fromCards(widget.categoryCards);
    final overall = kobOverallRows(stage, words);

    return [
      Text(
        kobStageHeading(stage),
        style: AppTypography.eyebrow.copyWith(color: colors.brandText),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(kobStageRule(config, stage.stage, words), style: muted),
      if (kobStageHasLiveMatch(stage)) ...[
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Tem jogo ao vivo. O resultado entra na tabela quando ele terminar.',
          style: muted,
        ),
      ],
      if (!stage.built && stage.stage > 1) ...[
        const SizedBox(height: AppSpacing.md),
        NexaCard(
          child: Text(
            kobStageWaiting(stage),
            style: AppTypography.bodyM.copyWith(color: colors.onSurface),
          ),
        ),
      ],
      for (final table in stage.tables) ...[
        const SizedBox(height: AppSpacing.md),
        KobTableCard(
          table: table,
          title: kobTableTitle(stage, table),
          athletes: athletes,
          words: words,
          scoresOf: (id) => kobRoundScoresOf(stage, table.groupId, id),
        ),
      ],
      if (overall.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        KobOverallCard(
          title: _overallTitle(
            complete: stage.complete,
            isDecisive: stage.stage == config.decisiveStage,
          ),
          rows: overall,
          athletes: athletes,
          words: words,
        ),
      ],
      if (stage.tables.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        Text(
          'R1, R2… são os pontos que a dupla do atleta fez em cada rodada. Em '
          'verde, as vitórias.',
          style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
        ),
      ],
    ];
  }

  String _overallTitle({required bool complete, required bool isDecisive}) {
    if (isDecisive) {
      return complete
          ? 'Quem foi para a final'
          : 'Quem iria para a final agora';
    }
    return complete ? 'Quem passou de fase' : 'Quem passaria de fase agora';
  }
}
