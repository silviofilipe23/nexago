import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'credential_motion_controller.dart';

/// Onde a mão pega uma credencial pendurada. Para o leitor de tela é a imagem
/// dela, descrita por [semanticLabel]; todo gesto daqui tem um botão que faz o
/// mesmo.
class CredentialGrip extends StatelessWidget {
  const CredentialGrip({
    super.key,
    required this.controller,
    required this.onDragged,
    required this.onRelease,
    this.semanticLabel,
    this.isEnabled = true,
    this.child,
  });

  final CredentialMotionController controller;
  final String? semanticLabel;
  final bool isEnabled;

  /// O que dá para tocar na própria peça.
  final Widget? child;
  final VoidCallback onDragged;

  /// [cancelled]: o sistema tomou o gesto.
  final void Function({required bool cancelled}) onRelease;

  @override
  Widget build(BuildContext context) {
    final grip = LayoutBuilder(
      builder: (context, constraints) => _Grip(
        controller: controller,
        size: constraints.biggest,
        onDragged: onDragged,
        onRelease: onRelease,
        isEnabled: isEnabled,
        child: child,
      ),
    );
    final label = semanticLabel;
    if (label == null) return grip;
    return Semantics(image: true, label: label, child: grip);
  }
}

class _Grip extends StatefulWidget {
  const _Grip({
    required this.controller,
    required this.size,
    required this.onDragged,
    required this.onRelease,
    required this.isEnabled,
    required this.child,
  });

  final CredentialMotionController controller;
  final Size size;
  final VoidCallback onDragged;
  final void Function({required bool cancelled}) onRelease;
  final bool isEnabled;
  final Widget? child;

  @override
  State<_Grip> createState() => _GripState();
}

class _GripState extends State<_Grip> {
  Offset _from = Offset.zero;

  void _drag(Offset at) {
    final moved = at - _from;
    final light = at - widget.size.center(Offset.zero);
    widget.controller.apply(
      (motion) => motion.drag(
        moved.dx,
        moved.dy,
        lightX: light.dx,
        lightY: light.dy,
      ),
    );
    widget.onDragged();
  }

  void _grab(DragStartDetails details) {
    _from = details.localPosition;
    widget.controller.apply((motion) => motion.grab());
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.isEnabled;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: isEnabled ? _grab : null,
      onPanUpdate:
          isEnabled ? (details) => _drag(details.localPosition) : null,
      onPanEnd: isEnabled ? (_) => widget.onRelease(cancelled: false) : null,
      onPanCancel: isEnabled ? () => widget.onRelease(cancelled: true) : null,
      child: widget.child,
    );
  }
}
