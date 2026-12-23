import 'package:flutter/material.dart';

/// Faz o [child] pulsar enquanto [active], a não ser que o aparelho peça menos
/// movimento.
class SeasonPulse extends StatefulWidget {
  const SeasonPulse({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<SeasonPulse> createState() => _SeasonPulseState();
}

class _SeasonPulseState extends State<SeasonPulse>
    with SingleTickerProviderStateMixin {
  static const _halfPulse = Duration(milliseconds: 700);
  static const _dimmest = 0.35;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _halfPulse,
  );
  late final Animation<double> _opacity = Tween<double>(
    begin: 1,
    end: _dimmest,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SeasonPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _sync();
  }

  void _sync() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context)) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
      return;
    }
    _controller
      ..stop()
      ..value = 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacity, child: widget.child);
}
