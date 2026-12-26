import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/toast/app_toast_dock.dart';
import '../../../domain/my_tournaments_models.dart';
import 'my_tournaments_style.dart';

/// Segmentado flutuante "Em andamento | Histórico": toque ou arraste do
/// polegar, que segue [position] (0 a 1) junto com as listas.
class MyTournamentsDock extends StatefulWidget {
  const MyTournamentsDock({
    super.key,
    required this.position,
    required this.selected,
    required this.ongoingCount,
    required this.completedCount,
    required this.live,
    required this.hidden,
    required this.onSelect,
  });

  final AnimationController position;
  final MyTournamentsTab selected;

  /// `null` enquanto as inscrições não chegam.
  final int? ongoingCount;
  final int? completedCount;

  /// Ponto vermelho em "Em andamento": há chamada de quadra.
  final bool live;

  /// Some durante a busca, que olha as duas listas.
  final bool hidden;
  final ValueChanged<MyTournamentsTab> onSelect;

  @override
  State<MyTournamentsDock> createState() => _MyTournamentsDockState();
}

class _MyTournamentsDockState extends State<MyTournamentsDock> {
  static const double _pad = 5;

  void _select(MyTournamentsTab tab) {
    if (tab != widget.selected) HapticFeedback.selectionClick();
    widget.onSelect(tab);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final bottom = MyTournamentsMetrics.dockBottom(context);
    const height = MyTournamentsMetrics.dockHeight;
    final canvas = colors.canvas;

    return IgnorePointer(
      ignoring: widget.hidden,
      child: ExcludeSemantics(
        excluding: widget.hidden,
        child: AnimatedSlide(
          offset: Offset(0, widget.hidden ? 1.2 : 0),
          duration: myTournamentsMotion(context, 460),
          curve: MyTournamentsMetrics.ease,
          child: DecoratedBox(
            // Fundo sólido: o que rola não aparece cortado atrás da pílula.
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [canvas, canvas, canvas.withValues(alpha: 0)],
                stops: [0, (bottom + height) / (bottom + height + 10), 1],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, bottom),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AppToastDockAnchor(
                    enabled: !widget.hidden,
                    child: LayoutBuilder(
                      builder: (context, constraints) =>
                          _pill(colors, constraints.maxWidth),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(AppThemeColors colors, double width) {
    final thumb = (width - 2 * _pad) / 2;
    return GestureDetector(
      onHorizontalDragUpdate: (d) => widget.position.value =
          (widget.position.value + (d.primaryDelta ?? 0) / thumb).clamp(
            0.0,
            1.0,
          ),
      onHorizontalDragEnd: (_) => _select(
        widget.position.value < 0.5
            ? MyTournamentsTab.ongoing
            : MyTournamentsTab.completed,
      ),
      child: Container(
        height: MyTournamentsMetrics.dockHeight,
        decoration: ShapeDecoration(
          color: colors.mtSheet,
          shape: const StadiumBorder(),
        ),
        child: AnimatedBuilder(
          animation: widget.position,
          builder: (context, _) => Stack(
            children: [
              Positioned(
                left: _pad + thumb * widget.position.value,
                top: _pad,
                bottom: _pad,
                width: thumb,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.mtControl,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  children: [
                    _segment(
                      colors,
                      MyTournamentsTab.ongoing,
                      'Em andamento',
                      widget.ongoingCount,
                      on: widget.position.value < 0.5,
                      live: widget.live,
                    ),
                    _segment(
                      colors,
                      MyTournamentsTab.completed,
                      'Histórico',
                      widget.completedCount,
                      on: widget.position.value >= 0.5,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segment(
    AppThemeColors colors,
    MyTournamentsTab tab,
    String label,
    int? count, {
    required bool on,
    bool live = false,
  }) {
    final ink = on ? colors.onSurface : colors.mtSheetMuted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: tab == widget.selected,
        label: [
          label,
          if (count != null) '$count',
          if (live) 'chamada de quadra agora',
        ].join(', '),
        excludeSemantics: true,
        onTap: () => _select(tab),
        child: GestureDetector(
          key: Key('my-tournaments-tab-${tab.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _select(tab),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    if (live) ...[
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: AppColors.live,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: myTournamentsSora(
                        15,
                        20,
                        FontWeight.w700,
                        ink,
                        spacing: -0.25,
                      ),
                    ),
                    if (count != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '$count',
                        style: myTournamentsMono(16, 20, FontWeight.w800, ink),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
