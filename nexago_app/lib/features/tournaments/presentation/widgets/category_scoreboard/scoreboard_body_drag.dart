import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Repassa o arraste vertical à rolagem da folha.
///
/// O palco, a cabeça da folha e o pé da tela ficam FORA da rolagem: dentro
/// dela não responderiam ao toque enquanto a lista desliza (o `Scrollable`
/// ignora os filhos durante a inércia). O arraste horizontal e o toque
/// simples seguem para quem está em [child].
class ScoreboardVerticalDrag extends StatefulWidget {
  const ScoreboardVerticalDrag({
    super.key,
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  @override
  State<ScoreboardVerticalDrag> createState() => _ScoreboardVerticalDragState();
}

class _ScoreboardVerticalDragState extends State<ScoreboardVerticalDrag> {
  ScrollHoldController? _hold;
  Drag? _drag;

  ScrollPosition? get _position =>
      widget.controller.hasClients ? widget.controller.position : null;

  void _onCancel() {
    _hold?.cancel();
    _drag?.cancel();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // O leitor de tela rola pela própria lista.
    excludeFromSemantics: true,
    onVerticalDragDown: (_) => _hold = _position?.hold(() => _hold = null),
    onVerticalDragStart: (details) =>
        _drag = _position?.drag(details, () => _drag = null),
    onVerticalDragUpdate: (details) => _drag?.update(details),
    onVerticalDragEnd: (details) => _drag?.end(details),
    onVerticalDragCancel: _onCancel,
    child: widget.child,
  );
}
