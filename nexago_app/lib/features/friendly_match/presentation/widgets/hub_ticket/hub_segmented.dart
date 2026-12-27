import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'hub_badge.dart';
import 'hub_glass.dart';
import 'hub_metrics.dart';
import 'hub_palette.dart';
import 'hub_scroll.dart';
import 'hub_text.dart';

/// Uma aba do controle: o grupo, quantos itens tem e quantas vezes um
/// bilhete já caiu nela ([landings]; cada um faz o selo pular).
class HubTab {
  const HubTab({required this.group, this.count = 0, this.landings = 0});

  final InviteHubGroup group;

  /// Zero não mostra selo.
  final int count;
  final int landings;

  String get semanticLabel =>
      count > 0 ? '${group.label}, $count' : group.label;
}

const double _railPadding = 4;
const double _thumbHeight = 40;

TextStyle _labelStyle(Color color) =>
    hubSora(13, FontWeight.w600, color, spacing: -0.35, line: 18);

/// Controle dos quatro grupos: vidro, com um indicador que segue o dedo.
///
/// Quando as abas não cabem (tela estreita com fonte grande), o trilho rola
/// por dentro da pílula e acompanha o indicador.
class HubSegmented extends StatefulWidget {
  const HubSegmented({
    super.key,
    required this.scroll,
    required this.tabs,
    required this.onSelect,
  });

  final HubScroll scroll;
  final List<HubTab> tabs;
  final ValueChanged<InviteHubGroup> onSelect;

  @override
  State<HubSegmented> createState() => _HubSegmentedState();
}

class _HubSegmentedState extends State<HubSegmented> {
  final _rail = ScrollController();
  _TabSpans? _spans;
  double _page = 0;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_follow);
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_follow);
    _rail.dispose();
    super.dispose();
  }

  /// Mantém o indicador no meio do trilho enquanto o grupo muda.
  void _follow() {
    final page = widget.scroll.page;
    final spans = _spans;
    if (page == _page) return;
    _page = page;
    if (spans == null || !_rail.hasClients) return;
    final rail = _rail.position;
    if (!rail.hasContentDimensions || rail.maxScrollExtent <= 0) return;
    final (left, width) = spans.at(page);
    final center = _railPadding + left + width / 2;
    _rail.jumpTo(
      (center - rail.viewportDimension / 2).clamp(0, rail.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) => HubGlass(
        child: SizedBox(
          height: HubMetrics.tabsHeight,
          child: LayoutBuilder(
            builder: (context, box) {
              final spans = _TabSpans.measure(
                context,
                widget.tabs,
                box.maxWidth - _railPadding * 2,
              );
              _spans = spans;
              return _RailEdges(
                controller: _rail,
                enabled: spans.overflows,
                child: SingleChildScrollView(
                  controller: _rail,
                  scrollDirection: Axis.horizontal,
                  physics: spans.overflows
                      ? const ClampingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: _railPadding),
                  child: _track(spans),
                ),
              );
            },
          ),
        ),
      );

  Widget _track(_TabSpans spans) => ListenableBuilder(
        listenable: widget.scroll,
        builder: (context, _) {
          final (left, width) = spans.at(widget.scroll.page);
          return SizedBox(
            width: spans.total,
            height: HubMetrics.tabsHeight,
            child: Stack(
              children: [
                Positioned(
                  key: const Key('hub-indicator'),
                  left: left,
                  top: (HubMetrics.tabsHeight - _thumbHeight) / 2,
                  width: width,
                  height: _thumbHeight,
                  child: const _Thumb(),
                ),
                _tabs(spans, widget.scroll.selected),
              ],
            ),
          );
        },
      );

  Widget _tabs(_TabSpans spans, InviteHubGroup selected) => Semantics(
        role: SemanticsRole.tabBar,
        container: true,
        explicitChildNodes: true,
        label: 'Convites',
        child: Row(
          children: [
            for (final (index, tab) in widget.tabs.indexed)
              SizedBox(
                width: spans.widths[index],
                height: HubMetrics.tabsHeight,
                child: _Tab(
                  key: Key('hub-tab-${tab.group.name}'),
                  tab: tab,
                  selected: tab.group == selected,
                  onTap: () => widget.onSelect(tab.group),
                ),
              ),
          ],
        ),
      );
}

/// Largura de cada aba: a do texto com o selo, mais a sobra dividida igual.
class _TabSpans {
  const _TabSpans({required this.widths, required this.overflows});

  factory _TabSpans.measure(
    BuildContext context,
    List<HubTab> tabs,
    double available,
  ) {
    final style = _labelStyle(context.themeColors.hubInk);
    final natural = [
      for (final tab in tabs)
        hubTextWidth(context, tab.group.label, style) +
            HubBadge.widthOf(context, tab.count),
    ];
    final spare =
        (available - natural.fold(0.0, (sum, w) => sum + w)) / tabs.length;
    final overflows = spare < _minSpare;
    final extra = overflows ? _railSpare : spare;
    return _TabSpans(
      widths: [for (final width in natural) width + extra],
      overflows: overflows,
    );
  }

  /// Respiro (dos dois lados somados) abaixo do qual as abas se confundem.
  static const double _minSpare = 9;

  /// Respiro de cada aba quando o trilho rola.
  static const double _railSpare = 18;

  final List<double> widths;
  final bool overflows;

  double get total => widths.fold(0, (sum, width) => sum + width);

  double _left(int index) => widths.take(index).fold(0, (sum, w) => sum + w);

  /// Esquerda e largura do indicador em [page], entre duas abas.
  (double, double) at(double page) {
    final from = page.floor();
    final to = math.min(from + 1, widths.length - 1);
    final t = page - from;
    double mix(double a, double b) => a + (b - a) * t;
    return (mix(_left(from), _left(to)), mix(widths[from], widths[to]));
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb();

  @override
  Widget build(BuildContext context) {
    final surface = context.themeColors.hubThumb;
    return CustomPaint(
      painter: HubShadowPainter(surface),
      foregroundPainter: HubSurfacePainter(surface),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final HubTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        role: SemanticsRole.tab,
        selected: selected,
        label: tab.semanticLabel,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            focusColor: context.themeColors.hubPressed,
            child: _content(context.themeColors),
          ),
        ),
      );

  Widget _content(AppThemeColors colors) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            tab.group.label,
            maxLines: 1,
            softWrap: false,
            style: _labelStyle(selected ? colors.hubInk : colors.hubSoftInk),
          ),
          HubBadge(
              count: tab.count, landings: tab.landings, selected: selected),
        ],
      );
}

/// Quando o trilho rola, apaga a ponta que ainda tem aba escondida.
class _RailEdges extends StatelessWidget {
  const _RailEdges({
    required this.controller,
    required this.enabled,
    required this.child,
  });

  final ScrollController controller;
  final bool enabled;
  final Widget child;

  static const double _reach = 30;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ListenableBuilder(
      listenable: controller,
      child: child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: _mask,
        child: child,
      ),
    );
  }

  Shader _mask(Rect bounds) {
    const solid = AppColors.black;
    final (before, after) = _hidden();
    final reach = _reach / bounds.width;
    Color veil(double hidden) =>
        solid.withValues(alpha: 1 - (hidden / _reach).clamp(0, 1));
    return LinearGradient(
      stops: [0, reach, 1 - reach, 1],
      colors: [veil(before), solid, solid, veil(after)],
    ).createShader(bounds);
  }

  /// Quanto do trilho está escondido antes e depois.
  (double, double) _hidden() {
    if (!controller.hasClients || !controller.position.hasContentDimensions) {
      return (0, _reach);
    }
    final position = controller.position;
    return (position.extentBefore, position.extentAfter);
  }
}
