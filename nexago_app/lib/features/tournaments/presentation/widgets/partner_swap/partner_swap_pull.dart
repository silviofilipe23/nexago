import 'package:flutter/material.dart';

import '../registration_spot/spot_look.dart';
import 'partner_swap_look.dart';

/// Uma peça que se puxa para fora do lugar. O arrasto é de lado: para cima e
/// para baixo é a tela que rola. Quem não arrasta tem sempre um botão.
class PartnerSwapPull extends StatefulWidget {
  const PartnerSwapPull({
    super.key,
    required this.onPulled,
    required this.child,
  });

  /// `null` com a peça presa.
  final VoidCallback? onPulled;
  final Widget child;

  @override
  State<PartnerSwapPull> createState() => _PartnerSwapPullState();
}

class _PartnerSwapPullState extends State<PartnerSwapPull> {
  double _dx = 0;
  bool _isHeld = false;

  void _drop() {
    final isOut = _dx.abs() > PartnerSwapLook.pull;
    setState(() {
      _dx = 0;
      _isHeld = false;
    });
    if (isOut) widget.onPulled?.call();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onHorizontalDragUpdate: widget.onPulled == null
        ? null
        : (drag) => setState(() {
            _dx += drag.delta.dx;
            _isHeld = true;
          }),
    onHorizontalDragEnd: widget.onPulled == null ? null : (_) => _drop(),
    onHorizontalDragCancel: widget.onPulled == null
        ? null
        : () => setState(() {
            _dx = 0;
            _isHeld = false;
          }),
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: _dx),
      duration: _isHeld
          ? Duration.zero
          : SpotLook.motion(context, PartnerSwapLook.move),
      curve: PartnerSwapLook.spring,
      builder: (_, dx, child) =>
          Transform.translate(offset: Offset(dx, 0), child: child),
      child: widget.child,
    ),
  );
}
