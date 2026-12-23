import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Entrada única de uma peça do palco. Refaz quando a `key` muda (troca de
/// categoria); com "reduzir movimento" a peça já nasce no lugar.
class PodiumEntrance extends StatefulWidget {
  const PodiumEntrance({
    super.key,
    required this.duration,
    required this.builder,
    required this.child,
    this.delay = Duration.zero,
    this.curve = Curves.easeOut,
  });

  final Duration delay;
  final Duration duration;
  final Curve curve;

  /// Recebe o avanço: 0 = fora de cena, 1 = no lugar.
  final Widget Function(double value, Widget child) builder;
  final Widget child;

  @override
  State<PodiumEntrance> createState() => _PodiumEntranceState();
}

class _PodiumEntranceState extends State<PodiumEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );
  late final Animation<double> _progress = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      widget.delay.inMicroseconds /
          (widget.delay + widget.duration).inMicroseconds,
      1,
      curve: widget.curve,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.isDismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _progress,
    child: widget.child,
    builder: (_, child) => widget.builder(_progress.value, child!),
  );
}

/// Toque de bloco: afunda alguns pontos enquanto pressionado, como tecla. Com
/// "reduzir movimento", só apaga um pouco.
class PodiumPressable extends StatefulWidget {
  const PodiumPressable({
    super.key,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.selected,
    this.order,
  });

  final String semanticLabel;

  /// Nulo: a peça é lida, mas não é botão.
  final VoidCallback? onTap;
  final bool? selected;

  /// Ordem de leitura entre as irmãs (o 1º é lido antes do 2º).
  final double? order;
  final Widget child;

  @override
  State<PodiumPressable> createState() => _PodiumPressableState();
}

class _PodiumPressableState extends State<PodiumPressable> {
  static const _sink = 5.0;
  static const _reducedOpacity = 0.7;
  static const _duration = Duration(milliseconds: 120);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final order = widget.order;
    return Semantics(
      container: true,
      button: onTap != null,
      selected: widget.selected,
      label: widget.semanticLabel,
      sortKey: order == null ? null : OrdinalSortKey(order),
      onTap: onTap,
      excludeSemantics: true,
      child: onTap == null
          ? widget.child
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              child: _feedback(context),
            ),
    );
  }

  Widget _feedback(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Opacity(
        opacity: _pressed ? _reducedOpacity : 1,
        child: widget.child,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _pressed ? _sink : 0),
      duration: _duration,
      curve: Curves.easeOut,
      child: widget.child,
      builder: (_, dy, child) =>
          Transform.translate(offset: Offset(0, dy), child: child),
    );
  }
}
