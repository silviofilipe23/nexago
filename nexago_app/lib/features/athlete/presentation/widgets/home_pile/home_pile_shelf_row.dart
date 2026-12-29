import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../../../core/theme/app_motion.dart';
import 'home_pile_shelf_data.dart';
import 'home_pile_shelf_labels.dart';
import 'home_pile_shelf_metrics.dart';
import 'home_pile_shelf_parts.dart';

/// Um cartão da fileira, com a largura que ocupa e a aba a que pertence.
@immutable
class HomePileShelfEntry {
  const HomePileShelfEntry({
    required this.tab,
    required this.width,
    required this.child,
  });

  final HomePileShelfTab tab;
  final double width;
  final Widget child;
}

/// Onde cada cartão encosta na margem esquerda.
List<double> homePileShelfOffsets(List<HomePileShelfEntry> entries) {
  final offsets = <double>[];
  var at = 0.0;
  for (final entry in entries) {
    offsets.add(at);
    at += entry.width + HomePileShelfMetrics.tileGap;
  }
  return offsets;
}

/// A aba do primeiro cartão ainda bem visível; no fim da fileira, a última.
HomePileShelfTab homePileShelfTabAt(
  List<HomePileShelfEntry> entries, {
  required double scroll,
  required double maxScroll,
}) {
  if (maxScroll > 0 && scroll >= maxScroll - 2) return entries.last.tab;
  final offsets = homePileShelfOffsets(entries);
  for (var i = 0; i < entries.length; i++) {
    if (offsets[i] + entries[i].width * 0.6 > scroll) return entries[i].tab;
  }
  return entries.last.tab;
}

/// A prateleira aberta: as abas e uma fileira só com os cartões de todas
/// elas. A aba é uma âncora: tocar leva ao grupo, deslizar troca a aba.
class HomePileShelfRow extends StatefulWidget {
  const HomePileShelfRow({
    super.key,
    required this.tabs,
    required this.entries,
    required this.hasLive,
    required this.metrics,
    required this.inset,
  });

  final List<HomePileShelfTab> tabs;
  final List<HomePileShelfEntry> entries;
  final bool hasLive;
  final HomePileShelfMetrics metrics;

  /// Margem lateral do conteúdo (maior no tablet).
  final double inset;

  /// Espaço da seta de fechar, à direita das abas.
  static const double arrowWidth = 48;

  @override
  State<HomePileShelfRow> createState() => _HomePileShelfRowState();
}

class _HomePileShelfRowState extends State<HomePileShelfRow> {
  final ScrollController _scroll = ScrollController();
  late HomePileShelfTab _active = widget.tabs.first;

  /// A aba tocada fica escolhida até o dedo mexer na fileira: o último grupo
  /// pode ser curto demais para encostar na margem.
  bool _isPinned = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_followScroll);
  }

  @override
  void didUpdateWidget(HomePileShelfRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.tabs.contains(_active)) {
      _active = widget.tabs.first;
      _isPinned = false;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _followScroll() {
    if (_isPinned) return;
    final tab = homePileShelfTabAt(
      widget.entries,
      scroll: _scroll.offset,
      maxScroll: _scroll.position.maxScrollExtent,
    );
    if (tab != _active) setState(() => _active = tab);
  }

  void _goTo(HomePileShelfTab tab) {
    setState(() {
      _active = tab;
      _isPinned = true;
    });
    final first = widget.entries.indexWhere((entry) => entry.tab == tab);
    if (first < 0 || !_scroll.hasClients) return;
    final target = math.min(
      homePileShelfOffsets(widget.entries)[first],
      _scroll.position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
      return;
    }
    unawaited(
      _scroll.animateTo(
        target,
        duration: AppMotion.slow,
        curve: AppMotion.curve,
      ),
    );
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _isPinned = false;
    }
    // A fileira não é a rolagem da página: a barra de abas não encolhe.
    return true;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: Stack(
          children: [
            Positioned(
              top: HomePileShelfMetrics.chipsTop,
              left: widget.inset,
              right: widget.inset + HomePileShelfRow.arrowWidth,
              height: HomePileShelfMetrics.chipHeight,
              child: _Chips(
                tabs: widget.tabs,
                active: _active,
                hasLive: widget.hasLive,
                onSelected: _goTo,
              ),
            ),
            Positioned(
              top: HomePileShelfMetrics.tilesTop,
              left: 0,
              right: 0,
              height: widget.metrics.tileHeight,
              child: _buildTiles(),
            ),
          ],
        ),
      );

  Widget _buildTiles() => ListView.builder(
    key: const Key('home-shelf-row'),
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    physics: _SnapPhysics(
      offsets: () => homePileShelfOffsets(widget.entries),
      parent: const BouncingScrollPhysics(),
    ),
    // Só monta o que aparece: é a montagem que conta a novidade como vista.
    scrollCacheExtent: const ScrollCacheExtent.pixels(0),
    padding: EdgeInsets.only(
      left: widget.inset,
      right: widget.inset - HomePileShelfMetrics.tileGap,
    ),
    itemCount: widget.entries.length,
    itemExtentBuilder: (index, _) => index >= widget.entries.length
        ? null
        : widget.entries[index].width + HomePileShelfMetrics.tileGap,
    itemBuilder: (context, index) => Padding(
      padding: const EdgeInsets.only(right: HomePileShelfMetrics.tileGap),
      child: _FittedTile(
        height: widget.metrics.tileHeight,
        child: widget.entries[index].child,
      ),
    ),
  );
}

/// Em tela baixa demais o cartão encolhe inteiro, em vez de cortar texto.
class _FittedTile extends StatelessWidget {
  const _FittedTile({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const designed = HomePileShelfMetrics.minTileHeight;
    if (height >= designed) return child;
    return LayoutBuilder(
      builder: (context, box) => FittedBox(
        child: SizedBox(
          width: box.maxWidth * designed / height,
          height: designed,
          child: child,
        ),
      ),
    );
  }
}

/// Para sempre com um cartão encostado na margem.
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.offsets, super.parent});

  /// Função, e não lista: a rolagem não troca de física quando só os cartões
  /// mudam.
  final ValueGetter<List<double>> offsets;

  static const double _drag = 0.135;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(offsets: offsets, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final rest = FrictionSimulation(_drag, position.pixels, velocity).finalX;
    final target = [...offsets(), position.maxScrollExtent]
        .map((o) => math.min(o, position.maxScrollExtent))
        .reduce((a, b) => (a - rest).abs() <= (b - rest).abs() ? a : b);
    final tolerance = toleranceFor(position);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({
    required this.tabs,
    required this.active,
    required this.hasLive,
    required this.onSelected,
  });

  final List<HomePileShelfTab> tabs;
  final HomePileShelfTab active;
  final bool hasLive;
  final ValueChanged<HomePileShelfTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      spacing: 6,
      children: [
        for (final tab in tabs)
          _Chip(
            key: Key('home-shelf-tab-${tab.name}'),
            label: homePileShelfTabLabel(tab, hasLive: hasLive),
            isSelected: tab == active,
            onTap: () => onSelected(tab),
          ),
      ],
    );
    // Letra grande em tela estreita: as abas encolhem juntas, todas à vista.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: row,
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    return HomePileShelfPressable(
      semanticsLabel: label,
      selected: isSelected,
      onTap: onTap,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.base,
        height: HomePileShelfMetrics.chipHeight,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? tones.ink : tones.raised,
          borderRadius: BorderRadius.circular(
            HomePileShelfMetrics.chipHeight / 2,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: homePileShelfText(
            14,
            weight: FontWeight.w700,
            color: isSelected ? tones.colors.canvas : tones.ink,
          ),
        ),
      ),
    );
  }
}
