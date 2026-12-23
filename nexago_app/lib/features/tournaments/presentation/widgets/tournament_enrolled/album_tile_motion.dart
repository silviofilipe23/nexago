import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import 'album_grid_motion.dart';
import 'album_tile_surface.dart';

/// Onde um bloco está e como ele se parece num instante.
@immutable
class AlbumTileFrame {
  const AlbumTileFrame({
    required this.origin,
    required this.size,
    required this.color,
    required this.radius,
  });

  /// Relativa à área de rolagem.
  final Offset origin;
  final Size size;
  final Color? color;
  final double radius;

  static AlbumTileFrame lerp(AlbumTileFrame a, AlbumTileFrame b, double t) =>
      AlbumTileFrame(
        origin: Offset.lerp(a.origin, b.origin, t) ?? b.origin,
        size: Size.lerp(a.size, b.size, t) ?? b.size,
        color: Color.lerp(a.color, b.color, t),
        radius: lerpDouble(a.radius, b.radius, t) ?? b.radius,
      );
}

/// De onde um bloco parte: a distância até o lugar novo e a forma antiga.
@immutable
class AlbumTileStart {
  const AlbumTileStart({
    required this.shift,
    required this.size,
    required this.color,
    required this.radius,
  });

  final Offset shift;
  final Size size;
  final Color? color;
  final double radius;
}

/// Faz os blocos deslizarem quando a grade muda de forma.
///
/// O layout pula direto para o estado final; aqui só a pintura corre do lugar
/// antigo ao novo. Por isso custa o que está montado (a tela e a margem da
/// lista preguiçosa), não o tamanho da categoria.
class AlbumTileMotion {
  AlbumTileMotion(TickerProvider vsync)
    : _clock = AnimationController(
        vsync: vsync,
        duration: AlbumGridMotion.toggle,
      ) {
    _clock.addStatusListener((status) {
      if (status.isCompleted) _forget();
    });
  }

  final AnimationController _clock;
  final Map<String, RenderAlbumTileSurface> _mounted = {};
  final Map<String, AlbumTileFrame> _before = {};
  final Map<String, AlbumTileStart> _starts = {};

  /// Último deslocamento medido em cada coluna, para o bloco que não estava
  /// montado antes entrar junto com os vizinhos.
  final Map<int, ({int order, Offset shift})> _columnShift = {};

  Listenable get ticks => _clock;
  bool get isRunning => _clock.isAnimating;
  double get progress => AlbumGridMotion.curve.transform(_clock.value);

  void attach(RenderAlbumTileSurface tile) => _mounted[tile.id] = tile;

  void detach(RenderAlbumTileSurface tile) {
    if (identical(_mounted[tile.id], tile)) _mounted.remove(tile.id);
  }

  /// Guarda onde cada bloco está agora e começa a correr. Chamar antes de a
  /// grade ser refeita, com o layout antigo ainda de pé.
  void start() {
    final frames = {
      for (final MapEntry(:key, :value) in _mounted.entries)
        key: value.currentFrame,
    };
    _forget();
    _before.addAll(frames);
    _clock.forward(from: 0);
  }

  /// Interrompe e deixa tudo no lugar final.
  void stop() {
    _clock.stop();
    _forget();
  }

  /// Nulo com a grade parada. Medido uma vez, na primeira pintura depois da
  /// mudança: rolar durante a animação não o altera.
  AlbumTileStart? startOf(RenderAlbumTileSurface tile) {
    if (!isRunning) return null;
    return _starts.putIfAbsent(tile.id, () => _measure(tile));
  }

  AlbumTileStart _measure(RenderAlbumTileSurface tile) {
    final now = tile.restingFrame;
    final before = _before[tile.id];
    if (before == null) {
      return AlbumTileStart(
        shift: _columnShift[tile.column]?.shift ?? Offset.zero,
        size: now.size,
        color: now.color,
        radius: now.radius,
      );
    }
    final shift = before.origin - now.origin;
    final last = _columnShift[tile.column];
    if (last == null || last.order < tile.order) {
      _columnShift[tile.column] = (order: tile.order, shift: shift);
    }
    return AlbumTileStart(
      shift: shift,
      size: before.size,
      color: before.color,
      radius: before.radius,
    );
  }

  void _forget() {
    _before.clear();
    _starts.clear();
    _columnShift.clear();
  }

  void dispose() => _clock.dispose();
}

/// Entrega ao fundo do bloco quem ele é na grade. Fora da grade não existe e o
/// bloco simplesmente não anima.
class AlbumTileMotionScope extends InheritedWidget {
  const AlbumTileMotionScope({
    super.key,
    required this.motion,
    required this.id,
    required this.order,
    required this.column,
    required super.child,
  });

  final AlbumTileMotion motion;
  final String id;
  final int order;
  final int column;

  static AlbumTileMotionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AlbumTileMotionScope>();

  @override
  bool updateShouldNotify(AlbumTileMotionScope oldWidget) =>
      motion != oldWidget.motion ||
      id != oldWidget.id ||
      order != oldWidget.order ||
      column != oldWidget.column;
}
