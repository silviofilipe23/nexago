import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'onboarding_credential_controller.dart';

/// Onde a mão pega a credencial. Para o leitor de tela é a imagem dela,
/// descrita; puxar tem o mesmo efeito do botão da tela.
class OnboardingCredentialHandle extends StatelessWidget {
  const OnboardingCredentialHandle({
    super.key,
    required this.controller,
    required this.semanticLabel,
    required this.onDragged,
    required this.onRelease,
  });

  final OnboardingCredentialController controller;
  final String semanticLabel;
  final VoidCallback onDragged;

  /// [cancelled]: o sistema tomou o gesto.
  final void Function({required bool cancelled}) onRelease;

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: semanticLabel,
        child: LayoutBuilder(
          builder: (context, constraints) => _Grip(
            controller: controller,
            size: constraints.biggest,
            onDragged: onDragged,
            onRelease: onRelease,
          ),
        ),
      );
}

class _Grip extends StatefulWidget {
  const _Grip({
    required this.controller,
    required this.size,
    required this.onDragged,
    required this.onRelease,
  });

  final OnboardingCredentialController controller;
  final Size size;
  final VoidCallback onDragged;
  final void Function({required bool cancelled}) onRelease;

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

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: (details) {
          _from = details.localPosition;
          widget.controller.apply((motion) => motion.grab());
        },
        onPanUpdate: (details) => _drag(details.localPosition),
        onPanEnd: (_) => widget.onRelease(cancelled: false),
        onPanCancel: () => widget.onRelease(cancelled: true),
      );
}
