import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rank_dashes.dart';
import 'season_rank_pinned_sliver.dart';
import 'season_rank_row.dart';
import 'season_rank_text.dart';

/// A lista do ranking, com a marca de corte e a linha de quem olha sempre à
/// vista. Monta só as linhas perto da tela.
class SeasonRankList extends StatefulWidget {
  const SeasonRankList({
    super.key,
    required this.board,
    required this.controller,
    required this.openRowId,
    required this.onToggleRow,
    required this.onOpenProfile,
    required this.onOpenStage,
  });

  final LeagueSeasonBoard board;
  final ScrollController controller;

  /// [LeagueSeasonRow.id] da linha aberta; nulo com todas fechadas.
  final String? openRowId;
  final ValueChanged<LeagueSeasonRow> onToggleRow;
  final ValueChanged<LeagueSeasonRow> onOpenProfile;
  final ValueChanged<int> onOpenStage;

  @override
  State<SeasonRankList> createState() => _SeasonRankListState();
}

class _SeasonRankListState extends State<SeasonRankList> {
  static const _revealDuration = Duration(milliseconds: 200);
  static const double _revealGap = 8;

  /// A linha pode estar longe do que já foi montado, e aí a primeira conta usa
  /// alturas estimadas: confere de novo ao chegar.
  static const int _maxRevealPasses = 3;

  /// Entrada da marca de corte entre os índices das linhas.
  static const int _cutEntry = -1;

  final _pinnedKey = GlobalKey();

  /// Linha aberta alta demais para dividir a tela com a de quem olha: enquanto
  /// ela está aberta, a de quem olha rola como as outras.
  String? _tallRowId;

  Future<void> _reveal(BuildContext rowContext, [int pass = 0]) async {
    if (!mounted || !rowContext.mounted) return;
    final box = rowContext.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (box == null || viewport == null || !widget.controller.hasClients) {
      return;
    }
    if (_unpinsFor(rowContext)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (rowContext.mounted) unawaited(_reveal(rowContext, pass));
      });
      return;
    }
    final position = widget.controller.position;
    final target = _revealTarget(box, viewport, position);
    if ((target - position.pixels).abs() < 1) return;

    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      await position.animateTo(
        target,
        duration: _revealDuration,
        curve: Curves.easeOutCubic,
      );
    }
    // Quem pegou a lista no meio do caminho manda nela.
    if (!mounted || (position.pixels - target).abs() >= 1) return;
    if (pass + 1 >= _maxRevealPasses) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (rowContext.mounted) unawaited(_reveal(rowContext, pass + 1));
    });
  }

  /// Solta a linha de quem olha quando a aberta não cabe ao lado dela.
  bool _unpinsFor(BuildContext rowContext) {
    final openId = widget.openRowId;
    final pinned = _pinnedKey.currentContext?.findRenderObject();
    if (_tallRowId == openId || pinned is! RenderSeasonRankPinnedSliver) {
      return false;
    }
    final covered = pinned.pinnedTopExtent + pinned.pinnedBottomExtent;
    final room = widget.controller.position.viewportDimension - covered;
    final needed = (rowContext.size?.height ?? 0) + _revealGap;
    if (covered == 0 || needed <= room) return false;
    setState(() => _tallRowId = openId);
    return true;
  }

  double _revealTarget(
    RenderObject box,
    RenderAbstractViewport viewport,
    ScrollPosition position,
  ) {
    final pinned = _pinnedKey.currentContext?.findRenderObject();
    final (coveredTop, coveredBottom) = pinned is RenderSeasonRankPinnedSliver
        ? (pinned.pinnedTopExtent, pinned.pinnedBottomExtent)
        : (0.0, 0.0);
    final showsBottom =
        viewport.getOffsetToReveal(box, 1).offset + _revealGap + coveredBottom;
    final showsTop = viewport.getOffsetToReveal(box, 0).offset - coveredTop;
    return math
        .min(math.max(position.pixels, showsBottom), showsTop)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.board.rows;
    if (rows.isEmpty) {
      return SeasonRankEmpty(
        message: widget.board.emptyMessage,
        controller: widget.controller,
      );
    }
    final cutAfter = widget.board.cutAfterIndex;
    final entries = [
      for (var i = 0; i < rows.length; i++) ...[
        i,
        if (i == cutAfter) _cutEntry,
      ],
    ];
    final viewerRow = rows.indexWhere((row) => row.isViewer);
    final viewerAt = viewerRow < 0
        ? entries.length
        : entries.indexOf(viewerRow);

    return SeasonRankScrollView(
      controller: widget.controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        _entriesSliver(entries.sublist(0, viewerAt)),
        if (viewerRow >= 0) ...[
          SeasonRankPinnedSliver(
            key: _pinnedKey,
            isSticky:
                widget.openRowId == null ||
                (widget.openRowId != rows[viewerRow].id &&
                    widget.openRowId != _tallRowId),
            child: _row(rows[viewerRow]),
          ),
          _entriesSliver(entries.sublist(viewerAt + 1)),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 4)),
      ],
    );
  }

  Widget _entriesSliver(List<int> entries) => SliverList.builder(
    itemCount: entries.length,
    itemBuilder: (_, index) {
      final entry = entries[index];
      return entry == _cutEntry
          ? _CutMark(label: widget.board.cutLabel)
          : _row(widget.board.rows[entry]);
    },
  );

  Widget _row(LeagueSeasonRow row) => Padding(
    key: ValueKey(row.id),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: SeasonRankRow(
      row: row,
      isOpen: row.id == widget.openRowId,
      onToggle: () => widget.onToggleRow(row),
      onOpenProfile: () => widget.onOpenProfile(row),
      onOpenStage: widget.onOpenStage,
      onOpened: _reveal,
    ),
  );
}

/// "Até aqui, Grande Final" entre a última vaga e a primeira de fora.
class _CutMark extends StatelessWidget {
  const _CutMark({required this.label});

  static const double _maxLabelWidth = 240;

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = context.themeColors.pending;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Row(
          children: [
            Icon(Icons.emoji_events_outlined, size: 16, color: color),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxLabelWidth),
              child: Text(
                label,
                style: seasonRankText(12, 16, FontWeight.w600, color),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SeasonDashedLine(color: color.withValues(alpha: 0.56)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ranking sem ninguém. Rola mesmo assim: puxar para baixo baixa a folha.
class SeasonRankEmpty extends StatelessWidget {
  const SeasonRankEmpty({super.key, required this.message, this.controller});

  final String message;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: controller,
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
    child: SizedBox(
      width: double.infinity,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: seasonRankText(
          14,
          22,
          FontWeight.w400,
          posterSecondary(context),
        ),
      ),
    ),
  );
}
