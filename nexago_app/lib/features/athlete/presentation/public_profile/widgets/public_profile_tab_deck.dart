import 'package:flutter/material.dart';

import 'public_profile_tab_bar.dart';

/// O conteúdo da aba, que troca com o dedo: acompanha o deslize lateral, volta
/// se ele foi curto e entra pelo lado quando a aba muda.
///
/// Uma aba montada por vez: todas dividem a mesma rolagem, que é a da folha.
class PublicProfileTabDeck extends StatefulWidget {
  const PublicProfileTabDeck({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
    required this.child,
  });

  /// As abas que existem, na ordem do controle segmentado.
  final List<PublicProfileTab> tabs;
  final PublicProfileTab selected;
  final ValueChanged<PublicProfileTab> onSelect;
  final Widget child;

  @override
  State<PublicProfileTabDeck> createState() => _PublicProfileTabDeckState();
}

class _PublicProfileTabDeckState extends State<PublicProfileTabDeck>
    with SingleTickerProviderStateMixin {
  /// Deslize que troca de aba, em pontos já com a resistência aplicada.
  static const double _switchDistance = 56;
  static const double _switchVelocity = 600;

  /// Quanto o conteúdo segue o dedo; na ponta, sem aba para onde ir, menos.
  static const double _follow = 0.7;
  static const double _edgeFollow = 0.18;
  static const double _entrance = 44;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  late final Animation<double> _eased = CurvedAnimation(
    parent: _settle,
    curve: const Cubic(0.16, 1, 0.3, 1),
  );

  /// De onde o conteúdo volta para o lugar.
  double _from = 0;
  bool _isEntering = false;
  double _travel = 0;

  @override
  void didUpdateWidget(PublicProfileTabDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    _travel = 0;
    _run(
      from: widget.selected.index > oldWidget.selected.index
          ? _entrance
          : -_entrance,
      entering: true,
    );
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _run({required double from, required bool entering}) {
    _from = from;
    _isEntering = entering;
    if (MediaQuery.disableAnimationsOf(context)) {
      _settle.value = 1;
    } else {
      _settle.forward(from: 0);
    }
  }

  PublicProfileTab? _neighbor(double travel) {
    final tabs = widget.tabs;
    final index = tabs.indexOf(widget.selected) + (travel < 0 ? 1 : -1);
    return index < 0 || index >= tabs.length ? null : tabs[index];
  }

  double get _shift =>
      _travel * (_neighbor(_travel) == null ? _edgeFollow : _follow);

  void _onUpdate(DragUpdateDetails details) =>
      setState(() => _travel += details.delta.dx);

  void _onEnd(double velocity) {
    final shift = _shift;
    final next = _neighbor(_travel);
    final flung =
        velocity.abs() > _switchVelocity && velocity.sign == _travel.sign;
    setState(() => _travel = 0);
    if (next != null && (shift.abs() > _switchDistance || flung)) {
      widget.onSelect(next);
      return;
    }
    if (shift != 0) _run(from: shift, entering: false);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // O leitor de tela troca de aba pelo controle segmentado.
    excludeFromSemantics: true,
    onHorizontalDragUpdate: _onUpdate,
    onHorizontalDragEnd: (details) => _onEnd(details.primaryVelocity ?? 0),
    onHorizontalDragCancel: () => _onEnd(0),
    child: AnimatedBuilder(
      animation: _eased,
      builder: (_, child) => Transform.translate(
        offset: Offset(_shift + _from * (1 - _eased.value), 0),
        child: Opacity(opacity: _isEntering ? _eased.value : 1, child: child),
      ),
      child: widget.child,
    ),
  );
}
