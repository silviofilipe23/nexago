import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../domain/favorite_arenas/favorite_arenas_pile_layout.dart';

/// O que fazer quando o dedo solta um cartão.
enum FavoritePileRelease { open, close, settle }

/// O movimento da pilha: cada cartão tem molas próprias, com posição e
/// velocidade, então dá para tocar, arrastar ou remover no meio do caminho.
///
/// Só faz conta: quem tem o ticker é o widget, que chama [tick] a cada quadro
/// enquanto ele devolver verdadeiro.
class FavoritePileMotion extends ChangeNotifier {
  final Map<String, _CardSprings> _springs = {};
  final Set<String> _leaving = {};
  final _Spring _condense = _Spring();

  List<String> _order = const [];
  String? _requestedOpenId;
  FavoritePileViewport? _viewport;
  FavoritePileLayout? _layout;
  double _exitX = 0;
  bool _reduceMotion = false;
  String? _anchorId;
  _PileDrag? _drag;

  static const double _stiffness = 330;
  static const double _stiffnessStep = 26;
  static const double _dampingRatio = 0.8;
  static const int _substeps = 4;

  /// Arraste que decide abrir ou fechar, e o que basta com o dedo rápido.
  static const double _openDistance = 64;
  static const double _closeDistance = 84;
  static const double _flingDistance = 16;
  static const double _flingVelocity = 450;

  /// A arrumação de repouso, para onde as molas vão.
  FavoritePileLayout get layout => _layout!;

  /// Nulo até o primeiro [update].
  FavoritePileLayout? get layoutOrNull => _layout;

  /// 0 = título grande, 1 = título ao lado do voltar.
  double get condense => _condense.value.clamp(0.0, 1.0);

  /// Cartões que saíram da lista e ainda estão deslizando para fora.
  Iterable<String> get leaving => _leaving;

  FavoritePilePose? poseOf(String id) => _springs[id]?.pose;

  /// Aplica lista, cartão aberto e janela. Devolve verdadeiro quando há
  /// movimento a fazer (ligar o ticker). Chamar de novo com o mesmo não muda
  /// nada, então pode ser feito a cada build.
  bool update({
    required List<String> order,
    required String? openId,
    required FavoritePileViewport viewport,
    required double exitX,
    required bool reduceMotion,
  }) {
    final first = _layout == null;
    final previousOpen = _layout?.openId;
    final frameChanged = _viewport == null || !_viewport!.sameFrameAs(viewport);
    final changed = frameChanged ||
        _viewport != viewport ||
        !listEquals(_order, order) ||
        _requestedOpenId != openId ||
        _exitX != exitX;
    _reduceMotion = reduceMotion;
    if (!changed) return false;

    for (final id in _order) {
      if (!order.contains(id)) {
        _leaving.add(id);
        _anchorId = id;
      }
    }
    _leaving.removeWhere(order.contains);
    _viewport = viewport;
    _exitX = exitX;
    _requestedOpenId = openId;
    _order = List.of(order);
    final layout = _layout =
        layoutFavoritePile(ids: order, openId: openId, viewport: viewport);
    if (layout.openId != null) {
      _anchorId = layout.openId;
    } else if (previousOpen != null && order.contains(previousOpen)) {
      _anchorId = previousOpen;
    }
    if (_drag != null && !order.contains(_drag!.id)) _drag = null;

    if (first || frameChanged || reduceMotion) {
      _settleNow();
      return false;
    }
    for (final id in order) {
      // Quem chega (o "Desfazer", quase sempre) entra pelo lado por onde saiu.
      _springs.putIfAbsent(
        id,
        () => _CardSprings(layout.poses[id]!.copyWith(x: exitX)),
      );
    }
    return _drag == null;
  }

  void _settleNow() {
    _drag = null;
    _leaving.clear();
    _springs
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in layout.poses.entries)
          key: _CardSprings(value),
      });
    _condense.jump(layout.openId == null ? 0 : 1);
  }

  /// Anda [seconds]. Falso quando tudo parou.
  bool tick(double seconds) {
    if (_layout == null || _drag != null) return false;
    if (_reduceMotion) {
      _settleNow();
      notifyListeners();
      return false;
    }
    final dt = math.min(0.032, seconds) / _substeps;
    final anchor = math.max(0, _order.indexOf(_anchorId ?? ''));
    var alive = false;
    for (final (i, id) in _order.indexed) {
      // Quem está mais longe do cartão tocado responde um pouco depois.
      final stiffness =
          _stiffness - _stiffnessStep * math.min(5, (i - anchor).abs());
      final springs = _springs[id];
      if (springs == null) continue;
      if (springs.step(layout.poses[id]!, stiffness, dt)) alive = true;
    }
    for (final id in _leaving.toList()) {
      final springs = _springs[id]!;
      springs.step(springs.pose.copyWith(x: _exitX), _stiffness, dt);
      if (springs.pose.x < _exitX + 20) {
        _leaving.remove(id);
        _springs.remove(id);
      } else {
        alive = true;
      }
    }
    if (_condense.step(layout.openId == null ? 0 : 1, _stiffness, dt, 0.002)) {
      alive = true;
    }
    notifyListeners();
    return alive;
  }

  /// A rolagem pulou [delta]: desloca as poses o mesmo tanto, e na tela nada
  /// sai do lugar.
  void rebase(double delta, {double condense = 0}) {
    for (final springs in _springs.values) {
      springs.shift(delta);
    }
    if (condense > _condense.value) _condense.jump(condense);
  }

  // ── Gesto: puxar uma faixa para cima abre, puxar o cartão aberto para baixo
  // devolve, puxar a pilha para baixo estica. ──

  bool get isDragging => _drag != null;

  void dragStart(String id) {
    final layout = _layout;
    final viewport = _viewport;
    if (layout == null || viewport == null || !_order.contains(id)) return;
    FavoritePileLayout arrange(String? openId) =>
        layoutFavoritePile(ids: _order, openId: openId, viewport: viewport);
    final open = layout.openId;
    // As molas param durante o arraste: quem ainda estava saindo sai já.
    _leaving
      ..forEach(_springs.remove)
      ..clear();
    _anchorId = id;
    _drag = _PileDrag(
      id: id,
      mode: open == id
          ? _DragMode.giveBack
          : open == null
              ? _DragMode.pile
              : _DragMode.swap,
      from: open == id ? arrange(id) : arrange(open),
      to: open == id ? arrange(null) : arrange(id),
    );
  }

  /// [distance] desde o começo do arraste, positiva para baixo.
  void dragUpdate(double distance) {
    final drag = _drag;
    if (drag == null) return;
    drag.distance = distance;
    switch (drag.mode) {
      case _DragMode.giveBack:
        final alone = _order.length == 1;
        final t = alone ? 0.0 : (distance / 260).clamp(0.0, 1.0);
        _poseBetween(drag, t);
        final rest = drag.from.poses[drag.id]!.y;
        final springs = _springs[drag.id]!;
        springs.place(
          springs.pose.copyWith(
            y: rest +
                (distance < 0 || alone ? _soft(distance, 28) : distance * 0.9),
          ),
        );
        _condense.jump(1 - t);
      case _DragMode.pile || _DragMode.swap when distance < 0:
        final t = math.min(1.0, -distance / 220);
        _poseBetween(drag, t);
        _condense.jump(drag.mode == _DragMode.pile ? t : 1);
      case _DragMode.pile || _DragMode.swap:
        _stretch(drag, distance);
        _condense.jump(drag.mode == _DragMode.pile ? 0 : 1);
    }
    notifyListeners();
  }

  /// Soltou com [velocity] (px/s, positiva para baixo).
  FavoritePileRelease dragEnd(double velocity) {
    final drag = _drag;
    _drag = null;
    if (drag == null) return FavoritePileRelease.settle;
    final d = drag.distance;
    if (drag.mode == _DragMode.giveBack) {
      final closes = d > _closeDistance ||
          (velocity > _flingVelocity && d > _flingDistance);
      return closes && _order.length > 1
          ? FavoritePileRelease.close
          : FavoritePileRelease.settle;
    }
    final opens = d < -_openDistance ||
        (velocity < -_flingVelocity && d < -_flingDistance);
    return opens ? FavoritePileRelease.open : FavoritePileRelease.settle;
  }

  /// O sistema tomou o gesto: volta ao repouso, sem abrir nem fechar.
  void dragCancel() => _drag = null;

  void _poseBetween(_PileDrag drag, double t) {
    for (final id in _order) {
      _springs[id]?.place(
        FavoritePilePose.lerp(drag.from.poses[id]!, drag.to.poses[id]!, t),
      );
    }
  }

  /// Estica a pilha a partir do cartão puxado: quem está atrás aparece mais.
  void _stretch(_PileDrag drag, double distance) {
    final pull = _soft(distance, drag.mode == _DragMode.pile ? 110 : 40);
    final pulled = _order.indexOf(drag.id);
    for (final (i, id) in _order.indexed) {
      final rest = drag.from.poses[id]!;
      final share = i >= pulled ? 1.0 : 0.6 * (i + 1) / (pulled + 1);
      _springs[id]?.place(
        rest.openness > 0.5 ? rest : rest.copyWith(y: rest.y + pull * share),
      );
    }
  }

  /// Elástico: acompanha o dedo cada vez menos e nunca passa de [max].
  static double _soft(double distance, double max) =>
      max * (1 - math.exp(-distance.abs() / (max * 1.8))) * distance.sign;
}

enum _DragMode { pile, swap, giveBack }

class _PileDrag {
  _PileDrag({
    required this.id,
    required this.mode,
    required this.from,
    required this.to,
  });

  final String id;
  final _DragMode mode;
  final FavoritePileLayout from;
  final FavoritePileLayout to;
  double distance = 0;
}

class _Spring {
  _Spring([this.value = 0]);

  double value;
  double _velocity = 0;

  void jump(double to) {
    value = to;
    _velocity = 0;
  }

  /// Verdadeiro enquanto ainda se move.
  bool step(double target, double stiffness, double dt, double epsilon) {
    final damping = 2 * FavoritePileMotion._dampingRatio * math.sqrt(stiffness);
    for (var i = 0; i < FavoritePileMotion._substeps; i++) {
      _velocity += (stiffness * (target - value) - damping * _velocity) * dt;
      value += _velocity * dt;
    }
    if ((target - value).abs() < epsilon && _velocity.abs() < epsilon * 10) {
      jump(target);
      return false;
    }
    return true;
  }
}

class _CardSprings {
  _CardSprings(FavoritePilePose pose)
      : _y = _Spring(pose.y),
        _height = _Spring(pose.height),
        _openness = _Spring(pose.openness),
        _compactness = _Spring(pose.compactness),
        _scale = _Spring(pose.scale),
        _x = _Spring(pose.x);

  final _Spring _y;
  final _Spring _height;
  final _Spring _openness;
  final _Spring _compactness;
  final _Spring _scale;
  final _Spring _x;

  static const double _pixel = 0.2;
  static const double _fraction = 0.002;

  FavoritePilePose get pose => FavoritePilePose(
        y: _y.value,
        height: math.max(0, _height.value),
        openness: _openness.value.clamp(0.0, 1.0),
        compactness: _compactness.value.clamp(0.0, 1.0),
        scale: _scale.value,
        x: _x.value,
      );

  void place(FavoritePilePose pose) {
    _y.jump(pose.y);
    _height.jump(pose.height);
    _openness.jump(pose.openness);
    _compactness.jump(pose.compactness);
    _scale.jump(pose.scale);
    _x.jump(pose.x);
  }

  void shift(double delta) => _y.value += delta;

  bool step(FavoritePilePose target, double stiffness, double dt) {
    final moving = [
      _y.step(target.y, stiffness, dt, _pixel),
      _height.step(target.height, stiffness, dt, _pixel),
      _x.step(target.x, stiffness, dt, _pixel),
      _openness.step(target.openness, stiffness, dt, _fraction),
      _compactness.step(target.compactness, stiffness, dt, _fraction),
      _scale.step(target.scale, stiffness, dt, _fraction),
    ];
    return moving.contains(true);
  }
}
