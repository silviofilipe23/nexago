import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../domain/pelada.dart';
import '../pelada_widgets.dart';
import 'sumula_look.dart';

/// O ano em peladas: o placar de vitórias e derrotas, em blocos da largura de
/// cada uma, e os números soltos embaixo.
class PeladasSummaryBoard extends StatelessWidget {
  const PeladasSummaryBoard({super.key, required this.summary});

  final PeladasSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final soft = SumulaLook.soft(colors);
    final top = summary.topArena;
    const loose = EdgeInsets.symmetric(
      horizontal: SumulaLook.textInset - SumulaLook.gutter,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: loose,
          child: Text(
            'PELADAS · ${summary.year}',
            style: SumulaType.mono(
              11,
              line: 14,
              spacing: 1.4,
              color: colors.brandText,
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (summary.games > 0) ...[
          _Scoreboard(summary: summary),
          const SizedBox(height: 10),
        ],
        Padding(padding: loose, child: _Facts(summary: summary)),
        if (top != null)
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 22,
                  child: Icon(
                    Icons.place_rounded,
                    size: 16,
                    color: colors.brandText,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: 'Mais jogada: ',
                      children: [
                        TextSpan(
                          text: top.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                        const TextSpan(text: ' · '),
                        TextSpan(
                          text: '${top.count}x',
                          style: SumulaType.mono(
                            13,
                            line: 22,
                            color: colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                    style: SumulaType.sora(13, line: 22, color: soft),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.summary});

  final PeladasSummary summary;

  static const double _height = 88;
  static const double _gap = 4;

  /// Os números já nascem grandes: acompanham a fonte do sistema até aqui.
  static const double _maxTextScale = 1.5;

  static const Radius _outer = Radius.circular(20);
  static const Radius _inner = Radius.circular(14);

  @override
  Widget build(BuildContext context) {
    final wins = summary.wins;
    final losses = summary.games - wins;
    final rate = (summary.winRate * 100).round();
    return Semantics(
      container: true,
      label: '$rate% Vitórias. $wins ${wins == 1 ? 'vitória' : 'vitórias'}, '
          '$losses ${losses == 1 ? 'derrota' : 'derrotas'}',
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: Builder(builder: (context) => _blocks(context, wins, losses)),
      ),
    );
  }

  Widget _blocks(BuildContext context, int wins, int losses) {
    final colors = context.themeColors;
    final ink = colors.onSurface;
    final count = SumulaType.mono(
      28,
      line: 32,
      weight: FontWeight.w800,
      spacing: -1.4,
      color: ink,
    );
    final word = SumulaType.sora(
      15,
      line: 20,
      weight: FontWeight.w700,
      spacing: -0.3,
      color: ink,
    );
    final won = Text(
      '${wins}V',
      style: count.copyWith(color: PeladaStyle.win(colors)),
    );

    double widthOf(String text, TextStyle style) =>
        sumulaTextWidth(context, TextSpan(text: text, style: style));
    // Cada bloco tem a largura do que representa, sem espremer o texto dele.
    final minWin =
        14 + widthOf('Vitórias', word) + 12 + widthOf('${wins}V', count) + 13;
    final minLoss = 13 + widthOf('${losses}D', count) + 13;
    final height = SumulaScale.of(context).grow(_height);

    final win = Container(
      height: height,
      decoration: BoxDecoration(
        color: SumulaLook.winFill(colors),
        borderRadius: const BorderRadius.horizontal(
          left: _outer,
          right: _inner,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 14,
            top: 8,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${(summary.winRate * 100).round()}',
                  style: SumulaType.sora(
                    48,
                    line: 48,
                    weight: FontWeight.w800,
                    spacing: -2.6,
                    color: ink,
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  '%',
                  style: SumulaType.sora(
                    31,
                    line: 31,
                    weight: FontWeight.w800,
                    spacing: -0.5,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
              left: 14, bottom: 10, child: Text('Vitórias', style: word)),
          Positioned(right: 13, bottom: 6, child: won),
        ],
      ),
    );
    final loss = Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(13, 0, 13, 6),
      alignment: Alignment.bottomLeft,
      decoration: BoxDecoration(
        color: SumulaLook.fill(colors, 0.075),
        borderRadius: const BorderRadius.horizontal(
          left: _inner,
          right: _outer,
        ),
      ),
      child: Text('${losses}D', style: count),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - _gap;
        if (minWin + minLoss > width) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [win, const SizedBox(height: _gap), loss],
          );
        }
        final share = width * wins / summary.games;
        return Row(
          children: [
            SizedBox(
              width: math.min(math.max(share, minWin), width - minLoss),
              child: win,
            ),
            const SizedBox(width: _gap),
            Expanded(child: loss),
          ],
        );
      },
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.summary});

  final PeladasSummary summary;

  static const double _firstColumn = 204;

  @override
  Widget build(BuildContext context) {
    final sessions = _Fact(
      value: '${summary.sessions}',
      label: summary.sessions == 1 ? 'horário jogado' : 'horários jogados',
      valueKey: const Key('peladas-summary-sessions'),
    );
    final games = _Fact(value: '${summary.games}', label: 'Jogos');
    final hours = _Fact(
      value: peladaHoursLabel(summary.minutes),
      label: 'em quadra',
    );
    final firsts = _Fact(value: '${summary.firstPlaces}', label: 'Vezes 1º');
    if (SumulaScale.of(context).stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [sessions, games, hours, firsts],
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final first = math.min(_firstColumn, box.maxWidth * 0.6);
        Widget line(Widget a, Widget b) => Row(
              children: [SizedBox(width: first, child: a), Expanded(child: b)],
            );
        return Column(children: [line(sessions, games), line(hours, firsts)]);
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label, this.valueKey});

  final String value;
  final String label;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              key: valueKey,
              // Mais baixa que a da legenda: alinhadas pela base, quem manda na
              // altura da linha é ela.
              style: SumulaType.mono(
                16,
                line: 20,
                weight: FontWeight.w800,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                style: SumulaType.sora(
                  13,
                  line: 23,
                  color: SumulaLook.soft(colors),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
