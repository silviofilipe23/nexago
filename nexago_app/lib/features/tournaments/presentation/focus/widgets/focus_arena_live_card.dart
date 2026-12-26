import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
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
    this.position,
    required this.onCamera,
    required this.watching,
    required this.onWatch,
    required this.onTap,
  });

  final TournamentMatchCardViewModel card;
  final String categoryName;
  final String phase;
  final Set<String> athleteTeamIds;

  /// "Quadra 2 de 4" para o leitor de tela, que não vê os pontos do carrossel.
  final (int, int)? position;

  /// A transmissão do torneio está nesta quadra.
  final bool onCamera;

  /// O vídeo já está aberto na seção.
  final bool watching;
  final VoidCallback onWatch;
  final VoidCallback onTap;

  TournamentMatch get _match => card.match;
  bool get _isMine => matchInvolvesAnyTeam(_match, athleteTeamIds);

  /// A dupla do atleta em cima, como no placar do Agora.
  bool get _aOnTop => matchSideOfAnyTeam(_match, athleteTeamIds) != 'B';

  FocusLiveBoard? get _board =>
      _match.isKingOfCourt ? null : focusLiveBoardOf(_match, iAmA: _aOnTop);

  String get _title {
    final court = matchCourtLabelForCard(_match);
    return court.isEmpty ? 'Em quadra' : court;
  }

  /// Como o organizador chama o jogo. Na rodada King of the Court o número é o
  /// da rodada, que a fase já traz.
  String get _number => _match.matchNumber > 0 && !_match.isKingOfCourt
      ? 'Jogo ${_match.matchNumber}'
      : '';

  /// "Misto B · Grupo B".
  String get _category => [
    if (categoryName.trim().isNotEmpty) categoryName.trim(),
    if (phase.isNotEmpty && !_match.isKingOfCourt) phase,
  ].join(' · ');

  String get _set {
    final board = _board;
    if (board == null) return '';
    if (board.superTiebreak) return 'super tie-break';
    final set = '${board.setNumber}º set';
    return board.myGames == null
        ? set
        : '$set ${board.myGames}–${board.theirGames}';
  }

  List<String>? _sideLines({required bool top}) {
    final isA = top == _aOnTop;
    return focusArenaSideLines(_match, isA ? card.teamA : card.teamB, isA: isA);
  }

  /// Altura comum de [cards], com [width] de largura cada.
  ///
  /// Botões e placar têm altura fixa. Crescem o cabeçalho (fonte do sistema,
  /// quadra ou categoria que pedem outra linha) e, na fonte grande, os nomes.
  static double heightOf(
    BuildContext context, {
    required double width,
    required List<FocusArenaLiveCard> cards,
  }) {
    final inner = width - AppSpacing.lg * 2;
    var tallest = 0.0;
    for (final card in cards) {
      final head = _Head.heightOf(context, inner, card);
      final body = !focusArenaStacksText(context)
          ? 96.0
          : card._match.isKingOfCourt
          ? _KocBody.heightOf(context, inner, card)
          : _Side.stackedHeightOf(context, inner, card._sideLines(top: true)) +
                _Side.stackedHeightOf(
                  context,
                  inner,
                  card._sideLines(top: false),
                );
      tallest = math.max(tallest, head + body);
    }
    // Margens, botões (48) e o respiro entre os blocos.
    return AppSpacing.lg * 2 + 48 + 8 + tallest.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final match = _match;
    final isMine = _isMine;
    final board = _board;
    final title = _title;
    final top = _sideLines(top: true);
    final bottom = _sideLines(top: false);
    String spoken(List<String>? lines) =>
        lines?.join(' ').replaceAll('\u00A0', ' ') ?? 'a definir';

    return FocusArenaSurface(
      semanticLabel: [
        '$title, ao vivo',
        if (position case (final n, final total)) 'Quadra $n de $total',
        if (isMine) match.isKingOfCourt ? 'Sua rodada' : 'Sua partida',
        if (_number.isNotEmpty) _number,
        if (_category.isNotEmpty) _category,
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
            ExcludeSemantics(child: _Head(card: this)),
            ExcludeSemantics(
              child: match.isKingOfCourt
                  ? _KocBody(phase: phase, isMine: isMine)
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

/// Altura de um texto quebrado em [width], como o [Text] de mesmo estilo.
double _textHeight(
  BuildContext context,
  String text,
  TextStyle style, {
  required double width,
  required int maxLines,
}) => _layout(
  context,
  text,
  style,
  width: width,
  maxLines: maxLines,
  read: (painter) => painter.height,
);

double _layout(
  BuildContext context,
  String text,
  TextStyle style, {
  required double width,
  required int maxLines,
  required double Function(TextPainter) read,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: maxLines,
  )..layout(maxWidth: width);
  final value = read(painter);
  painter.dispose();
  return value;
}

/// "Quadra Central" e o selo; embaixo, "Misto A · Grupo A · 2º set" e "Jogo 14".
class _Head extends StatelessWidget {
  const _Head({required this.card});

  final FocusArenaLiveCard card;

  static const int _titleLines = 2;
  static const int _metaLines = 3;

  static final TextStyle _titleStyle = AppTypography.soraRegular(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    height: 1.25,
    color: AppColors.onSurface,
  );
  static final TextStyle _metaStyle = AppTypography.soraRegular(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.3,
    color: FocusPalette.avatarMate,
  );
  static final TextStyle _numberStyle = AppTypography.mono(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    height: 1.4,
    color: FocusPalette.avatarMate,
  );

  static String _metaOf(FocusArenaLiveCard card) => [
    if (card._category.isNotEmpty) card._category,
    if (card._set.isNotEmpty) card._set,
  ].join(' · ');

  static double heightOf(
    BuildContext context,
    double width,
    FocusArenaLiveCard card,
  ) {
    final stacked = focusArenaStacksText(context);
    final title = _textHeight(
      context,
      card._title,
      _titleStyle,
      width: stacked ? width : width - AppSpacing.sm - _LivePill.width,
      maxLines: _titleLines,
    );
    final number = card._number.isEmpty || stacked
        ? 0.0
        : AppSpacing.sm +
              _layout(
                context,
                card._number,
                _numberStyle,
                width: double.infinity,
                maxLines: 1,
                read: (painter) => painter.width.ceilToDouble(),
              );
    final meta = _textHeight(
      context,
      _metaOf(card),
      _metaStyle,
      width: width - number,
      maxLines: _metaLines,
    );
    return (stacked
            ? _LivePill.height + AppSpacing.xs + title
            : math.max(title, _LivePill.height)) +
        2 +
        meta;
  }

  @override
  Widget build(BuildContext context) {
    final category = card._category;
    final set = card._set;
    final stage = card._match.isKingOfCourt
        ? null
        : tournamentMatchStageOf(card._match);
    final title = Text(
      card._title,
      maxLines: _titleLines,
      overflow: TextOverflow.ellipsis,
      style: _titleStyle,
    );
    final meta = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: category,
            style: switch (stage) {
              TournamentMatchRowStage.grandFinal => const TextStyle(
                color: kMatchCardGold,
              ),
              TournamentMatchRowStage.thirdPlace => const TextStyle(
                color: kMatchCardBronze,
              ),
              null => null,
            },
          ),
          TextSpan(text: category.isEmpty || set.isEmpty ? set : ' · $set'),
        ],
      ),
      maxLines: _metaLines,
      overflow: TextOverflow.ellipsis,
      style: _metaStyle,
    );
    final number = card._number.isEmpty
        ? null
        : Text(card._number, maxLines: 1, style: _numberStyle);

    if (focusArenaStacksText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: _LivePill.height,
            child: Row(
              children: [
                const _LivePill(),
                const SizedBox(width: AppSpacing.sm),
                if (number != null)
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: number,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          title,
          const SizedBox(height: 2),
          meta,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: title),
            const SizedBox(width: AppSpacing.sm),
            const _LivePill(),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: meta),
            if (number != null) ...[
              const SizedBox(width: AppSpacing.sm),
              number,
            ],
          ],
        ),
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

  static final TextStyle _style = AppTypography.soraRegular(
    fontSize: 16,
    height: 1.25,
    color: AppColors.onSurface,
  );
  static const int _stackedLines = 5;

  static String _joined(List<String>? lines) =>
      lines?.join(' ').replaceAll('\u00A0', ' ') ?? 'A definir';

  /// Na fonte grande: os nomes na largura toda e o placar embaixo.
  static double stackedHeightOf(
    BuildContext context,
    double width,
    List<String>? lines,
  ) =>
      48 +
      _textHeight(
        context,
        _joined(lines),
        _style,
        width: width,
        maxLines: _stackedLines,
      );

  @override
  Widget build(BuildContext context) {
    final style = _style.copyWith(
      color: isMine
          ? AppColors.brand
          : lines == null
          ? AppColors.onSurfaceMuted
          : AppColors.onSurface,
    );
    final score = [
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
    ];
    if (focusArenaStacksText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _joined(lines),
            maxLines: _stackedLines,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
          SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: score,
            ),
          ),
        ],
      );
    }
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
          ...score,
        ],
      ),
    );
  }
}

/// Rodada King of the Court: não tem dois lados nem sets, tem fase e elenco. O
/// placar dela está na tela da partida.
class _KocBody extends StatelessWidget {
  const _KocBody({required this.phase, required this.isMine});

  final String phase;

  /// Sem nomes no cartão, a cor sozinha não diria que a rodada é do atleta.
  final bool isMine;

  static const String _note = 'Rei da quadra. Toque para ver a rodada.';
  static const String _mine = 'Sua rodada';
  static const int _stackedLines = 3;

  static final TextStyle _phaseStyle = AppTypography.titleL.copyWith(
    color: AppColors.onSurface,
  );

  /// Já dobrada pelo sistema: maior que isto, "Classificatória" parte no meio.
  static final TextStyle _stackedPhaseStyle = _phaseStyle.copyWith(
    fontSize: 14,
  );
  static final TextStyle _noteStyle = AppTypography.bodyS.copyWith(
    color: FocusPalette.avatarMate,
  );
  static final TextStyle _mineStyle = AppTypography.soraRegular(
    fontSize: 14,
    fontWeight: FontWeight.w800,
    height: 1.3,
    color: AppColors.brand,
  );

  static double heightOf(
    BuildContext context,
    double width,
    FocusArenaLiveCard card,
  ) {
    double height(String text, TextStyle style) => _textHeight(
      context,
      text,
      style,
      width: width,
      maxLines: _stackedLines,
    );
    return (card._isMine ? height(_mine, _mineStyle) : 0) +
        height(card.phase, _stackedPhaseStyle) +
        AppSpacing.xs +
        height(_note, _noteStyle);
  }

  @override
  Widget build(BuildContext context) {
    final stacked = focusArenaStacksText(context);
    final note = Text(
      _note,
      maxLines: stacked ? _stackedLines : 2,
      overflow: TextOverflow.ellipsis,
      style: _noteStyle,
    );
    final body = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMine) Text(_mine, style: _mineStyle),
        if (stacked)
          Text(
            phase,
            maxLines: _stackedLines,
            overflow: TextOverflow.ellipsis,
            style: _stackedPhaseStyle,
          )
        else
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(phase, maxLines: 1, style: _phaseStyle),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        if (stacked) note else Flexible(child: note),
      ],
    );
    return stacked ? body : SizedBox(height: 96, child: body);
  }
}
