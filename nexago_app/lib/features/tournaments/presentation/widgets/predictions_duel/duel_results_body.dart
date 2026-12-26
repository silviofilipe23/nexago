import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import '../predictions_ranking/ranking_rules_sheet.dart';
import '../predictions_ranking/ranking_sheet_frame.dart';
import '../tournament_poster/poster_atoms.dart';
import 'duel_results_filters.dart';
import 'duel_results_live.dart';
import 'duel_results_rows.dart';
import 'duel_results_trail.dart';

/// O conteúdo da folha aberta, em slivers: "Ao vivo", "Vão começar" e
/// "Conferidos". Seção sem jogo não aparece.
class DuelResultsBody extends StatefulWidget {
  const DuelResultsBody({
    super.key,
    required this.results,
    required this.onChangePick,
  });

  final PredictionDuelResults results;
  final ValueChanged<String> onChangePick;

  @override
  State<DuelResultsBody> createState() => _DuelResultsBodyState();
}

class _DuelResultsBodyState extends State<DuelResultsBody> {
  static const String _all = '';
  static const double _firstGap = 12;

  String _categoryId = _all;

  PredictionDuelResults get _results => widget.results;

  /// A categoria escolhida pode sumir com dados novos: volta a valer "Todas".
  String get _selected =>
      _results.categories.any((category) => category.id == _categoryId)
      ? _categoryId
      : _all;

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      if (_results.isEmpty) _box(const _Empty()),
      if (_results.live.isNotEmpty) ..._live(),
      if (_results.waiting.isNotEmpty) ..._waiting(),
      if (_results.checked.isNotEmpty) ..._checked(),
      _box(const _RulesButton()),
    ],
  );

  List<Widget> _live() => [
    _box(const _SectionTitle('Ao vivo', topGap: _firstGap)),
    _list(
      count: _results.live.length,
      builder: (index) => DuelResultsLiveGame(
        key: ValueKey(_results.live[index].matchId),
        game: _results.live[index],
      ),
    ),
  ];

  List<Widget> _waiting() => [
    _box(
      _SectionTitle(
        'Vão começar',
        topGap: _results.live.isEmpty ? _firstGap : 20,
        bottomGap: 2,
      ),
    ),
    _list(
      gutter: RankingMetrics.gutter - DuelPressableRow.bleed,
      count: _results.waiting.length,
      builder: (index) {
        final game = _results.waiting[index];
        return DuelResultsWaitingRow(
          key: ValueKey(game.matchId),
          game: game,
          onTap: () => widget.onChangePick(game.matchId),
        );
      },
    ),
  ];

  List<Widget> _checked() {
    final selected = _selected;
    final games = [
      for (final game in _results.checked)
        if (selected == _all || game.categoryId == selected) game,
    ];
    final isFirst = _results.live.isEmpty && _results.waiting.isEmpty;
    return [
      _box(
        _SectionTitle(
          'Conferidos',
          topGap: isFirst ? _firstGap : 22,
          bottomGap: 10,
          trailing: _results.checkedSummary,
        ),
      ),
      if (_results.trail.isNotEmpty)
        _box(DuelResultsTrail(trail: _results.trail)),
      // Com uma categoria só não há o que filtrar.
      if (_results.categories.length > 1) _filters(selected),
      _list(
        count: games.length,
        builder: (index) => DuelResultsCheckedRow(
          key: ValueKey(games[index].matchId),
          game: games[index],
        ),
      ),
    ];
  }

  Widget _filters(String selected) => _column(
    gutter: 0,
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: DuelFilterBar(
          selectedId: selected,
          onSelect: (id) => setState(() => _categoryId = id),
          options: [
            const DuelFilterOption(
              id: _all,
              label: 'Todas',
              semanticLabel: 'Todas as categorias',
            ),
            for (final category in _results.categories)
              DuelFilterOption(
                id: category.id,
                label: category.name,
                semanticLabel: category.name,
              ),
          ],
        ),
      ),
    ),
  );

  Widget _box(Widget child) => _column(SliverToBoxAdapter(child: child));

  Widget _list({
    required int count,
    required Widget Function(int index) builder,
    double gutter = RankingMetrics.gutter,
  }) => _column(
    gutter: gutter,
    SliverList.builder(
      itemCount: count,
      itemBuilder: (_, index) => builder(index),
    ),
  );

  Widget _column(Widget sliver, {double gutter = RankingMetrics.gutter}) =>
      SliverNexaContentWidth(
        maxWidth: RankingMetrics.maxContentWidth,
        sliver: SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          sliver: sliver,
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(
    this.text, {
    required this.topGap,
    this.bottomGap = 0,
    this.trailing,
  });

  final String text;
  final double topGap;
  final double bottomGap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return Padding(
      padding: EdgeInsets.only(top: topGap, bottom: bottomGap),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: AppSpacing.sm,
        children: [
          RankingSheetTitle.section(text),
          if (trailing != null)
            RankingRowSupport(trailing, weight: FontWeight.w600),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        const RankingSheetTitle.section(
          'Aqui você vai acompanhar seus palpites',
        ),
        Text(
          'Quando o jogo começa, o palpite trava e o placar aparece aqui. '
          'Quando acaba, você vê se acertou e quantos foram com você.',
          style: rankingRowText(
            size: 14,
            line: 21,
            weight: FontWeight.w500,
            color: RankingPalette.softInk,
            letterSpacing: 0,
          ),
        ),
      ],
    ),
  );
}

class _RulesButton extends StatelessWidget {
  const _RulesButton();

  static const String _label = 'Como pontuar';
  static const double _height = 48;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg),
    child: Semantics(
      container: true,
      child: PosterPressable(
        semanticLabel: _label,
        onTap: () => unawaited(showPredictionRulesSheet(context)),
        child: Container(
          height: _height,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: RankingPalette.pill,
            borderRadius: AppRadii.pillAll,
          ),
          child: Text(
            _label,
            style: rankingRowText(
              size: 14,
              line: 20,
              weight: FontWeight.w600,
              letterSpacing: 0,
            ),
          ),
        ),
      ),
    ),
  );
}
