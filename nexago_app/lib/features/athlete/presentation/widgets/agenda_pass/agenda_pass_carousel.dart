import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_pass_card.dart';
import 'agenda_pass_card_deck.dart';

/// O baralho dos compromissos de Próximos: o passe da frente e, na borda
/// direita, os dois seguintes nas suas cores. Ocupa a altura que o pai der.
class AgendaPassCarousel extends StatefulWidget {
  const AgendaPassCarousel({
    super.key,
    required this.controller,
    required this.items,
    required this.now,
    required this.onPageChanged,
    required this.onOpen,
  });

  final PageController controller;
  final List<AthleteAgendaItem> items;
  final DateTime now;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<AthleteAgendaItem> onOpen;

  @override
  State<AgendaPassCarousel> createState() => _AgendaPassCarouselState();
}

class _AgendaPassCarouselState extends State<AgendaPassCarousel> {
  late int _current = _pageOf(widget.controller);

  static int _pageOf(PageController controller) {
    if (controller.positions.length == 1 &&
        controller.position.haveDimensions) {
      return controller.page?.round() ?? controller.initialPage;
    }
    return controller.initialPage;
  }

  @override
  void didUpdateWidget(AgendaPassCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _current = _pageOf(widget.controller);
    }
  }

  void _changed(int index) {
    setState(() => _current = index);
    widget.onPageChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    return AgendaPassDeckStage(
      controller: widget.controller,
      current: _current.clamp(0, items.length - 1),
      onPageChanged: _changed,
      onTapCard: (index) => widget.onOpen(items[index]),
      cards: [
        for (final item in items)
          RepaintBoundary(
            child: AgendaPassCard(
              item: item,
              deck: items,
              now: widget.now,
              onTap: () => widget.onOpen(item),
            ),
          ),
      ],
    );
  }
}

/// As barrinhas embaixo do baralho: a atual é mais larga e na cor do tipo.
class AgendaPassIndicators extends StatelessWidget {
  const AgendaPassIndicators({
    super.key,
    required this.count,
    required this.current,
    required this.activeColor,
    required this.onSelect,
  });

  /// Além disto as barras ficam estreitas demais para o dedo: mostra uma
  /// janela em volta do passe atual.
  static const _maxVisible = 7;
  static const _touchHeight = 44.0;
  static const _activeFlex = 1.9;

  final int count;
  final int current;
  final Color activeColor;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox(height: _touchHeight);
    final visible = count < _maxVisible ? count : _maxVisible;
    final first = (current - visible ~/ 2).clamp(0, count - visible);
    return SizedBox(
      height: _touchHeight,
      child: Row(
        children: [
          for (var i = first; i < first + visible; i++)
            _IndicatorBar(
              key: ValueKey('agenda-pass-indicator-$i'),
              label: 'Compromisso ${i + 1} de $count',
              selected: i == current,
              activeColor: activeColor,
              onTap: () => onSelect(i),
            ),
        ],
      ),
    );
  }
}

class _IndicatorBar extends StatelessWidget {
  const _IndicatorBar({
    super.key,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  static const _flexUnit = 1000;

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? AgendaPassIndicators._activeFlex : 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, flex, child) => Expanded(
        flex: (flex * _flexUnit).round(),
        child: child ?? const SizedBox.shrink(),
      ),
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: selected
                    ? activeColor
                    : colors.onSurface.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
