import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'peladas_glass.dart';

enum PeladasPinnedSlot { summary, list, filter }

/// Resumo, filtro e lista empilhados dentro de uma rolagem, com o filtro
/// grudando em [pinTop] (pontos abaixo do topo da área que rola) sobre uma
/// barra de vidro.
///
/// É um render object, e não um `AnimatedBuilder`, para a rolagem só repintar:
/// nada é reconstruído nem medido de novo a cada quadro. E mora dentro da
/// lista, e não como sliver, para servir igual na página de Peladas e na aba
/// do Histórico, que a embute num `ListView`.
class PeladasPinnedLayout
    extends SlottedMultiChildRenderObjectWidget<PeladasPinnedSlot, RenderBox> {
  const PeladasPinnedLayout({
    super.key,
    required this.position,
    required this.summary,
    required this.filter,
    required this.list,
    required this.pinTop,
    required this.trailing,
    required this.glass,
    required this.glassLine,
    this.glassFrom,
  });

  /// `null` fora de uma rolagem: o filtro fica no lugar dele.
  final ScrollPosition? position;
  final Widget summary;
  final Widget filter;
  final Widget list;
  final double pinTop;

  /// Folga que quem embute deixa abaixo deste bloco. Com poucas peladas a lista
  /// ganha altura até a tela poder rolar o filtro ao topo: a barra não foge do
  /// dedo ao trocar de arena.
  final double trailing;

  final Color glass;
  final Color glassLine;

  /// Rolagem em que o vidro começa a acender. `null` acende só quando o filtro
  /// chega (na aba do Histórico não há barra para ele encontrar).
  final double? glassFrom;

  @override
  Iterable<PeladasPinnedSlot> get slots => PeladasPinnedSlot.values;

  @override
  Widget? childForSlot(PeladasPinnedSlot slot) => switch (slot) {
        PeladasPinnedSlot.summary => summary,
        PeladasPinnedSlot.list => list,
        PeladasPinnedSlot.filter => filter,
      };

  @override
  RenderPeladasPinnedLayout createRenderObject(BuildContext context) =>
      RenderPeladasPinnedLayout(
        position: position,
        pinTop: pinTop,
        trailing: trailing,
        glass: glass,
        glassLine: glassLine,
        glassFrom: glassFrom,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPeladasPinnedLayout renderObject,
  ) {
    renderObject
      ..position = position
      ..pinTop = pinTop
      ..trailing = trailing
      ..glass = glass
      ..glassLine = glassLine
      ..glassFrom = glassFrom;
  }
}

class RenderPeladasPinnedLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<PeladasPinnedSlot, RenderBox> {
  RenderPeladasPinnedLayout({
    required ScrollPosition? position,
    required double pinTop,
    required double trailing,
    required Color glass,
    required Color glassLine,
    required double? glassFrom,
  })  : _position = position,
        _pinTop = pinTop,
        _trailing = trailing,
        _glass = glass,
        _glassLine = glassLine,
        _glassFrom = glassFrom;

  /// O vidro passa um pouco do filtro.
  static const double glassOverhang = 4;

  ScrollPosition? _position;
  set position(ScrollPosition? value) {
    if (_position == value) return;
    if (attached) _position?.removeListener(_scrolled);
    _position = value;
    if (attached) _position?.addListener(_scrolled);
    _scrolled();
  }

  double _pinTop;
  set pinTop(double value) {
    if (_pinTop == value) return;
    _pinTop = value;
    markNeedsLayout();
  }

  double _trailing;
  set trailing(double value) {
    if (_trailing == value) return;
    _trailing = value;
    markNeedsLayout();
  }

  Color _glass;
  set glass(Color value) {
    if (_glass == value) return;
    _glass = value;
    markNeedsPaint();
  }

  Color _glassLine;
  set glassLine(Color value) {
    if (_glassLine == value) return;
    _glassLine = value;
    markNeedsPaint();
  }

  double? _glassFrom;
  set glassFrom(double? value) {
    if (_glassFrom == value) return;
    _glassFrom = value;
    markNeedsPaint();
  }

  RenderBox get _summary => childForSlot(PeladasPinnedSlot.summary)!;
  RenderBox get _list => childForSlot(PeladasPinnedSlot.list)!;
  RenderBox get _filter => childForSlot(PeladasPinnedSlot.filter)!;

  @override
  Iterable<RenderBox> get children =>
      // O framework lê isto ainda sem os filhos montados.
      PeladasPinnedSlot.values.map(childForSlot).nonNulls;

  /// Onde o filtro fica, a partir do alto deste bloco.
  double get filterTop => _summary.size.height;

  void _scrolled() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(_scrolled);
  }

  @override
  void detach() {
    _position?.removeListener(_scrolled);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    for (final child in children) {
      child.layout(inner, parentUsesSize: true);
    }
    _offsetOf(_summary, 0);
    _offsetOf(_filter, _summary.size.height);
    _offsetOf(_list, _summary.size.height + _filter.size.height);
    size = constraints.constrain(
      Size(
        constraints.maxWidth,
        _summary.size.height +
            _filter.size.height +
            math.max(_minListHeight, _list.size.height),
      ),
    );
  }

  /// A lista (`ListView`) mede a si mesma antes dos filhos: aqui a altura da
  /// área que rola já é a deste quadro.
  double get _minListHeight {
    final position = _position;
    if (position == null || !position.hasViewportDimension) return 0;
    return math.max(
      0,
      position.viewportDimension - _pinTop - _filter.size.height - _trailing,
    );
  }

  /// Até onde o filtro cobre a área que rola, depois de encostar.
  double get pinnedBottom => _pinTop + _filter.size.height + glassOverhang;

  /// Rolagem em que o filtro encosta no lugar dele.
  double? get pinnedPixels {
    final position = _position;
    if (position == null || !position.hasPixels) return null;
    return position.pixels + _gap(_inViewport);
  }

  void _offsetOf(RenderBox child, double y) =>
      (child.parentData! as BoxParentData).offset = Offset(0, y);

  /// O alto deste bloco na área que rola.
  Offset get _inViewport {
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport == null || _position == null) return Offset(0, _pinTop);
    return localToGlobal(Offset.zero, ancestor: viewport as RenderObject);
  }

  /// Quanto falta para o filtro encostar; negativo depois que passou.
  double _gap(Offset at) => at.dy + filterTop - _pinTop;

  double _shift(Offset at) => math.max(0, -_gap(at));

  double _glassStrength(Offset at) {
    final position = _position;
    if (position == null || !position.hasPixels) return 0;
    final from = _glassFrom;
    final travelled =
        from == null ? _filter.size.height - _gap(at) : position.pixels - from;
    return PeladasGlass.strengthAfter(travelled);
  }

  /// O vidro, nas coordenadas deste bloco: do alto da área até o filtro, e
  /// desce para recebê-lo na mesma medida em que ele chega.
  Rect _glassRect(Offset at) {
    final height = _pinTop +
        glassOverhang +
        (_filter.size.height - _gap(at)).clamp(0.0, _filter.size.height);
    return Rect.fromLTWH(0, -at.dy, size.width, height);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void paintChild(RenderBox child, [double shift = 0]) => context.paintChild(
          child,
          offset +
              (child.parentData! as BoxParentData).offset +
              Offset(0, shift),
        );

    paintChild(_summary);
    paintChild(_list);

    final at = _inViewport;
    final strength = _glassStrength(at);
    if (strength > 0) {
      context.pushClipRect(needsCompositing, offset, _glassRect(at), (
        inner,
        origin,
      ) {
        inner.pushLayer(
          BackdropFilterLayer(filter: PeladasGlass.blur(strength)),
          (inner, origin) => PeladasGlass.paint(
            inner.canvas,
            _glassRect(at).shift(origin),
            strength,
            fill: _glass,
            line: _glassLine,
          ),
          origin,
        );
      });
    }
    paintChild(_filter, _shift(at));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = (child.parentData! as BoxParentData).offset;
    final shift = child == _filter ? _shift(_inViewport) : 0.0;
    transform.translateByDouble(at.dx, at.dy + shift, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    bool hit(RenderBox child, [double shift = 0]) => result.addWithPaintOffset(
          offset:
              (child.parentData! as BoxParentData).offset + Offset(0, shift),
          position: position,
          hitTest: (result, at) => child.hitTest(result, position: at),
        );

    final at = _inViewport;
    if (hit(_filter, _shift(at))) return true;
    // Aceso, o vidro segura o toque: a linha que passa por baixo dele não pode
    // abrir sem querer.
    if (_glassStrength(at) > 0.5 && _glassRect(at).contains(position)) {
      return true;
    }
    return hit(_list) || hit(_summary);
  }
}
