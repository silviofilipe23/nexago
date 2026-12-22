import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';
import 'package:nexago_app/core/ui/nexa_segmented_control.dart';

import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_category.dart';
import '../../../domain/kob/kob_labels.dart';
import '../../../domain/kob/kob_phases_view.dart';
import '../../../domain/kob/kob_words.dart';
import '../../../domain/tournament_detail_logic.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import 'kob_final_card.dart';
import 'kob_round_card.dart';
import 'kob_table_card.dart';

/// Até aqui cada segmento ainda comporta "2ª fase" num celular estreito; acima
/// disso fica só o ordinal.
const _maxPhasesWithFullLabel = 4;

/// As fases do Rei/Rainha da Praia para o atleta: as de grupos e a final, cada
/// uma com a tabela individual e os jogos de cada rodada.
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
      for (final stage in view.stages) KobPhaseKey.stage(stage.stage),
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
                label: _phaseLabel(phase, phaseCount: phases.length),
              ),
          ],
          selected: selected,
          onChanged: (phase) => setState(() => _picked = phase),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (selected.stage case final number?)
          ..._stage(
            context,
            config: view.config,
            stage: view.stages[number - 1],
            athletes: athletes,
            words: words,
          )
        else
          KobFinalCard(
            finalView: view.finalView,
            podium: view.podium,
            athletes: athletes,
            words: words,
            decisiveGroups: view.config.decisiveGroupCount,
            myTeamIds: widget.athleteTeamIds,
            onOpenMatch: widget.onOpenMatch,
          ),
      ],
    );
  }

  /// Com três fases cada segmento tem ~90 px num celular estreito, e
  /// "Classificatória" não cabe: os rótulos encurtam. O nome inteiro da fase
  /// segue no título logo abaixo.
  String _phaseLabel(KobPhaseKey phase, {required int phaseCount}) {
    final number = phase.stage;
    if (number == null) return 'Final';
    if (phaseCount <= 2) return kobStageName(number);
    return phaseCount <= _maxPhasesWithFullLabel ? '$numberª fase' : '$numberª';
  }

  /// O que é preciso para seguir adiante a partir de uma fase.
  String _ruleOf(KobConfig config, int stage, KobWords words) {
    if (stage < config.decisiveStage) {
      return 'Passam ${config.qualifiersOf(stage)} para a '
          '${kobStageName(stage + 1).toLowerCase()}.';
    }
    final finalists = words.finalistsSentence(
      decisiveGroups: config.decisiveGroupCount,
    );
    return words.isFemale
        ? '$finalists, cada uma com a parceira que escolher.'
        : '$finalists, cada um com o parceiro que escolher.';
  }

  /// O aviso de uma fase que ainda é só vagas. A classificatória nunca é.
  String _waitingOf(KobStageView stage) {
    final name = kobStageName(stage.stage).toLowerCase();
    final previous = kobStageName(stage.stage - 1).toLowerCase();
    final next = stage.hasManyGroups
        ? 'Quem passa entra num novo grupo e joga outro rodízio, todos contra '
            'todos.'
        : 'Quem passa joga um novo rodízio, todos contra todos.';
    return 'A $name é montada quando a $previous termina. $next';
  }

  List<Widget> _stage(
    BuildContext context, {
    required KobConfig config,
    required KobStageView stage,
    required KobAthletes athletes,
    required KobWords words,
  }) {
    final colors = context.themeColors;
    final title = kobStageName(stage.stage);
    final isFirst = stage.stage == 1;
    final progress =
        stage.complete ? 'ENCERRADA' : '${stage.done} DE ${stage.total} JOGOS';

    return [
      Text(
        '${title.toUpperCase()} · $progress',
        style: AppTypography.eyebrow.copyWith(color: colors.brandText),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        _ruleOf(config, stage.stage, words),
        style: AppTypography.bodyM.copyWith(color: colors.onSurfaceMuted),
      ),
      if (!stage.built && !isFirst) ...[
        const SizedBox(height: AppSpacing.md),
        NexaCard(
          child: Text(
            _waitingOf(stage),
            style: AppTypography.bodyM.copyWith(color: colors.onSurface),
          ),
        ),
      ],
      for (final table in stage.tables) ...[
        const SizedBox(height: AppSpacing.md),
        KobTableCard(
          table: table,
          title:
              isFirst || stage.hasManyGroups ? 'Grupo ${table.groupId}' : title,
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
            title: stage.hasManyGroups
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
