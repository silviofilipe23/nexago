import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_motion.dart';

/// A faixa: o palco recolhido, um cartão por jogo ao vivo. Até dois dividem
/// a largura; a partir de três, rola para o lado.
class ScoreboardStageStrip extends StatelessWidget {
  const ScoreboardStageStrip({
    super.key,
    required this.cards,
    required this.palette,
    required this.onTap,
  });

  static const height = 66.0;

  static const _gap = 8.0;
  static const _maxShared = 2;
  static const _cardWidth = 168.0;
  static const _wideCardWidth = 212.0;

  final List<ScoreboardStripCard> cards;
  final ScoreboardPalette palette;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    const margin = EdgeInsets.symmetric(
      horizontal: ScoreboardStageGeometry.sideMargin,
    );
    final isScrollable = cards.length > _maxShared;
    final row = Row(
      children: [
        for (final (index, card) in cards.indexed) ...[
          if (index > 0) const SizedBox(width: _gap),
          if (isScrollable)
            SizedBox(
              width: card.isWide ? _wideCardWidth : _cardWidth,
              child: _card(card),
            )
          else
            Expanded(child: _card(card)),
        ],
      ],
    );
    return SizedBox(
      height: height,
      child: isScrollable
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: margin,
              child: row,
            )
          : Padding(padding: margin, child: row),
    );
  }

  Widget _card(ScoreboardStripCard card) => ScoreboardStagePressable(
    key: ValueKey('scoreboard-strip-${card.matchId}'),
    semanticsLabel: card.semanticsLabel,
    onTap: () => onTap(card.matchId),
    child: _StripCard(card: card, palette: palette),
  );
}

class _StripCard extends StatelessWidget {
  const _StripCard({required this.card, required this.palette});

  static const _radius = 16.0;
  static const _dotSize = 7.0;

  final ScoreboardStripCard card;
  final ScoreboardPalette palette;

  @override
  Widget build(BuildContext context) {
    final (background, ink, captionInk, dot) = switch (card.tone) {
      ScoreboardStripTone.neutral => (
        palette.raised,
        palette.ink,
        palette.softInk,
        palette.liveDot,
      ),
      ScoreboardStripTone.gold => (
        palette.gold,
        palette.onGold,
        palette.onGold,
        palette.liveDotOnGold,
      ),
      ScoreboardStripTone.mine => (
        palette.brand,
        palette.onBrand,
        palette.onBrand,
        palette.onBrand,
      ),
    };
    return Container(
      height: ScoreboardStageStrip.height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              if (card.isLive) ...[
                ScoreboardStagePulse(color: dot, size: _dotSize),
                const SizedBox(width: 6),
              ],
              Expanded(child: _label(card.caption, captionInk)),
            ],
          ),
          for (final line in card.lines) _line(line, ink),
        ],
      ),
    );
  }

  Widget _label(String text, Color color) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textScaler: TextScaler.noScaling,
    style: ScoreboardPalette.text(
      13,
      FontWeight.w700,
      height: 18,
      letterSpacing: -0.3,
      color: color,
    ),
  );

  Widget _line(ScoreboardStripLine line, Color ink) => Row(
    children: [
      Expanded(child: _label(line.label, ink)),
      if (line.sets.isNotEmpty) ...[
        const SizedBox(width: 6),
        _number(line.sets, 13, FontWeight.w600, ink),
      ],
      if (line.score.isNotEmpty) ...[
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 18),
          child: _number(line.score, 15, FontWeight.w700, ink),
        ),
      ],
    ],
  );

  Widget _number(String text, double size, FontWeight weight, Color ink) =>
      Text(
        text,
        maxLines: 1,
        textAlign: TextAlign.right,
        textScaler: TextScaler.noScaling,
        style: ScoreboardPalette.mono(
          size,
          weight,
          height: 18,
          letterSpacing: -0.3,
          color: ink,
        ),
      );
}
