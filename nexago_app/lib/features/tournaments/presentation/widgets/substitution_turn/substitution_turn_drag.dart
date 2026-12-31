import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'substitution_turn_look.dart';
import 'substitution_turn_motion.dart';

/// Gira a peça com o dedo em volta do eixo. Soltar volta.
class SubstitutionTurnDrag extends StatefulWidget {
  const SubstitutionTurnDrag({
    super.key,
    required this.motion,
    required this.isEnabled,
    required this.canScroll,
    required this.child,
  });

  final SubstitutionTurnMotion motion;
  final bool isEnabled;

  /// Com a tela rolando, só o arraste para o lado gira a peça: o vertical é
  /// da rolagem.
  final bool canScroll;
  final Widget child;

  @override
  State<SubstitutionTurnDrag> createState() => _SubstitutionTurnDragState();
}

class _SubstitutionTurnDragState extends State<SubstitutionTurnDrag> {
  double _last = 0;

  /// A peça responde antes do arraste comum: 8 px em vez de 36.
  static const _slop = DeviceGestureSettings(touchSlop: 4);

  double _angleOf(Offset finger) =>
      (finger - SubstitutionTurnPlan.axis).direction * 180 / math.pi;

  void _start(DragStartDetails details) {
    _last = _angleOf(details.localPosition);
    widget.motion.grab();
  }

  void _update(DragUpdateDetails details) {
    final angle = _angleOf(details.localPosition);
    var turned = angle - _last;
    if (turned > 180) turned -= 360;
    if (turned < -180) turned += 360;
    _last = angle;
    widget.motion.drag(turned);
  }

  void _attach(DragGestureRecognizer drag) => drag
    ..onStart = _start
    ..onUpdate = _update
    ..onEnd = ((_) => widget.motion.release())
    ..onCancel = widget.motion.endDrag;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    // O leitor de tela faz a prévia pelo eixo.
    excludeFromSemantics: true,
    gestures: {
      if (widget.isEnabled && widget.canScroll)
        HorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalDragGestureRecognizer
            >(HorizontalDragGestureRecognizer.new, _attach),
      if (widget.isEnabled && !widget.canScroll)
        PanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
              PanGestureRecognizer.new,
              (drag) => _attach(drag..gestureSettings = _slop),
            ),
    },
    child: widget.child,
  );
}
