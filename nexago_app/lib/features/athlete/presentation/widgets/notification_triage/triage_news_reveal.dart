import 'package:flutter/material.dart';

/// Abre e fecha um pedaço da tela no lugar: tamanho e opacidade juntos.
///
/// Fechado de todo, o filho nem existe; fechando, não recebe toque nem fala
/// com o leitor de tela.
class TriageNewsReveal extends StatefulWidget {
  const TriageNewsReveal({
    super.key,
    required this.isVisible,
    required this.child,
    this.entersAnimated = false,
    this.axis = Axis.vertical,
  });

  static const Duration duration = Duration(milliseconds: 340);

  final bool isVisible;

  /// Nasce fechado e abre; senão já nasce no estado de [isVisible].
  final bool entersAnimated;
  final Axis axis;
  final Widget child;

  @override
  State<TriageNewsReveal> createState() => _TriageNewsRevealState();
}

class _TriageNewsRevealState extends State<TriageNewsReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: TriageNewsReveal.duration,
    value: widget.isVisible && !widget.entersAnimated ? 1 : 0,
  );
  late final Animation<double> _size = CurvedAnimation(
    parent: _controller,
    curve: const Cubic(0.2, 0.9, 0.25, 1),
    reverseCurve: const Cubic(0.2, 0.9, 0.25, 1).flipped,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.3, 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : TriageNewsReveal.duration;
    _follow();
  }

  @override
  void didUpdateWidget(TriageNewsReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) _follow();
  }

  void _follow() {
    if (widget.isVisible) {
      if (_controller.value < 1) _controller.forward();
    } else if (_controller.value > 0) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      if (_controller.isDismissed) return const SizedBox.shrink();
      final isVertical = widget.axis == Axis.vertical;
      return ClipRect(
        // Aberto de todo não corta a sombra do filho.
        clipBehavior: _controller.isCompleted ? Clip.none : Clip.hardEdge,
        child: Align(
          alignment: AlignmentDirectional.topStart,
          heightFactor: isVertical ? _size.value : 1,
          widthFactor: isVertical ? null : _size.value,
          child: Opacity(
            opacity: _opacity.value,
            child: IgnorePointer(
              ignoring: !widget.isVisible,
              child: ExcludeSemantics(
                excluding: !widget.isVisible,
                child: child,
              ),
            ),
          ),
        ),
      );
    },
  );
}
