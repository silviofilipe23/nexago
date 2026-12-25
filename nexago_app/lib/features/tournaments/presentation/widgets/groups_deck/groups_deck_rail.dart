import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/tournament_groups_deck_logic.dart';
import 'groups_deck_atoms.dart';

/// O trilho dos grupos, no alcance do polegar: uma letra por grupo, com o
/// estado de cada um (um traço por jogo, o ponto de "ao vivo", o visto de
/// encerrado). O marcador acompanha o dedo enquanto a página desliza.
class GroupsDeckRail extends StatefulWidget {
  const GroupsDeckRail({
    super.key,
    required this.pages,
    required this.pager,
    required this.initialPage,
    required this.myPage,
    required this.onSelect,
    required this.pulse,
  });

  static const double height = 64;

  final List<GroupsDeckPage> pages;
  final PageController pager;
  final int initialPage;

  /// Página do grupo do atleta, ou -1.
  final int myPage;
  final ValueChanged<int> onSelect;
  final Animation<double> pulse;

  @override
  State<GroupsDeckRail> createState() => _GroupsDeckRailState();
}

class _GroupsDeckRailState extends State<GroupsDeckRail> {
  final _scroll = ScrollController();
  double _cell = 64;
  double _track = 0;

  @override
  void initState() {
    super.initState();
    widget.pager.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  @override
  void didUpdateWidget(GroupsDeckRail old) {
    super.didUpdateWidget(old);
    if (old.pager != widget.pager) {
      old.pager.removeListener(_follow);
      widget.pager.addListener(_follow);
    }
  }

  @override
  void dispose() {
    widget.pager.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  double get _page {
    final pager = widget.pager;
    if (pager.hasClients && pager.position.haveDimensions) {
      return pager.page ?? widget.initialPage.toDouble();
    }
    return widget.initialPage.toDouble();
  }

  /// Com muitos grupos o trilho rola: mantém a letra atual no meio.
  void _follow() {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) return;
    final target = _page * _cell - (_track - _cell) / 2;
    _scroll.jumpTo(target.clamp(0.0, position.maxScrollExtent));
  }

  String _spoken(GroupsDeckPage page) {
    final state = switch (page.state) {
      GroupsDeckGroupState.complete => ', encerrado',
      GroupsDeckGroupState.waiting => ', não começou',
      GroupsDeckGroupState.running => page.isLive ? ', ao vivo' : '',
    };
    return '${page.label}${page.isMine ? ', o seu' : ''}$state, '
        '${page.doneMatches} de '
        '${groupsDeckPlural(page.totalMatches, 'jogo', 'jogos')}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = GroupsDeckPalette.of(context);
    final pages = widget.pages;
    return Semantics(
      container: true,
      label: 'Grupos',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: GroupsDeckRail.height,
            decoration: BoxDecoration(
              color: palette.thumb.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: palette.ink.withValues(alpha: 0.12)),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                _track = box.maxWidth - 10;
                _cell = math.max(64, _track / math.max(pages.length, 1));
                final tick = math.min(40.0, _cell - 26);
                return SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: SizedBox(
                    width: _cell * pages.length,
                    height: GroupsDeckRail.height,
                    child: AnimatedBuilder(
                      animation: widget.pager,
                      builder: (context, _) {
                        final current = _page;
                        final onMine = widget.myPage >= 0 &&
                            (current - widget.myPage).abs() < 0.5;
                        return Stack(
                          children: [
                            Positioned(
                              left: current * _cell,
                              top: 5,
                              width: _cell,
                              height: 54,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: onMine ? palette.brand : palette.ink,
                                  borderRadius: BorderRadius.circular(17),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                for (final (index, page) in pages.indexed)
                                  _RailCell(
                                    page: page,
                                    width: _cell,
                                    tickWidth: tick,
                                    selected: (current - index).abs() < 0.5,
                                    foreground: (current - index).abs() < 0.5
                                        ? (onMine
                                            ? palette.onBrand
                                            : palette.canvas)
                                        : (index == widget.myPage
                                            ? palette.brandText
                                            : palette.ink),
                                    palette: palette,
                                    pulse: widget.pulse,
                                    semanticLabel: _spoken(page),
                                    onTap: () => widget.onSelect(index),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Acima disso os traços ficam finos demais para ler.
const _maxTicks = 8;

class _RailCell extends StatelessWidget {
  const _RailCell({
    required this.page,
    required this.width,
    required this.tickWidth,
    required this.selected,
    required this.foreground,
    required this.palette,
    required this.pulse,
    required this.semanticLabel,
    required this.onTap,
  });

  final GroupsDeckPage page;
  final double width;
  final double tickWidth;
  final bool selected;
  final Color foreground;
  final GroupsDeckPalette palette;
  final Animation<double> pulse;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pending = foreground.withValues(alpha: selected ? 0.28 : 0.26);
    return GroupsDeckPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: semanticLabel,
      child: SizedBox(
        width: width,
        height: GroupsDeckRail.height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 26,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    page.letter,
                    textScaler: TextScaler.noScaling,
                    style: AppTypography.soraRegular(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 26 / 21,
                      color: foreground,
                    ),
                  ),
                  if (page.isLive) ...[
                    const SizedBox(width: 5),
                    GroupsDeckLiveDot(pulse: pulse),
                  ] else if (page.state == GroupsDeckGroupState.complete) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.check_rounded, size: 15, color: foreground),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              width: tickWidth,
              height: 4,
              // Um traço por jogo enquanto couber; grupo grande vira uma barra
              // só, na mesma proporção.
              child: page.totalMatches > _maxTicks
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (page.doneMatches > 0)
                            Expanded(
                              flex: page.doneMatches,
                              child: ColoredBox(color: foreground),
                            ),
                          if (page.liveMatches > 0)
                            Expanded(
                              flex: page.liveMatches,
                              child: ColoredBox(color: palette.liveFill),
                            ),
                          if (page.totalMatches >
                              page.doneMatches + page.liveMatches)
                            Expanded(
                              flex: page.totalMatches -
                                  page.doneMatches -
                                  page.liveMatches,
                              child: ColoredBox(color: pending),
                            ),
                        ],
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < page.totalMatches; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: i < page.doneMatches
                                    ? foreground
                                    : (i < page.doneMatches + page.liveMatches
                                        ? palette.liveFill
                                        : pending),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
