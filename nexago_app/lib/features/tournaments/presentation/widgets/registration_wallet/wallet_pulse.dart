import 'package:flutter/material.dart';

/// Uma volta que se repete, entregue de 0 a 1. Parada em [rest] para quem
/// pediu menos movimento.
class WalletPulse extends StatefulWidget {
  const WalletPulse({
    super.key,
    required this.duration,
    required this.builder,
    this.rest = 0,
  });

  final Duration duration;
  final Widget Function(BuildContext context, double t) builder;
  final double rest;

  @override
  State<WalletPulse> createState() => _WalletPulseState();
}

class _WalletPulseState extends State<WalletPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.rest,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop
        ..stop()
        ..value = widget.rest;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _loop,
    builder: (context, _) => widget.builder(context, _loop.value),
  );
}
