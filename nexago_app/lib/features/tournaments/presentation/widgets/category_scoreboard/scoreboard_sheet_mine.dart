import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_follow_button.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_pressable.dart';

const _cardRadius = BorderRadius.all(Radius.circular(16));
const _sideMargin = 12.0;
const _blockPadding = EdgeInsets.only(top: 6, bottom: 8);

/// O bloco laranja: o próximo jogo do atleta. Tocar põe no palco; o sino, por
/// cima, segue a partida.
///
/// Altura fixa (o encaixe de baixo conta com ela), então o texto não acompanha
/// a escala do sistema: numa tela estreita ele encolhe em vez de cortar.
class ScoreboardMyNextBlock extends StatelessWidget {
  const ScoreboardMyNextBlock({
    super.key,
    required this.next,
    required this.onTap,
    required this.onToggleFollow,
  });

  static const _height = 106.0;
  static const _mainHeight = 66.0;
  static const _followSize = 44.0;

  /// Bloco mais estreito que isto encolhe a hora, para o rival caber inteiro.
  static const _compactBelow = 330.0;
  static const _timeSize = 38.0;
  static const _compactTimeSize = 30.0;
  static const _timeTracking = -0.08;

  final ScoreboardMyNext next;
  final VoidCallback onTap;
  final VoidCallback onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final follow = next.follow;
    return Padding(
      padding: _blockPadding.copyWith(left: _sideMargin, right: _sideMargin),
      child: MediaQuery.withNoTextScaling(
        child: Stack(
          children: [
            AlbumPressable(
              semanticLabel: next.semanticsLabel,
              onTap: onTap,
              child: LayoutBuilder(
                builder: (_, constraints) => _card(
                  palette,
                  hasFollow: follow != null,
                  timeSize: constraints.maxWidth < _compactBelow
                      ? _compactTimeSize
                      : _timeSize,
                ),
              ),
            ),
            if (follow != null)
              Positioned(
                top: 14,
                right: 10,
                child: ScoreboardSheetFollowButton(
                  follow: follow,
                  onTap: onToggleFollow,
                  tapSize: _followSize,
                  diskSize: _followSize,
                  iconSize: 20,
                  offColors: (disk: palette.onBrandChip, icon: palette.onBrand),
                  onColors: (
                    disk: palette.onBrandSolid,
                    icon: palette.onBrandSolidInk,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(
    ScoreboardPalette palette, {
    required bool hasFollow,
    required double timeSize,
  }) {
    final small = ScoreboardPalette.text(
      13,
      FontWeight.w600,
      height: 18,
      color: palette.onBrand,
    );
    return Container(
      height: _height,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      decoration: BoxDecoration(
        color: palette.brand,
        borderRadius: _cardRadius,
      ),
      child: Column(
        children: [
          SizedBox(
            height: _mainHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _time(palette, small, timeSize),
                const SizedBox(width: 14),
                Expanded(child: _match(palette, small)),
                if (hasFollow) const SizedBox(width: _followSize),
              ],
            ),
          ),
          Expanded(child: _foot(palette, small)),
        ],
      ),
    );
  }

  Widget _time(ScoreboardPalette palette, TextStyle small, double size) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            next.timeLabel,
            style: ScoreboardPalette.mono(
              size,
              FontWeight.w700,
              height: 44,
              letterSpacing: size * _timeTracking,
              color: palette.onBrand,
            ),
          ),
          Text(next.timeCaption, style: small),
        ],
      );

  Widget _match(ScoreboardPalette palette, TextStyle small) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Seu próximo jogo',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: small,
      ),
      _ShrinkToFit(
        height: 25,
        child: Text(
          next.placeLabel,
          style: ScoreboardPalette.text(
            19,
            FontWeight.w800,
            height: 25,
            letterSpacing: -0.7,
            color: palette.onBrand,
          ),
        ),
      ),
      Text(
        next.rivalLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ScoreboardPalette.text(
          14,
          FontWeight.w700,
          height: 20,
          letterSpacing: -0.3,
          color: palette.onBrand,
        ),
      ),
    ],
  );

  Widget _foot(ScoreboardPalette palette, TextStyle small) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: palette.onBrandHairline)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Largura na proporção do texto: os dois encolhem juntos.
        Flexible(
          flex: math.max(1, next.footLeading.length),
          child: _ShrinkToFit(
            height: 18,
            child: Text(next.footLeading, style: small),
          ),
        ),
        if (next.footTrailing.isNotEmpty) ...[
          const SizedBox(width: 8),
          Flexible(
            flex: next.footTrailing.length,
            child: _ShrinkToFit(
              height: 18,
              child: Text(next.footTrailing, style: small),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Uma linha que encolhe para caber na largura, sem nunca crescer.
class _ShrinkToFit extends StatelessWidget {
  const _ShrinkToFit({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: child,
    ),
  );
}

/// Os outros jogos do atleta hoje: enchem a largura quando cabem, senão rolam
/// para o lado.
class ScoreboardMyDayCards extends StatelessWidget {
  const ScoreboardMyDayCards({
    super.key,
    required this.cards,
    required this.onTap,
  });

  static const _minCardWidth = 172.0;
  static const _gap = 8.0;

  final List<ScoreboardMyDayCard> cards;

  /// Id da partida.
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Seus outros jogos de hoje',
    child: Padding(
      padding: _blockPadding,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: _sideMargin),
          child: Row(
            spacing: _gap,
            children: [
              for (final card in cards)
                _MyDayCard(
                  key: ValueKey(card.matchId),
                  card: card,
                  width: _widthIn(constraints.maxWidth),
                  onTap: () => onTap(card.matchId),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  double _widthIn(double available) {
    final room = available - _sideMargin * 2 - _gap * (cards.length - 1);
    return math.max(_minCardWidth, room / cards.length);
  }
}

class _MyDayCard extends StatelessWidget {
  const _MyDayCard({
    super.key,
    required this.card,
    required this.width,
    required this.onTap,
  });

  static const _height = 98.0;

  final ScoreboardMyDayCard card;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    return AlbumPressable(
      semanticLabel: card.semanticsLabel,
      onTap: onTap,
      child: MediaQuery.withNoTextScaling(
        child: Container(
          width: width,
          height: _height,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: palette.raised,
            borderRadius: _cardRadius,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _timeLine(palette),
              Text(
                card.placeLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ScoreboardPalette.text(
                  14,
                  FontWeight.w700,
                  height: 20,
                  letterSpacing: -0.3,
                  color: palette.ink,
                ),
              ),
              Text(
                card.rivalLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ScoreboardPalette.text(
                  13,
                  FontWeight.w600,
                  height: 18,
                  letterSpacing: -0.3,
                  color: palette.softInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeLine(ScoreboardPalette palette) => Row(
    children: [
      Text(
        card.timeLabel,
        style: ScoreboardPalette.mono(
          26,
          FontWeight.w700,
          height: 38,
          letterSpacing: -1.82,
          color: palette.ink,
        ),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          card.ordinalLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: ScoreboardPalette.text(
            13,
            FontWeight.w600,
            height: 18,
            letterSpacing: -0.3,
            color: palette.mineInk,
          ),
        ),
      ),
    ],
  );
}
