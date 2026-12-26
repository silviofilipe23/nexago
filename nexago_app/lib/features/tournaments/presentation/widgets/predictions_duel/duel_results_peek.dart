import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import 'duel_palette.dart';
import 'duel_results_geometry.dart';
import 'duel_results_trail.dart';

/// O que a folha fechada mostra sob o cabeçalho: o recado, os jogos ao vivo ou,
/// sem nenhum dos dois, os acertos até aqui.
///
/// Só desenha: o toque é da folha, que assim também pode ser arrastada por
/// aqui.
class DuelResultsPeek extends StatelessWidget {
  const DuelResultsPeek({
    super.key,
    required this.results,
    required this.onOpen,
  });

  final PredictionDuelResults results;

  /// Para o leitor de tela.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final content = _content();
    return Semantics(
      container: true,
      button: true,
      label: content.label,
      onTap: onOpen,
      excludeSemantics: true,
      child: IgnorePointer(
        child: RankingRowWidth(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: RankingMetrics.gutter,
            ),
            child: content.child,
          ),
        ),
      ),
    );
  }

  ({String label, Widget child}) _content() {
    final note = _note();
    if (note != null) {
      final (title, body) = note;
      return (
        label: body.isEmpty ? title : '$title. $body',
        child: _Note(title: title, body: body),
      );
    }
    if (results.live.isNotEmpty) {
      final games = results.live
          .map((game) => '${game.pickedName}, ${game.shortStanding}')
          .join('. ');
      return (label: 'Ao vivo. $games', child: _LiveGames(results.live));
    }
    return (
      label: results.checkedSummary,
      child: Align(
        alignment: Alignment.centerLeft,
        child: DuelResultsTrail(trail: results.trail),
      ),
    );
  }

  /// O recado do contrato ou, sem ele e sem outro conteúdo, o que há a dizer.
  (String, String)? _note() {
    final title = results.noteTitle;
    if (title != null) return (title, results.noteBody ?? '');
    if (results.live.isNotEmpty || results.trail.isNotEmpty) return null;
    final given = results.waiting.length;
    if (given == 0) return ('Nenhum palpite por aqui ainda', '');
    return (
      given == 1 ? '1 palpite dado' : '$given palpites dados',
      'Dá para trocar até cada jogo começar',
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.title, required this.body});

  static const double _topGap = 6;

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: _topGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _line(title, FontWeight.w700, RankingPalette.ink),
        if (body.isNotEmpty)
          _line(body, FontWeight.w500, RankingPalette.softInk),
      ],
    ),
  );

  Widget _line(String text, FontWeight weight, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      text,
      maxLines: 1,
      style: rankingRowText(size: 14, line: 20, weight: weight, color: color),
    ),
  );
}

/// Até dois jogos lado a lado; o que não couber vira "mais 1 ao vivo".
class _LiveGames extends StatelessWidget {
  const _LiveGames(this.games);

  static const int _maxColumns = 2;
  static const double _gap = 20;

  /// Placar, bolinha e "na frente", na fonte comum.
  static const double _scoreWidth = 134;

  /// Quanto o placar pode encolher antes de o jogo sair da linha.
  static const double _minShrink = 0.8;
  static const double _moreWidth = 44;

  final List<PredictionDuelLiveResult> games;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final needed = scaler.scale(_scoreWidth) * _minShrink;
      final more = scaler.scale(_moreWidth);

      var shown = games.length.clamp(1, _maxColumns);
      while (shown > 1) {
        final tail = games.length > shown ? more + _gap : 0;
        final room = constraints.maxWidth - tail - _gap * (shown - 1);
        if (room / shown >= needed) break;
        shown--;
      }
      final hidden = games.length - shown;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _gap,
        children: [
          for (final game in games.take(shown))
            Expanded(child: _LiveGame(game)),
          if (hidden > 0) SizedBox(width: more, child: _More(hidden)),
        ],
      );
    },
  );
}

class _LiveGame extends StatelessWidget {
  const _LiveGame(this.game);

  static const double _dot = 8;
  static const double _gap = 7;

  final PredictionDuelLiveResult game;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        game.pickedName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: rankingRowText(
          size: 14,
          line: DuelResultsMetrics.peekNameLine,
          weight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          spacing: _gap,
          children: [
            const SizedBox.square(
              dimension: _dot,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: DuelPalette.live,
                  shape: CircleBorder(),
                ),
              ),
            ),
            Text(
              game.myScore,
              style: rankingRowMono(
                size: 20,
                line: DuelResultsMetrics.peekScoreLine,
                letterSpacing: -1.4,
                color: game.lead == PredictionDuelLead.ahead
                    ? RankingPalette.up
                    : RankingPalette.ink,
              ),
            ),
            RankingRowSupport(game.shortStanding),
          ],
        ),
      ),
    ],
  );
}

/// "mais 1" sobre "ao vivo". Sem sinal: "+1" nesta folha é ponto ganho.
class _More extends StatelessWidget {
  const _More(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      _line('mais $count', DuelResultsMetrics.peekNameLine),
      _line('ao vivo', DuelResultsMetrics.peekScoreLine),
    ],
  );

  Widget _line(String text, double height) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style: rankingRowText(
        size: 13,
        line: height,
        weight: FontWeight.w500,
        color: RankingPalette.softInk,
      ),
    ),
  );
}
