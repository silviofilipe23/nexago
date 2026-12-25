import 'package:flutter/material.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_pressable.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';

/// "Filtrar", ou o filtro ativo em botão cheio.
class ScoreboardDockFilterButton extends StatelessWidget {
  const ScoreboardDockFilterButton({
    super.key,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  /// Fatia da doca que um filtro de nome comprido pode tomar das visões.
  static const maxShare = 0.42;

  static const _sidePadding = 18.0;
  static const _iconSize = 18.0;
  static const _iconGap = 7.0;

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final ink = isActive ? palette.onDockSelected : palette.dockInk;
    return AlbumPressable(
      semanticLabel: isActive ? 'Filtro $label. Trocar' : 'Filtrar os jogos',
      expanded: false,
      onTap: onTap,
      child: ScoreboardDockGlass(
        color: isActive ? palette.dockSelected : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomPaint(
                size: const Size.square(_iconSize),
                painter: _FilterGlyph(ink),
              ),
              const SizedBox(width: _iconGap),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ScoreboardPalette.text(
                    14,
                    FontWeight.w700,
                    height: 20,
                    letterSpacing: -0.4,
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A fileira de opções que toma o lugar da doca, com o X para fechar.
class ScoreboardDockFilters extends StatefulWidget {
  const ScoreboardDockFilters({
    super.key,
    required this.filters,
    required this.onSelect,
    required this.onClose,
  });

  final List<ScoreboardFilterChip> filters;

  /// Id do filtro.
  final ValueChanged<String> onSelect;
  final VoidCallback onClose;

  @override
  State<ScoreboardDockFilters> createState() => _ScoreboardDockFiltersState();
}

class _ScoreboardDockFiltersState extends State<ScoreboardDockFilters> {
  static const _openDuration = Duration(milliseconds: 240);
  static const _openCurve = Cubic(0.2, 0.8, 0.2, 1);
  static const _openTravel = 28.0;
  static const _closeWidth = 54.0;
  static const _inset = 5.0;

  /// Onde a opção ativa para ao abrir: perto do começo, com vizinha à vista.
  static const _selectedAlignment = 0.25;

  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
  }

  void _revealSelected() {
    final selected = _selectedKey.currentContext;
    if (selected == null) return;
    Scrollable.ensureVisible(selected, alignment: _selectedAlignment);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Filtrar os jogos',
      child: Row(
        children: [
          Expanded(child: _entrance(context, _chips())),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: palette.dockBorder)),
            ),
            child: AlbumPressable(
              semanticLabel: 'Fechar o filtro',
              onTap: widget.onClose,
              child: SizedBox(
                width: _closeWidth,
                height: ScoreboardDock.height,
                child: Center(
                  child: ScoreboardStageIcon(
                    ScoreboardStageGlyph.close,
                    color: palette.dockInk,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chips() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: _inset),
    child: Row(
      children: [
        for (final filter in widget.filters)
          _FilterOption(
            key: filter.isSelected ? _selectedKey : ValueKey(filter.id),
            filter: filter,
            onTap: () => widget.onSelect(filter.id),
          ),
      ],
    ),
  );

  Widget _entrance(BuildContext context, Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _openDuration,
      curve: _openCurve,
      child: child,
      builder: (_, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset((1 - progress) * _openTravel, 0),
          child: child,
        ),
      ),
    );
  }
}

class _FilterOption extends StatelessWidget {
  const _FilterOption({super.key, required this.filter, required this.onTap});

  static const _pillHeight = 46.0;
  static const _pillPadding = 15.0;

  final ScoreboardFilterChip filter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final isSelected = filter.isSelected;
    return PosterPressable(
      semanticLabel: filter.label,
      selected: isSelected,
      onTap: onTap,
      child: SizedBox(
        height: ScoreboardDock.height,
        child: Center(
          child: Container(
            height: _pillHeight,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: _pillPadding),
            decoration: BoxDecoration(
              color: isSelected ? palette.dockSelected : Colors.transparent,
              borderRadius: BorderRadius.circular(_pillHeight / 2),
            ),
            child: Text(
              filter.label,
              maxLines: 1,
              style: ScoreboardPalette.text(
                14,
                FontWeight.w700,
                height: 20,
                letterSpacing: -0.4,
                color: isSelected ? palette.onDockSelected : palette.dockInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Três traços que encurtam, numa grade de 24.
class _FilterGlyph extends CustomPainter {
  const _FilterGlyph(this.color);

  static const _grid = 24.0;
  static const _strokes = [
    (Offset(4, 7), Offset(20, 7)),
    (Offset(7, 12), Offset(17, 12)),
    (Offset(10, 17), Offset(14, 17)),
  ];

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final (from, to) in _strokes) {
      canvas.drawLine(from, to, paint);
    }
  }

  @override
  bool shouldRepaint(_FilterGlyph old) => old.color != color;
}
