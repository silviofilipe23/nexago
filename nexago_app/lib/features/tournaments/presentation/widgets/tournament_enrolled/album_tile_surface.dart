import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'album_palette.dart';
import 'album_tile_motion.dart';

/// O fundo arredondado de um bloco. Dentro da grade, é ele quem desliza e
/// cresce do lugar antigo ao novo ([AlbumTileMotion]).
class AlbumTileSurface extends SingleChildRenderObjectWidget {
  const AlbumTileSurface({
    super.key,
    required this.color,
    required this.radius,
    required super.child,
  });

  /// Respiro na cor da tela em volta do bloco em movimento: dois que se cruzam
  /// continuam sendo dois.
  static const double movingGap = 4;

  /// Nula na vaga: só o contorno tracejado, sem fundo e sem corte.
  final Color? color;
  final double radius;

  @override
  RenderAlbumTileSurface createRenderObject(BuildContext context) {
    final scope = AlbumTileMotionScope.maybeOf(context);
    return RenderAlbumTileSurface(
      motion: scope?.motion,
      id: scope?.id ?? '',
      order: scope?.order ?? 0,
      column: scope?.column ?? 0,
      color: color,
      gapColor: AlbumPalette.of(context).canvas,
      radius: radius,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderAlbumTileSurface renderObject,
  ) {
    final scope = AlbumTileMotionScope.maybeOf(context);
    renderObject
      ..bind(scope?.motion, scope?.id ?? '')
      ..order = scope?.order ?? 0
      ..column = scope?.column ?? 0
      ..color = color
      ..gapColor = AlbumPalette.of(context).canvas
      ..radius = radius;
  }
}

class RenderAlbumTileSurface extends RenderProxyBox {
  RenderAlbumTileSurface({
    required AlbumTileMotion? motion,
    required String id,
    required this.order,
    required this.column,
    required this.gapColor,
    required Color? color,
    required double radius,
  }) : _motion = motion,
       _id = id,
       _color = color,
       _radius = radius;

  int order;
  int column;

  /// Só aparece com o bloco em movimento, que já repinta a cada quadro.
  Color gapColor;

  AlbumTileMotion? _motion;

  String get id => _id;
  String _id;

  void bind(AlbumTileMotion? motion, String id) {
    if (motion == _motion && id == _id) return;
    _leave();
    _motion = motion;
    _id = id;
    _join();
  }

  Color? _color;
  set color(Color? value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  double _radius;
  set radius(double value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  final LayerHandle<ClipRRectLayer> _clipLayer = LayerHandle<ClipRRectLayer>();

  void _join() {
    if (!attached) return;
    _motion?.attach(this);
    _motion?.ticks.addListener(markNeedsPaint);
  }

  void _leave() {
    if (!attached) return;
    _motion?.detach(this);
    _motion?.ticks.removeListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    super.dispose();
  }

  /// Onde o layout pôs o bloco.
  AlbumTileFrame get restingFrame => AlbumTileFrame(
    origin: MatrixUtils.transformPoint(
      getTransformTo(RenderAbstractViewport.maybeOf(this)),
      Offset.zero,
    ),
    size: size,
    color: _color,
    radius: _radius,
  );

  /// Onde o bloco aparece neste instante, no meio de uma animação ou parado.
  AlbumTileFrame get currentFrame {
    final resting = restingFrame;
    final motion = _motion;
    final start = motion?.startOf(this);
    if (motion == null || start == null) return resting;
    return _between(start, resting, motion.progress);
  }

  static AlbumTileFrame _between(
    AlbumTileStart start,
    AlbumTileFrame end,
    double progress,
  ) => AlbumTileFrame.lerp(
    AlbumTileFrame(
      origin: end.origin + start.shift,
      size: start.size,
      color: start.color,
      radius: start.radius,
    ),
    end,
    progress,
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    final motion = _motion;
    final start = motion?.startOf(this);
    final resting = AlbumTileFrame(
      origin: offset,
      size: size,
      color: _color,
      radius: _radius,
    );
    if (motion == null || start == null) {
      _clipLayer.layer = null;
      _paintFill(context, resting);
      super.paint(context, offset);
      return;
    }
    _paintMoving(context, _between(start, resting, motion.progress));
  }

  void _paintMoving(PaintingContext context, AlbumTileFrame frame) {
    if (_color == null) {
      _clipLayer.layer = null;
      super.paint(context, frame.origin);
      return;
    }
    _paintGap(context, frame);
    _paintFill(context, frame);
    // Crescendo, o conteúdo se revela a partir do canto; encolhendo, ele já
    // está pequeno e fica no meio do fundo que ainda fecha.
    final spare = frame.size.width - size.width;
    final inset = Offset(spare > 0 ? spare / 2 : 0, 0);
    _clipLayer.layer = context.pushClipRRect(
      needsCompositing,
      frame.origin,
      Offset.zero & frame.size,
      RRect.fromRectAndRadius(
        Offset.zero & frame.size,
        Radius.circular(frame.radius),
      ),
      (context, origin) => super.paint(context, origin + inset),
      oldLayer: _clipLayer.layer,
    );
  }

  void _paintGap(PaintingContext context, AlbumTileFrame frame) {
    const gap = AlbumTileSurface.movingGap;
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        (frame.origin & frame.size).inflate(gap),
        Radius.circular(frame.radius + gap),
      ),
      Paint()..color = gapColor,
    );
  }

  void _paintFill(PaintingContext context, AlbumTileFrame frame) {
    final color = frame.color;
    if (color == null) return;
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        frame.origin & frame.size,
        Radius.circular(frame.radius),
      ),
      Paint()..color = color,
    );
  }
}
