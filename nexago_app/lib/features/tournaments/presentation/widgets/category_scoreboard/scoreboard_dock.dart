import 'package:flutter/material.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_dock_filters.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';

/// Uma visão da categoria na doca: "Partidas", "Grupos", "Chave".
@immutable
class ScoreboardDockTab {
  const ScoreboardDockTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;
}

/// A doca do polegar: as visões numa pílula de vidro e, ao lado, o filtro, que
/// troca a doca inteira pelas opções.
///
/// Tem [height] de altura e a largura que receber; margem e área segura são de
/// quem a posiciona.
class ScoreboardDock extends StatefulWidget {
  const ScoreboardDock({
    super.key,
    required this.tabs,
    this.filterLabel,
    this.isFiltered = false,
    this.filters = const [],
    this.onSelectFilter,
  });

  static const height = ScoreboardMetrics.dockHeight;

  /// As visões da categoria, na ordem.
  final List<ScoreboardDockTab> tabs;

  /// "Filtrar" ou o filtro ativo. Nulo = sem botão de filtro.
  final String? filterLabel;

  /// Há filtro ativo: o botão fica cheio.
  final bool isFiltered;
  final List<ScoreboardFilterChip> filters;

  /// Id do filtro.
  final ValueChanged<String>? onSelectFilter;

  @override
  State<ScoreboardDock> createState() => ScoreboardDockState();
}

/// Pública só para quem monta a doca poder fechar as opções.
class ScoreboardDockState extends State<ScoreboardDock> {
  /// A altura é fixa: o texto cresce até aqui.
  static const _maxTextScale = 1.2;
  static const _gap = 8.0;

  bool _isOpen = false;

  bool get _canFilter =>
      widget.filterLabel != null && widget.filters.isNotEmpty;

  void closeFilters() => _setOpen(false);

  void _setOpen(bool value) {
    if (_isOpen != value) setState(() => _isOpen = value);
  }

  @override
  void didUpdateWidget(ScoreboardDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canFilter) _isOpen = false;
  }

  void _selectFilter(String id) {
    _setOpen(false);
    widget.onSelectFilter?.call(id);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ScoreboardDock.height,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: _isOpen ? _options() : _closed(context),
    ),
  );

  Widget _options() => ScoreboardDockGlass(
    child: ScoreboardDockFilters(
      filters: widget.filters,
      onSelect: _selectFilter,
      onClose: closeFilters,
    ),
  );

  Widget _closed(BuildContext context) {
    final label = widget.filterLabel;
    return LayoutBuilder(
      builder: (_, constraints) => Row(
        children: [
          Expanded(
            child: ScoreboardDockGlass(child: _Tabs(tabs: widget.tabs)),
          ),
          if (label != null && _canFilter) ...[
            const SizedBox(width: _gap),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    constraints.maxWidth * ScoreboardDockFilterButton.maxShare,
              ),
              child: ScoreboardDockFilterButton(
                label: label,
                isActive: widget.isFiltered,
                onTap: () => _setOpen(true),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.tabs});

  static const _inset = 5.0;

  /// Respiro de cada visão, contado em letras: rótulo curto não vira tira.
  static const _paddingInLetters = 5;

  final List<ScoreboardDockTab> tabs;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _inset),
    child: Row(
      children: [
        for (final tab in tabs)
          Expanded(
            flex: tab.label.length + _paddingInLetters,
            child: _Tab(tab: tab),
          ),
      ],
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab});

  static const _pillHeight = 46.0;
  static const _pillPadding = 6.0;

  final ScoreboardDockTab tab;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final isSelected = tab.isSelected;
    return PosterPressable(
      semanticLabel: tab.label,
      selected: isSelected,
      onTap: tab.onTap,
      // O alvo é a altura inteira da doca; a pílula, menor.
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
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tab.label,
                style: ScoreboardPalette.text(
                  14,
                  isSelected ? FontWeight.w700 : FontWeight.w600,
                  height: 20,
                  letterSpacing: -0.4,
                  color: isSelected ? palette.onDockSelected : palette.dockInk,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pílula da doca: tinge e contorna. Sem desfoque, porque atrás dela só há
/// cor lisa em todas as visões.
class ScoreboardDockGlass extends StatelessWidget {
  const ScoreboardDockGlass({super.key, required this.child, this.color});

  static const _radius = BorderRadius.all(
    Radius.circular(ScoreboardDock.height / 2),
  );

  /// Padrão: o vidro do tema.
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    return ClipRRect(
      borderRadius: _radius,
      child: ColoredBox(
        color: color ?? palette.dockGlass,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: _radius,
            border: Border.all(color: palette.dockBorder),
          ),
          child: SizedBox(height: ScoreboardDock.height, child: child),
        ),
      ),
    );
  }
}
