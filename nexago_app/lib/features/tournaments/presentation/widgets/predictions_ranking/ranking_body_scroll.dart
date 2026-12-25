import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_body_geometry.dart';
import 'ranking_body_parts.dart';
import 'ranking_dock.dart';
import 'ranking_lineup_sheet.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';
import 'ranking_rows.dart';
import 'ranking_sheet_header.dart';

/// A folha que rola sob o palco. Um cabeçalho preso VAZIO guarda o lugar dele
/// (o palco é desenhado por cima, ver `RankingBody`).
class RankingBodyScroll extends StatelessWidget {
  const RankingBodyScroll({
    super.key,
    required this.view,
    required this.geometry,
    required this.controller,
    required this.physics,
    required this.isRaised,
    required this.lineupListKey,
    required this.flashUserId,
    required this.onToggle,
    required this.onOpenRules,
    required this.onOpenPerson,
  });

  final PredictionRankingView view;
  final RankingBodyGeometry geometry;
  final ScrollController controller;
  final ScrollPhysics physics;
  final ValueGetter<bool> isRaised;

  /// Marca o começo de "Quem já está dentro", para rolar até lá.
  final Key lineupListKey;
  final String? flashUserId;
  final VoidCallback onToggle;
  final VoidCallback onOpenRules;
  final ValueChanged<String> onOpenPerson;

  @override
  Widget build(BuildContext context) {
    final lineup = view.lineup;
    return CustomScrollView(
      controller: controller,
      physics: physics,
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _PinnedBox(
            maxExtent: geometry.restTop,
            minExtent: geometry.pinnedTop,
            child: const SizedBox.expand(),
          ),
        ),
        if (geometry.lineup && lineup != null)
          ..._lineupSlivers(lineup)
        else
          ..._standingsSlivers(),
        _tail(),
      ],
    );
  }

  List<Widget> _standingsSlivers() => [
    SliverPersistentHeader(
      pinned: true,
      delegate: _PinnedBox(
        maxExtent: RankingMetrics.sheetHeader,
        minExtent: RankingMetrics.sheetHeader,
        child: ColoredBox(
          color: RankingPalette.sheet,
          child: _column(
            RankingScrollSelector<bool>(
              listenable: controller,
              selector: isRaised,
              builder: (_, raised) => RankingSheetHeader(
                raised: raised,
                onToggle: onToggle,
                onOpenRules: onOpenRules,
              ),
            ),
          ),
        ),
      ),
    ),
    _sliverColumn(
      RankingRowsSliver(
        rows: view.rows,
        onOpenPerson: onOpenPerson,
        flashUserId: flashUserId,
      ),
    ),
  ];

  List<Widget> _lineupSlivers(PredictionLineup lineup) => [
    _sliverColumn(const SliverToBoxAdapter(child: RankingLineupIntro())),
    _sliverColumn(
      key: lineupListKey,
      RankingLineupListSliver(lineup: lineup, onOpenPerson: onOpenPerson),
    ),
  ];

  /// Respiro da doca. Com lista curta cresce: a folha precisa ter rolagem
  /// bastante para chegar à faixa.
  Widget _tail() => SliverLayoutBuilder(
    builder: (_, constraints) => SliverToBoxAdapter(
      child: SizedBox(
        height: math.max(
          RankingDock.clearance(geometry.bottomInset),
          constraints.viewportMainAxisExtent +
              geometry.range -
              constraints.precedingScrollExtent,
        ),
      ),
    ),
  );

  Widget _column(Widget child) =>
      NexaContentWidth(maxWidth: RankingMetrics.maxContentWidth, child: child);

  Widget _sliverColumn(Widget sliver, {Key? key}) => SliverNexaContentWidth(
    key: key,
    maxWidth: RankingMetrics.maxContentWidth,
    sliver: sliver,
  );
}

class _PinnedBox extends SliverPersistentHeaderDelegate {
  const _PinnedBox({
    required this.maxExtent,
    required this.minExtent,
    required this.child,
  });

  @override
  final double maxExtent;

  @override
  final double minExtent;
  final Widget child;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      SizedBox.expand(child: child);

  @override
  bool shouldRebuild(_PinnedBox old) =>
      old.maxExtent != maxExtent ||
      old.minExtent != minExtent ||
      old.child != child;
}
