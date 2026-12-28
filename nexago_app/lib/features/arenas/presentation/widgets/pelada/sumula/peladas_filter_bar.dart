import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../../core/theme/app_motion.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../domain/pelada.dart';
import 'sumula_look.dart';
import 'sumula_pressable.dart';

/// `Todas 9` · `Pendentes 1` · uma pílula por arena. Rola na horizontal e gruda
/// sob a barra do topo.
class PeladasFilterBar extends StatefulWidget {
  const PeladasFilterBar({
    super.key,
    required this.filter,
    required this.total,
    required this.pendingCount,
    required this.arenas,
    required this.onChanged,
    this.inset = 0,
  });

  final PeladaFilter filter;
  final int total;

  /// 0 esconde "Pendentes".
  final int pendingCount;
  final List<PeladaArenaCount> arenas;
  final ValueChanged<PeladaFilter> onChanged;

  /// Folga lateral a mais, no tablet.
  final double inset;

  @override
  State<PeladasFilterBar> createState() => _PeladasFilterBarState();
}

class _PeladasFilterBarState extends State<PeladasFilterBar> {
  final ScrollController _controller = ScrollController();

  /// Quanto da pílula anterior fica à vista depois de escolher uma.
  static const double _peek = 60;
  static const double _fade = 20;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(BuildContext pill, PeladaFilter filter) {
    widget.onChanged(filter);
    final box = pill.findRenderObject()!;
    final target =
        (RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset -
                _peek)
            .clamp(0.0, _controller.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
    } else {
      _controller.animateTo(
        target,
        duration: AppMotion.base,
        curve: AppMotion.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chips = <(PeladaFilter, String, int)>[
      (const PeladaFilter.all(), 'Todas', widget.total),
      if (widget.pendingCount > 0)
        (const PeladaFilter.pending(), 'Pendentes', widget.pendingCount),
      for (final a in widget.arenas)
        (PeladaFilter.arena(a.name), a.name, a.count),
    ];
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => LinearGradient(
        colors: const [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 1 - _fade / rect.width, 1],
      ).createShader(rect),
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(
          left: SumulaLook.gutter + widget.inset,
          right: 36 + widget.inset,
          bottom: 2,
        ),
        child: Row(
          children: [
            for (final (i, (filter, label, count)) in chips.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Builder(
                builder: (pill) => _Pill(
                  key: Key(
                    'pelada-filter-'
                    '${filter.pending ? 'pending' : filter.arena ?? 'all'}',
                  ),
                  label: label,
                  count: count,
                  selected: filter == widget.filter,
                  onTap: () => _select(pill, filter),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = selected ? colors.canvas : colors.onSurface;
    return SumulaPressable(
      label: '$label, $count',
      selected: selected,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Center(
          widthFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: selected
                  ? colors.onSurface
                  : colors.onSurface.withValues(
                      alpha: colors.isDark ? 0.10 : 0.07,
                    ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: SumulaType.sora(
                    13,
                    line: 18,
                    weight: FontWeight.w700,
                    spacing: -0.1,
                    color: ink,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  '$count',
                  style: SumulaType.mono(
                    12,
                    line: 18,
                    color: selected
                        ? ink.withValues(alpha: 0.75)
                        : (colors.isDark
                            ? const Color(0xFFB8B8C0)
                            : SumulaLook.mid(colors)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
