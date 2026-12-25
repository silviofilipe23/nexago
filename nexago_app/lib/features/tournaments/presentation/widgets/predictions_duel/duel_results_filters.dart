import 'dart:async';

import 'package:flutter/material.dart';

import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import '../tournament_poster/poster_atoms.dart';

/// Uma opção da fileira de categorias.
@immutable
class DuelFilterOption {
  const DuelFilterOption({
    required this.id,
    required this.label,
    required this.semanticLabel,
    this.count = 0,
  });

  final String id;
  final String label;
  final String semanticLabel;

  /// Zero não mostra número.
  final int count;
}

/// Fileira de categorias que rola de lado e sangra até a borda. Serve à folha
/// "Resultados" e à lista de jogos abertos.
class DuelFilterBar extends StatelessWidget {
  const DuelFilterBar({
    super.key,
    required this.options,
    required this.selectedId,
    required this.onSelect,
  });

  static const double height = 48;
  static const double _gap = 6;

  final List<DuelFilterOption> options;
  final String selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: RankingMetrics.gutter),
    child: Row(
      spacing: _gap,
      children: [
        for (final option in options)
          _Chip(
            key: ValueKey(option.id),
            option: option,
            selected: option.id == selectedId,
            onTap: () => onSelect(option.id),
          ),
      ],
    ),
  );
}

class _Chip extends StatefulWidget {
  const _Chip({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final DuelFilterOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Chip> createState() => _ChipState();
}

class _ChipState extends State<_Chip> {
  static const Duration _reveal = Duration(milliseconds: 240);

  @override
  void initState() {
    super.initState();
    if (widget.selected) _revealAfterLayout(animate: false);
  }

  @override
  void didUpdateWidget(_Chip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) _revealAfterLayout();
  }

  /// Traz a categoria escolhida para dentro da tela. Só na fileira: o
  /// `Scrollable.ensureVisible` mexeria também na folha.
  void _revealAfterLayout({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = mounted ? context.findRenderObject() : null;
      if (box == null) return;
      final still = !animate || MediaQuery.disableAnimationsOf(context);
      unawaited(
        Scrollable.of(context).position.ensureVisible(
          box,
          alignment: 0.5,
          duration: still ? Duration.zero : _reveal,
          curve: Curves.easeOut,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final option = widget.option;
    final ink = widget.selected
        ? RankingPalette.onContrast
        : RankingPalette.ink;
    return Semantics(
      container: true,
      child: PosterPressable(
        semanticLabel: option.semanticLabel,
        selected: widget.selected,
        onTap: widget.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: DuelFilterBar.height),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: ShapeDecoration(
                color: widget.selected
                    ? RankingPalette.contrast
                    : RankingPalette.pill,
                shape: const StadiumBorder(),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 6,
                children: [
                  Text(
                    option.label,
                    style: rankingRowText(
                      size: 13,
                      line: 20,
                      weight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  if (option.count > 0)
                    Text(
                      '${option.count}',
                      style: rankingRowMono(size: 13, line: 20, color: ink),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
