import 'package:flutter/material.dart';

import '../not_going/not_going_motion.dart';

/// Rola quando não cabe, sumindo nas bordas em vez de cortar reto.
class MakeupScroll extends StatefulWidget {
  const MakeupScroll({super.key, required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  State<MakeupScroll> createState() => _MakeupScrollState();
}

class _MakeupScrollState extends State<MakeupScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotGoingEdgeFade(
    controller: _controller,
    child: SingleChildScrollView(
      controller: _controller,
      padding: widget.padding,
      child: widget.child,
    ),
  );
}
