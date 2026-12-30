import 'package:flutter/material.dart';

/// A janela que rola entre o cabeçalho e o pé.
///
/// O que rola some antes do pé e, com a tela rolada, antes do cabeçalho. Nas
/// outras bordas nada é cortado: a luz e o disco puxado saem da vaga.
class WaitingRingWindow extends StatefulWidget {
  const WaitingRingWindow({super.key, required this.child, this.controller});

  final Widget child;

  /// Para quem precisa levar a janela de volta ao topo.
  final ScrollController? controller;

  /// O respiro no fim do conteúdo, do tamanho do esmaecer: com a tela rolada
  /// até o fim nada fica apagado.
  static const double fade = 16;

  @override
  State<WaitingRingWindow> createState() => _WaitingRingWindowState();
}

class _WaitingRingWindowState extends State<WaitingRingWindow> {
  final _own = ScrollController();
  ScrollController get _scroll => widget.controller ?? _own;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  double get _scrolled => _scroll.hasClients && _scroll.position.hasPixels
      ? _scroll.offset.clamp(0.0, WaitingRingWindow.fade)
      : 0;

  @override
  Widget build(BuildContext context) => ClipRect(
    clipper: _Edges(scroll: _scroll, scrolled: () => _scrolled),
    child: ListenableBuilder(
      listenable: _scroll,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: _mask,
        child: child,
      ),
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: WaitingRingWindow.fade),
        clipBehavior: Clip.none,
        child: widget.child,
      ),
    ),
  );

  Shader _mask(Rect bounds) {
    final edge = bounds.height <= 0
        ? 0.0
        : (WaitingRingWindow.fade / bounds.height).clamp(0.0, 0.5);
    final above = 1 - _scrolled / WaitingRingWindow.fade;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, edge, 1 - edge, 1],
      colors: [
        Colors.white.withValues(alpha: above),
        Colors.white,
        Colors.white,
        Colors.transparent,
      ],
    ).createShader(bounds);
  }
}

class _Edges extends CustomClipper<Rect> {
  const _Edges({required this.scroll, required this.scrolled})
    : super(reclip: scroll);

  final ScrollController scroll;
  final double Function() scrolled;

  /// Longe o bastante para não cortar a luz da vaga.
  static const double _far = 400;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -_far,
    scrolled() > 0 ? 0 : -_far,
    size.width + _far,
    size.height,
  );

  @override
  bool shouldReclip(_Edges old) => old.scroll != scroll;
}
