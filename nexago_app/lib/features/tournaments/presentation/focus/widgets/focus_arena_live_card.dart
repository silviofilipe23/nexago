import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_arena_logic.dart';
import '../../../domain/focus/focus_live_board.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_row.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_match_display.dart';
import '../../../domain/tournament_matches_logic.dart';
import '../../widgets/tournament_match_card_premium_skin.dart';
import '../../widgets/tournament_match_live_badge.dart';
import '../focus_palette.dart';
import 'focus_arena_parts.dart';
import 'focus_glyph.dart';
import 'focus_pass.dart';

/// Uma quadra ao vivo no carrossel da Arena: onde é, quem joga e o placar.
class FocusArenaLiveCard extends StatelessWidget {
  const FocusArenaLiveCard({
    super.key,
    required this.card,
    required this.categoryName,
    required this.phase,
    required this.athleteTeamIds,
    required this.onCamera,
    required this.watching,
    required this.onWatch,
    required this.onTap,
  });

  final TournamentMatchCardViewModel card;
  final String categoryName;
  final String phase;
  final Set<String> athleteTeamIds;

  /// A transmissão do torneio está nesta quadra.
  final bool onCamera;

  /// O vídeo já está aberto na seção.
  final bool watching;
  final VoidCallback onWatch;
  final VoidCallback onTap;

  static String _titleOf(TournamentMatch match) {
    final court = matchCourtLabelForCard(match);
    return court.isEmpty ? 'Em quadra' : court;
  }

  /// Altura comum dos cartões de [matches], com [width] de largura cada.
  ///
  /// O cabeçalho é a única parte que cresce, com a fonte do sistema e com o nome
  /// de quadra que pede a segunda linha; placar e botões têm altura fixa.
  static double heightOf(
    BuildContext context, {
    required double width,
    required List<TournamentMatch> matches,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final stacked = focusArenaStacksText(context);
    final titleWidth =
        width -
        AppSpacing.lg * 2 -
        (stacked ? 0 : AppSpacing.sm + _LivePill.width);
    var title = 0.0;
    for (final match in matches) {
      final painter = TextPainter(
        text: TextSpan(text: _titleOf(match), style: _Head.titleStyle),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: _Head.titleMaxLines,
      )..layout(maxWidth: titleWidth);
      title = math.max(title, painter.height);
      painter.dispose();
    }
    final pill = stacked ? _LivePill.height + AppSpacing.xs : 0;
    return 184 + pill + (title + scaler.scale(12) * 1.3).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final match = card.match;
    final isMine = matchInvolvesAnyTeam(match, athleteTeamIds);
    // A dupla do atleta em cima, como no placar do Agora.
    final aOnTop = matchSideOfAnyTeam(match, athleteTeamIds) != 'B';
    final board = match.isKingOfCourt
        ? null
        : focusLiveBoardOf(match, iAmA: aOnTop);

    final title = _titleOf(match);
    final category = [
      if (categoryName.trim().isNotEmpty) categoryName.trim(),
      if (phase.isNotEmpty && !match.isPoolMatch && !match.isKingOfCourt) phase,
    ].join(' · ');
    final set = board == null
        ? ''
        : board.superTiebreak
        ? 'super tie-break'
        : board.myGames != null
        ? '${board.setNumber}º set ${board.myGames}–${board.theirGames}'
        : '${board.setNumber}º set';

    final top = focusArenaSideLines(
      match,
      aOnTop ? card.teamA : card.teamB,
      isA: aOnTop,
    );
    final bottom = focusArenaSideLines(
      match,
      aOnTop ? card.teamB : card.teamA,
      isA: !aOnTop,
    );
    String spoken(List<String>? lines) =>
        lines?.join(' ').replaceAll('\u00A0', ' ') ?? 'a definir';

    return FocusArenaSurface(
      semanticLabel: [
        '$title, ao vivo',
        if (isMine) 'Sua partida',
        if (category.isNotEmpty) category,
        if (match.isKingOfCourt)
          phase
        else ...[
          '${spoken(top)} contra ${spoken(bottom)}',
          if (board != null) 'Placar: ${spokenScoreLine(board.line)}',
        ],
        'Ver partida',
      ].join('. ').replaceAll(' · ', ', '),
      color: onCamera ? FocusPalette.cameraSurface : AppColors.surfaceSheet,
      radius: AppRadii.xlAll,
      borderColor: isMine ? AppColors.brand : null,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ExcludeSemantics(
              child: _Head(
                title: title,
                category: category,
                set: set,
                stage: focusArenaStageOf(match),
              ),
            ),
            ExcludeSemantics(
              child: match.isKingOfCourt
                  ? _KocBody(phase: phase)
                  : Column(
                      children: [
                        _Side(
                          lines: top,
                          isMine: isMine,
                          sets: board?.mySets ?? 0,
                          points: board?.myPoints,
                          showsSets: _showsSets(board),
                        ),
                        _Side(
                          lines: bottom,
                          isMine: false,
                          sets: board?.theirSets ?? 0,
                          points: board?.theirPoints,
                          showsSets: _showsSets(board),
                        ),
                      ],
                    ),
            ),
            Row(
              children: [
                if (onCamera)
                  Expanded(
                    child: FocusArenaButton(
                      key: const Key('focus-arena-watch'),
                      glyph: watching ? null : FocusGlyph.play,
                      label: watching ? 'Fechar vídeo' : 'Assistir',
                      semanticLabel: watching
                          ? 'Fechar a transmissão'
                          : 'Assistir a transmissão, $title',
                      color: watching
                          ? FocusPalette.cameraRaised
                          : AppColors.live,
                      foreground: watching
                          ? AppColors.onSurface
                          : AppColors.canvas,
                      expand: true,
                      big: true,
                      onTap: onWatch,
                    ),
                  ),
                FocusArenaBell(
                  match: match,
                  labeled: !onCamera,
                  leadingGap: onCamera ? AppSpacing.sm : 0,
                  spokenMatch: title,
                  color: onCamera
                      ? FocusPalette.cameraRaised
                      : FocusPalette.track,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// No primeiro set a coluna seria um "0" embaixo do outro.
  static bool _showsSets(FocusLiveBoard? board) =>
      board != null && board.mySets + board.theirSets > 0;
}

/// "Quadra Central / Misto A · 2º set" e o selo.
class _Head extends StatelessWidget {
  const _Head({
    required this.title,
    required this.category,
    required this.set,
    required this.stage,
  });

  final String title;
  final String category;
  final String set;
  final TournamentMatchRowStage? stage;

  static const int titleMaxLines = 2;
  static final TextStyle titleStyle = AppTypography.soraRegular(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    height: 1.25,
    color: AppColors.onSurface,
  );

  @override
  Widget build(BuildContext context) {
    final meta = AppTypography.soraRegular(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.3,
      color: FocusPalette.avatarMate,
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: titleMaxLines,
          overflow: TextOverflow.ellipsis,
          style: titleStyle,
        ),
        const SizedBox(height: 2),
        LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              // Quem encolhe é a categoria: o set diz em que pé está o jogo.
              if (category.isNotEmpty)
                Flexible(
                  child: Text(
                    category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: meta.copyWith(
                      color: switch (stage) {
                        TournamentMatchRowStage.grandFinal => kMatchCardGold,
                        TournamentMatchRowStage.thirdPlace => kMatchCardBronze,
                        null => null,
                      },
                    ),
                  ),
                ),
              if (set.isNotEmpty)
                ConstrainedBox(
                  constraints: constraints,
                  child: Text(
                    category.isEmpty ? set : ' · $set',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: meta,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    if (focusArenaStacksText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _LivePill(),
          const SizedBox(height: AppSpacing.xs),
          text,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: text),
        const SizedBox(width: AppSpacing.sm),
        const _LivePill(),
      ],
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  /// Fixa, para a altura do cartão saber quanto sobra para o nome da quadra.
  static const double width = 84;
  static const double height = 24;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.live,
        borderRadius: AppRadii.pillAll,
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TournamentMatchCardLiveDot(color: AppColors.canvas),
            const SizedBox(width: 6),
            Text(
              'AO VIVO',
              textScaler: TextScaler.noScaling,
              style: AppTypography.soraRegular(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.canvas,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uma dupla e os números dela.
class _Side extends StatelessWidget {
  const _Side({
    required this.lines,
    required this.isMine,
    required this.sets,
    required this.points,
    required this.showsSets,
  });

  final List<String>? lines;
  final bool isMine;
  final int sets;
  final String? points;
  final bool showsSets;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.soraRegular(
      fontSize: 16,
      height: 1.25,
      color: isMine
          ? AppColors.brand
          : lines == null
          ? AppColors.onSurfaceMuted
          : AppColors.onSurface,
    );
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            // Encolhe em vez de cortar: as duas pessoas da dupla têm que estar
            // legíveis ao lado do placar.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in lines ?? const ['A definir'])
                    Text(line, maxLines: 1, style: style),
                ],
              ),
            ),
          ),
          if (showsSets)
            SizedBox(
              width: 36,
              child: FocusBigNumber(
                '$sets',
                height: 28,
                alignment: Alignment.centerRight,
                style: AppTypography.mono(
                  fontSize: 20,
                  color: AppColors.onSurfaceMuted,
                ),
              ),
            ),
          SizedBox(
            width: 68,
            child: FocusBigNumber(
              points ?? '–',
              height: 48,
              alignment: Alignment.centerRight,
              style: AppTypography.mono(
                fontSize: 44,
                fontWeight: FontWeight.w800,
                letterSpacing: -2,
                height: 48 / 44,
                color: AppColors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rodada King of the Court: não tem dois lados nem sets, tem fase e elenco. O
/// placar dela está na tela da partida.
class _KocBody extends StatelessWidget {
  const _KocBody({required this.phase});

  final String phase;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                phase,
                maxLines: 1,
                style: AppTypography.titleL.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Flexible(
            child: Text(
              'Rei da quadra. Toque para ver a rodada.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyS.copyWith(
                color: FocusPalette.avatarMate,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
