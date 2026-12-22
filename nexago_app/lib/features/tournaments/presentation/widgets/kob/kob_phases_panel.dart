import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';
import 'package:nexago_app/core/ui/nexa_segmented_control.dart';

import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_category.dart';
import '../../../domain/kob/kob_phases_view.dart';
import '../../../domain/kob/kob_words.dart';
import '../../../domain/tournament_detail_logic.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import 'kob_final_card.dart';
import 'kob_round_card.dart';
import 'kob_table_card.dart';

/// As fases do Rei/Rainha da Praia para o atleta: classificatória, segunda fase
/// e final, cada uma com a tabela individual e os jogos de cada rodada.
///
/// Usado na visão da categoria e no Modo Focus: o desenho é um só para as duas
/// telas não discordarem.
class KobPhasesPanel extends StatefulWidget {
  const KobPhasesPanel({
    super.key,
    required this.offer,
    required this.categoryCards,
    required this.athleteTeamIds,
    required this.onOpenMatch,
    this.bottomPadding = AppSpacing.xxl,
  });

  final TournamentCategoryOffer offer;

  /// Só os cards desta categoria.
  final List<TournamentMatchCardViewModel> categoryCards;
  final Set<String> athleteTeamIds;
  final ValueChanged<String> onOpenMatch;
  final double bottomPadding;

  @override
  State<KobPhasesPanel> createState() => _KobPhasesPanelState();
}

class _KobPhasesPanelState extends State<KobPhasesPanel> {
  /// `null` = acompanha a fase que está valendo.
  KobPhaseKey? _picked;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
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
        child: Text(
          'Os grupos e os jogos aparecem aqui assim que o organizador fizer '
          'o sorteio.',
          textAlign: TextAlign.center,
          style: AppTypography.bodyM.copyWith(color: colors.onSurfaceMuted),
        ),
      );
    }

    final athletes = KobAthletes.fromCards(widget.categoryCards);
    final phases = [
      KobPhaseKey.stage1,
      if (view.stage2 != null) KobPhaseKey.stage2,
      KobPhaseKey.finalMatch,
    ];
    final picked = _picked;
    final selected =
        picked != null && phases.contains(picked) ? picked : view.current;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        0,
        AppSpacing.screenH,
        widget.bottomPadding,
      ),
      children: [
        NexaSegmentedControl<KobPhaseKey>(
          segments: [
            for (final phase in phases)
              NexaSegment(
                value: phase,
                label: _phaseLabel(phase, compact: phases.length > 2),
              ),
          ],
          selected: selected,
          onChanged: (phase) => setState(() => _picked = phase),
        ),
        const SizedBox(height: AppSpacing.lg),
        ...switch (selected) {
          KobPhaseKey.stage1 => _stage(
              context,
              stage: view.stage1,
              athletes: athletes,
              words: words,
              title: 'Classificatória',
              rule: view.config.hasSecondStage
                  ? 'Passam ${view.config.qualifiers} para a segunda fase.'
                  : _finalRule(words),
              waiting: '',
              showGroupNames: true,
            ),
          KobPhaseKey.stage2 => _stage(
              context,
              stage: view.stage2!,
              athletes: athletes,
              words: words,
              title: 'Segunda fase',
              rule: _finalRule(words),
              waiting:
                  'A segunda fase é montada quando a classificatória termina. '
                  'Quem passa joga um novo rodízio, todos contra todos.',
              showGroupNames: false,
            ),
          KobPhaseKey.finalMatch => [
              KobFinalCard(
                finalView: view.finalView,
                podium: view.podium,
                athletes: athletes,
                words: words,
                myTeamIds: widget.athleteTeamIds,
                onOpenMatch: widget.onOpenMatch,
              ),
            ],
        },
      ],
    );
  }

  /// Com três fases cada segmento tem ~90 px num celular estreito, e
  /// "Classificatória" não cabe: os rótulos encurtam. O nome inteiro da fase
  /// segue no título logo abaixo.
  String _phaseLabel(KobPhaseKey phase, {required bool compact}) =>
      switch (phase) {
        KobPhaseKey.stage1 => compact ? '1ª fase' : 'Classificatória',
        KobPhaseKey.stage2 => '2ª fase',
        KobPhaseKey.finalMatch => 'Final',
      };

  String _finalRule(KobWords words) => words.isFemale
      ? 'As 2 primeiras fazem a final, cada uma com a parceira que escolher.'
      : 'Os 2 primeiros fazem a final, cada um com o parceiro que escolher.';

  List<Widget> _stage(
    BuildContext context, {
    required KobStageView stage,
    required KobAthletes athletes,
    required KobWords words,
    required String title,
    required String rule,
    required String waiting,
    required bool showGroupNames,
  }) {
    final colors = context.themeColors;
    final progress =
        stage.complete ? 'ENCERRADA' : '${stage.done} DE ${stage.total} JOGOS';

    return [
      Text(
        '${title.toUpperCase()} · $progress',
        style: AppTypography.eyebrow.copyWith(color: colors.brandText),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        rule,
        style: AppTypography.bodyM.copyWith(color: colors.onSurfaceMuted),
      ),
      if (!stage.built && waiting.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        NexaCard(
          child: Text(
            waiting,
            style: AppTypography.bodyM.copyWith(color: colors.onSurface),
          ),
        ),
      ],
      for (final table in stage.tables) ...[
        const SizedBox(height: AppSpacing.md),
        KobTableCard(
          table: table,
          title: showGroupNames ? 'Grupo ${table.groupId}' : title,
          athletes: athletes,
          words: words,
        ),
      ],
      if (stage.rounds.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.xl),
        Text(
          'JOGOS',
          style: AppTypography.eyebrow.copyWith(color: colors.onSurfaceMuted),
        ),
        for (final round in stage.rounds) ...[
          const SizedBox(height: AppSpacing.sm),
          KobRoundCard(
            round: round,
            title: showGroupNames && stage.tables.length > 1
                ? 'Grupo ${round.groupId} · Rodada ${round.round}'
                : 'Rodada ${round.round}',
            athletes: athletes,
            words: words,
            myTeamIds: widget.athleteTeamIds,
            onOpenMatch: widget.onOpenMatch,
          ),
        ],
      ],
    ];
  }
}
