import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_button.dart';
import 'season_fit.dart';
import 'season_page_frame.dart';
import 'season_stage_cover.dart';
import 'season_stage_extras.dart';
import 'season_stage_offer.dart';
import 'season_stage_podium.dart';
import 'season_style.dart';

/// Etapa encerrada: o resultado de quem olha, o pódio da categoria e os
/// caminhos para o pódio inteiro e o torneio.
class SeasonStageFinishedPage extends StatelessWidget {
  const SeasonStageFinishedPage({
    super.key,
    required this.page,
    required this.onOpenPodium,
    required this.onOpenTournament,
    required this.onOpenTeam,
  });

  final LeagueStageFinishedPage page;
  final ValueChanged<String> onOpenPodium;
  final ValueChanged<String> onOpenTournament;
  final ValueChanged<String> onOpenTeam;

  /// Etapa concluída pelo organizador sem torneio publicado: nada para abrir.
  bool get _hasTournament => page.tournamentId.isNotEmpty;

  @override
  Widget build(BuildContext context) => SeasonFitBuilder(builder: _page);

  Widget _page(BuildContext context, SeasonFit fit) {
    // No claro o corte da capa já separa: o fio logo abaixo sobraria.
    final hasRuleBelowCover = context.themeColors.isDark;
    final hasOthers = page.otherTournaments.isNotEmpty;
    final coverGap = SeasonStageCover.gapBelow(context, fit);
    return SeasonPageFrame(
      fit: fit,
      footer: _hasTournament ? _actions() : null,
      children: [
        Expanded(child: _cover(fit)),
        if (hasOthers)
          SeasonInset(
            top: coverGap,
            child: SeasonOtherTournaments(
              tournaments: page.otherTournaments,
              onOpen: onOpenTournament,
              hasRule: hasRuleBelowCover,
            ),
          ),
        if (page.podium.isNotEmpty) ...[
          SeasonInset(
            top: hasOthers ? fit.blockGap : coverGap,
            child: _podiumTitle(
              context,
              fit,
              hasRule: hasOthers || hasRuleBelowCover,
            ),
          ),
          SizedBox(height: fit.blockGap),
          SeasonInset(
            child: SeasonStagePodium(
              steps: page.podium,
              onOpenTeam: onOpenTeam,
              fit: fit,
            ),
          ),
        ],
      ],
    );
  }

  Widget _actions() => Row(
    spacing: 8,
    children: [
      Expanded(
        child: SeasonButton(
          label: 'Ver pódio',
          look: SeasonButtonLook.solid,
          minHeight: 48,
          fontSize: 14,
          onTap: () => onOpenPodium(page.tournamentId),
        ),
      ),
      Expanded(
        child: SeasonButton(
          label: 'Abrir torneio',
          look: SeasonButtonLook.neutral,
          minHeight: 48,
          fontSize: 14,
          onTap: () => onOpenTournament(page.tournamentId),
        ),
      ),
    ],
  );

  Widget _cover(SeasonFit fit) {
    final open = _hasTournament
        ? () => onOpenTournament(page.tournamentId)
        : null;
    return SeasonStageCover(
      fit: fit,
      sport: page.sport,
      coverUrl: page.coverUrl,
      onTap: open,
      topVeil: 0.36,
      middleVeil: 0.16,
      stops: const [0, 0.32, 0.68, 0.94],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SeasonStageHeader(
            stageLabel: page.stageLabel,
            statusLabel: page.statusLabel,
            statusTone: SpotlightTone.muted,
            isDone: true,
          ),
          SizedBox(height: fit.isCompact ? 4 : 8),
          const Spacer(),
          IgnorePointer(child: _lead(fit)),
          SizedBox(height: fit.isRoomy ? 16 : 10),
          SeasonTournamentInfo(
            name: page.tournamentName,
            lines: [page.dateLine, page.placeLine],
            nameSize: 20,
            nameLine: 24,
            nameSpacing: -0.6,
            onTap: open,
          ),
        ],
      ),
    );
  }

  Widget _lead(SeasonFit fit) {
    final result = page.viewerResult;
    if (result != null) return _ViewerResult(result: result, fit: fit);
    final missed = page.missedNote;
    if (missed != null) return _MissedNote(note: missed, fit: fit);
    return _DateLead(
      dateLine: page.dateLine,
      dateTitle: page.dateTitle,
      detail: page.enrolledLabel,
    );
  }

  Widget _podiumTitle(
    BuildContext context,
    SeasonFit fit, {
    required bool hasRule,
  }) {
    final scored = page.scoredLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasRule) ...[
          const SeasonRule(),
          SizedBox(height: fit.isRoomy ? 16 : 12),
        ],
        Semantics(
          header: true,
          child: Text(
            'Pódio ${page.podiumCategoryName}'.trim(),
            style: SeasonStyle.text(
              14,
              20,
              weight: FontWeight.w700,
              color: context.themeColors.onSurface,
            ),
          ),
        ),
        if (scored != null)
          Text(
            scored,
            style: SeasonStyle.text(
              12,
              16,
              weight: FontWeight.w400,
              color: posterSecondary(context),
            ),
          ),
      ],
    );
  }
}

/// "5º", os pontos ao lado e, embaixo, se o resultado conta.
class _ViewerResult extends StatelessWidget {
  const _ViewerResult({required this.result, required this.fit});

  /// Até aqui é colocação ("12º"); acima, fase ("Quartas"), em corpo menor.
  static const int _placeLength = 3;

  final LeagueStageViewerResult result;
  final SeasonFit fit;

  @override
  Widget build(BuildContext context) {
    final isPlace = result.placeLabel.length <= _placeLength;
    final (size, line, spacing) = switch ((fit, isPlace)) {
      (SeasonFit.roomy, true) => (88.0, 80.0, -5.0),
      (SeasonFit.normal, true) => (72.0, 64.0, -4.0),
      (SeasonFit.compact, true) => (52.0, 48.0, -3.0),
      (SeasonFit.compact, false) => (40.0, 44.0, -1.6),
      (_, false) => (48.0, 52.0, -2.0),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                flex: 3,
                child: Transform.translate(
                  offset: Offset(isPlace ? -2 : -1, 0),
                  child: SeasonGiantText(
                    value: result.placeLabel,
                    size: size,
                    line: line,
                    spacing: spacing,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(flex: 2, child: _points()),
            ],
          ),
        ),
        if (result.note.isNotEmpty) ...[
          SizedBox(height: fit.isRoomy ? 8 : 4),
          SeasonNoticeLine(
            icon: result.counts ? Icons.check_rounded : Icons.remove_rounded,
            label: result.note,
            color: result.counts ? AppColors.win : SeasonStyle.photoSecondary,
          ),
        ],
      ],
    );
  }

  Widget _points() => Padding(
    padding: EdgeInsets.only(bottom: fit.isCompact ? 0 : 4),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Seu resultado',
          style: SeasonStyle.text(
            13,
            20,
            weight: FontWeight.w600,
            color: SeasonStyle.photoSecondary,
          ),
        ),
        Text(
          result.pointsLabel,
          style: SeasonStyle.text(
            20,
            24,
            weight: FontWeight.w800,
            color: AppColors.white,
            spacing: -0.4,
          ),
        ),
      ],
    ),
  );
}

/// "Sem pontos nesta etapa" grande e o resto da nota embaixo.
class _MissedNote extends StatelessWidget {
  const _MissedNote({required this.note, required this.fit});

  final String note;
  final SeasonFit fit;

  @override
  Widget build(BuildContext context) {
    final (title, detail) = splitFirstSentence(note);
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            // Longe da figura da capa. Com maxWidth a altura medida antes de
            // desenhar sairia de uma linha a menos.
            padding: const EdgeInsets.only(right: 88),
            child: Text(
              title,
              style: SeasonStyle.text(
                fit.isCompact ? 24 : 28,
                fit.isCompact ? 28 : 32,
                weight: FontWeight.w800,
                color: AppColors.white,
                spacing: -1,
              ),
            ),
          ),
          if (detail.isNotEmpty) ...[
            SizedBox(height: fit.isRoomy ? 8 : 4),
            Text(
              detail,
              style: SeasonStyle.text(
                13,
                20,
                weight: FontWeight.w600,
                color: SeasonStyle.photoSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Separa a primeira frase (sem o ponto, vai em corpo grande) do resto.
@visibleForTesting
(String, String) splitFirstSentence(String note) {
  final end = note.indexOf('. ');
  if (end >= 0) return (note.substring(0, end), note.substring(end + 2));
  final title = note.endsWith('.') ? note.substring(0, note.length - 1) : note;
  return (title, '');
}

/// A data grande de quem só visita a liga, com o número de inscritas.
class _DateLead extends StatelessWidget {
  const _DateLead({
    required this.dateLine,
    required this.dateTitle,
    required this.detail,
  });

  final String dateLine;

  /// "10 e 11 out"; vazio cai na [dateLine] até a vírgula.
  final String dateTitle;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    final title = dateTitle.isEmpty ? dateLine.split(', ').first : dateTitle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty)
          Transform.translate(
            offset: const Offset(-2, 0),
            child: SeasonGiantText(
              value: title,
              size: 40,
              line: 44,
              spacing: -1.6,
            ),
          ),
        if (detail != null) ...[
          const SizedBox(height: 4),
          Text(
            detail,
            style: SeasonStyle.text(
              13,
              20,
              weight: FontWeight.w600,
              color: SeasonStyle.photoSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
