import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../imersiva/class_look.dart';

/// As turmas da semana lado a lado, uma página por dia com turma. Deslizar
/// para o lado troca o dia; o vizinho espia na borda e tocar nele também
/// troca. A altura acompanha o dia escolhido.
///
/// Só o gesto lateral é dela: o vertical segue com a folha.
class PalcoDayPager extends StatefulWidget {
  const PalcoDayPager({
    super.key,
    required this.days,
    required this.selected,
    required this.onChanged,
    required this.heightOf,
    required this.labelOf,
    required this.pageBuilder,
    this.margins = EdgeInsets.zero,
  });

  /// Dias com turma, em ordem.
  final List<int> days;
  final int selected;
  final ValueChanged<int> onChanged;

  /// Altura da página do dia.
  final double Function(int day) heightOf;

  /// "Segunda", para o leitor de tela.
  final String Function(int day) labelOf;
  final Widget Function(BuildContext context, int day) pageBuilder;

  /// Até a coluna de leitura; os vizinhos espiam para além dela.
  final EdgeInsets margins;

  static const double gap = 10;

  /// Margem do lado em que o vizinho espia.
  static const double _neighbour = 28;
  static const Duration _duration = Duration(milliseconds: 300);

  @override
  State<PalcoDayPager> createState() => _PalcoDayPagerState();
}

class _PalcoDayPagerState extends State<PalcoDayPager>
    with SingleTickerProviderStateMixin {
  /// Velocidade (pontos por segundo) e distância que trocam de dia.
  static const double _flick = 350;
  static const double _enough = 90;

  /// Resistência depois do primeiro e do último dia.
  static const double _resistance = 0.28;

  /// Posição em páginas: 1,5 = entre a segunda e a terceira.
  late final AnimationController _page =
      AnimationController.unbounded(vsync: this, value: _index.toDouble());

  double _dragFrom = 0;
  double _dragged = 0;

  int get _index => math.max(0, widget.days.indexOf(widget.selected));
  int get _last => widget.days.length - 1;

  @override
  void didUpdateWidget(PalcoDayPager old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.days, widget.days)) {
      _page.value = _index.toDouble();
    } else if (old.selected != widget.selected) {
      _goTo(_index);
    }
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _page.value = index.toDouble();
      return;
    }
    _page.animateTo(
      index.toDouble(),
      duration: PalcoDayPager._duration,
      curve: ClassLook.curve,
    );
  }

  void _onStart(DragStartDetails _) {
    _page.stop();
    _dragFrom = _page.value;
    _dragged = 0;
  }

  void _onUpdate(DragUpdateDetails details, double step) {
    _dragged += details.primaryDelta ?? 0;
    final raw = _dragFrom - _dragged / step;
    final inside = raw.clamp(0.0, _last.toDouble());
    _page.value = inside + (raw - inside) * _resistance;
  }

  void _onEnd(double velocity) {
    final way = velocity.abs() > _flick
        ? -velocity.sign
        : _dragged.abs() > _enough
            ? -_dragged.sign
            : 0;
    final target = (_index + way.toInt()).clamp(0, _last);
    _goTo(target);
    if (target != _index) widget.onChanged(widget.days[target]);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.days.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final column = constraints.maxWidth - widget.margins.horizontal;
        final alone = _last == 0;
        final width = column -
            ClassLook.gutter -
            (alone ? ClassLook.gutter : PalcoDayPager._neighbour);
        final step = width + PalcoDayPager.gap;
        // O último dia encosta na margem da direita, e o anterior espia.
        final end =
            _last * step - (PalcoDayPager._neighbour - ClassLook.gutter);

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onHorizontalDragStart: alone ? null : _onStart,
          onHorizontalDragUpdate: alone ? null : (d) => _onUpdate(d, step),
          onHorizontalDragEnd:
              alone ? null : (d) => _onEnd(d.primaryVelocity ?? 0),
          onHorizontalDragCancel: alone ? null : () => _goTo(_index),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : PalcoDayPager._duration,
            curve: ClassLook.curve,
            height: widget.heightOf(widget.selected),
            clipBehavior: Clip.hardEdge,
            decoration: const BoxDecoration(),
            // As páginas têm a própria largura dentro do deslocamento: as de
            // fora da tela recebem toque quando chegam à vista.
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              maxHeight: double.infinity,
              child: AnimatedBuilder(
                animation: _page,
                child: _pages(width),
                builder: (context, pages) => Transform.translate(
                  offset: Offset(
                    -_offsetAt(_page.value, step: step, end: end),
                    0,
                  ),
                  child: pages,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Páginas → pontos. Só o trecho até o último dia é mais curto.
  double _offsetAt(double page, {required double step, required double end}) {
    final before = _last - 1.0;
    if (_last == 0 || page <= before) return page * step;
    return before * step + (page - before) * (end - before * step);
  }

  Widget _pages(double width) => Padding(
        padding: EdgeInsets.only(left: widget.margins.left + ClassLook.gutter),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, day) in widget.days.indexed) ...[
              if (i > 0) const SizedBox(width: PalcoDayPager.gap),
              SizedBox(width: width, child: _dayPage(day)),
            ],
          ],
        ),
      );

  Widget _dayPage(int day) {
    final on = day == widget.selected;
    final page = widget.pageBuilder(context, day);
    return GestureDetector(
      key: ValueKey(day),
      behavior: on ? null : HitTestBehavior.opaque,
      excludeFromSemantics: true,
      // O dia que só espia não escolhe turma: vem para a frente.
      onTap: on ? null : () => widget.onChanged(day),
      child: IgnorePointer(
        ignoring: !on,
        child: ExcludeSemantics(
          excluding: !on,
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: widget.labelOf(day),
            child: page,
          ),
        ),
      ),
    );
  }
}
