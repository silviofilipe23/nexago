import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Gestos do palco, que flutua FORA da rolagem.
///
/// Dentro dela o palco ficaria sem resposta ao toque enquanto a lista desliza
/// (o `Scrollable` ignora os filhos durante a inércia). Aqui o arrasto vertical
/// é repassado à rolagem e o horizontal vira troca de categoria; a arena de
/// gestos decide o eixo, e o toque simples segue para os degraus.
class PodiumStageGestures extends StatefulWidget {
  const PodiumStageGestures({
    super.key,
    required this.controller,
    required this.onSwipe,
    required this.child,
  });

  /// Rolagem que recebe o arrasto vertical.
  final ScrollController controller;

  /// 1 = próxima categoria (dedo para a esquerda), -1 = anterior.
  final ValueChanged<int> onSwipe;
  final Widget child;

  @override
  State<PodiumStageGestures> createState() => _PodiumStageGesturesState();
}

class _PodiumStageGesturesState extends State<PodiumStageGestures> {
  /// Deslize mais curto que isto não troca de categoria.
  static const double _swipeDistance = 56;

  /// Quanto o deslize precisa ser mais horizontal do que vertical.
  static const double _horizontalBias = 1.5;

  ScrollHoldController? _hold;
  Drag? _drag;
  Offset? _swipeOrigin;
  Offset _swipeTravel = Offset.zero;

  /// Nulo quando o conteúdo cabe na tela: não há o que rolar.
  ScrollPosition? get _scrollable {
    if (!widget.controller.hasClients) return null;
    final position = widget.controller.position;
    return position.physics.shouldAcceptUserOffset(position) ? position : null;
  }

  void _onScrollDown(DragDownDetails details) =>
      _hold = _scrollable?.hold(() => _hold = null);

  void _onScrollStart(DragStartDetails details) =>
      _drag = _scrollable?.drag(details, () => _drag = null);

  void _onScrollCancel() {
    _hold?.cancel();
    _drag?.cancel();
  }

  void _onSwipeDown(DragDownDetails details) {
    _swipeOrigin = details.globalPosition;
    _swipeTravel = Offset.zero;
  }

  void _onSwipeUpdate(DragUpdateDetails details) {
    final origin = _swipeOrigin;
    if (origin != null) _swipeTravel = details.globalPosition - origin;
  }

  void _onSwipeEnd(DragEndDetails details) {
    final travel = _swipeTravel;
    _swipeOrigin = null;
    if (travel.dx.abs() < _swipeDistance ||
        travel.dx.abs() < travel.dy.abs() * _horizontalBias) {
      return;
    }
    widget.onSwipe(travel.dx < 0 ? 1 : -1);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Leitor de tela rola pela lista e troca de categoria pelo trilho.
      excludeFromSemantics: true,
      onVerticalDragDown: _onScrollDown,
      onVerticalDragStart: _onScrollStart,
      onVerticalDragUpdate: (details) => _drag?.update(details),
      onVerticalDragEnd: (details) => _drag?.end(details),
      onVerticalDragCancel: _onScrollCancel,
      onHorizontalDragDown: _onSwipeDown,
      onHorizontalDragUpdate: _onSwipeUpdate,
      onHorizontalDragEnd: _onSwipeEnd,
      child: widget.child,
    );
  }
}
