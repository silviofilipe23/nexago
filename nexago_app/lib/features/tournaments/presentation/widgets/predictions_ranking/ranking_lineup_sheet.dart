import 'package:flutter/material.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../../../domain/predictions/ranking/prediction_scoring.dart';
import '../tournament_enrolled/album_pressable.dart';
import 'ranking_avatar.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';
import 'ranking_row_parts.dart';

String _pointsWord(int points) => points == 1 ? 'ponto' : 'pontos';

/// Alto da folha antes do primeiro resultado: alça, "Palpite quem vence cada
/// jogo" e as duas regras. É uma caixa, rola com a folha.
class RankingLineupIntro extends StatelessWidget {
  const RankingLineupIntro({super.key});

  static const double _topGap = 24;
  static const double _titleGap = 4;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: RankingPalette.sheet,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        const RankingRowHandle(),
        RankingRowWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              RankingMetrics.gutter,
              _topGap,
              RankingMetrics.gutter,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetTitle('Palpite quem vence cada jogo'),
                const SizedBox(height: _titleGap),
                _Rule(
                  points: kPredictionMatchPickPoints,
                  title:
                      '${_pointsWord(kPredictionMatchPickPoints)} '
                      'por vencedor certo',
                  detail: 'O palpite trava quando a partida começa.',
                ),
                _Rule(
                  points: kPredictionChampionTotalPoints,
                  title:
                      '${_pointsWord(kPredictionChampionTotalPoints)} '
                      'no campeão',
                  detail:
                      'A grande final vale $kPredictionMatchPickPoints do '
                      'jogo mais $kPredictionChampionBonusPoints de bônus.',
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: rankingRowText(
        size: 20,
        line: 26,
        weight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
    ),
  );
}

/// Uma regra: o número em destaque e o que ele paga.
class _Rule extends StatelessWidget {
  const _Rule({
    required this.points,
    required this.title,
    required this.detail,
  });

  static const double _verticalPadding = 7;
  static const double _numberWidth = 32;
  static const double _gap = 16;
  static const double _detailGap = 2;

  final int points;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$points $title. $detail',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: _verticalPadding),
      child: Row(
        children: [
          SizedBox(
            width: _numberWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$points',
                style: rankingRowMono(size: 40, line: 44, letterSpacing: -2),
              ),
            ),
          ),
          const SizedBox(width: _gap),
          Expanded(child: _texts()),
        ],
      ),
    ),
  );

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: rankingRowText(
          size: 16,
          line: 22,
          weight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      const SizedBox(height: _detailGap),
      Text(
        detail,
        style: rankingRowText(
          size: 13,
          line: 20,
          weight: FontWeight.w500,
          color: RankingPalette.softInk,
        ),
      ),
    ],
  );
}

/// "Quem já está dentro": título, nota e as pessoas. É um sliver.
class RankingLineupListSliver extends StatelessWidget {
  const RankingLineupListSliver({
    super.key,
    required this.lineup,
    required this.onOpenPerson,
  });

  final PredictionLineup lineup;
  final ValueChanged<String> onOpenPerson;

  @override
  Widget build(BuildContext context) {
    final people = lineup.people;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: lineup.listTitle.isEmpty
              ? const SizedBox.shrink()
              : _ListHeading(title: lineup.listTitle, note: lineup.listNote),
        ),
        SliverFixedExtentList.builder(
          itemExtent: _LineupTile.height,
          itemCount: people.length,
          itemBuilder: (_, index) => _LineupTile(
            row: people[index],
            onTap: () => onOpenPerson(people[index].person.userId),
          ),
        ),
      ],
    );
  }
}

class _ListHeading extends StatelessWidget {
  const _ListHeading({required this.title, required this.note});

  /// Afasta a lista das regras: em repouso ela começa sob a doca.
  static const double _topGap = 62;
  static const double _bottomGap = 4;
  static const double _noteGap = 2;

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) => RankingRowWidth(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        RankingMetrics.gutter,
        _topGap,
        RankingMetrics.gutter,
        _bottomGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SheetTitle(title),
          if (note.isNotEmpty) ...[
            const SizedBox(height: _noteGap),
            Text(
              note,
              style: rankingRowText(
                size: 13,
                line: 19,
                weight: FontWeight.w500,
                color: RankingPalette.softInk,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _LineupTile extends StatelessWidget {
  const _LineupTile({required this.row, required this.onTap});

  static const double height = 60;
  static const double _gap = 12;
  static const double _avatarSize = 44;
  static const double _chevronSize = 22;

  final PredictionLineupRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RankingRowWidth(
    child: AlbumPressable(
      semanticLabel: row.semanticLabel,
      onTap: onTap,
      child: Container(
        height: _LineupTile.height,
        padding: const EdgeInsets.symmetric(horizontal: RankingMetrics.gutter),
        child: Row(
          children: [
            RankingAvatar(person: row.person, size: _avatarSize),
            const SizedBox(width: _gap),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RankingRowName(row.person.name),
                  RankingRowSupport(row.supportLine),
                ],
              ),
            ),
            const SizedBox(width: _gap),
            const Icon(
              Icons.chevron_right_rounded,
              size: _chevronSize,
              color: RankingPalette.mutedInk,
            ),
          ],
        ),
      ),
    ),
  );
}
