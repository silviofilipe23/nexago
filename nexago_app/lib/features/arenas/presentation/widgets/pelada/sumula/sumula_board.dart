import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'sumula_grow_box.dart';

/// Mola de abrir e recolher, a mesma do desenho.
final SpringDescription sumulaSpring = SpringDescription(
  mass: 1,
  stiffness: 240,
  damping: 26.5,
);

/// O que o quadro precisa saber de cada linha para segurar a rolagem.
abstract interface class SumulaPiece {
  String get id;

  /// 0 fechada, 1 aberta (passa um pouco: é uma mola).
  double get openness;
  bool get moving;

  /// Caixa de fora, sem a redução das linhas vizinhas.
  RenderBox? get box;
  RenderSumulaGrowBox? get growBox;
}

/// Qual súmula está aberta: só uma por vez. Cada linha escuta e anima a si
/// mesma; o quadro cuida do que é da lista inteira, que é apagar as vizinhas
/// ([focus]) e rolar junto para a peça parar logo abaixo do filtro.
class SumulaBoard extends ChangeNotifier {
  SumulaBoard({required TickerProvider vsync})
      : _focus = AnimationController.unbounded(vsync: vsync, value: 0);

  final AnimationController _focus;
  final Map<String, SumulaPiece> _pieces = {};
  String? _openId;

  String? get openId => _openId;

  /// 0 sem nada aberto, 1 com alguma.
  Animation<double> get focus => _focus;

  void register(SumulaPiece piece) => _pieces[piece.id] = piece;
  void unregister(SumulaPiece piece) {
    if (_pieces[piece.id] == piece) _pieces.remove(piece.id);
  }

  /// Abre [id] ou recolhe, se já estava aberta. A peça aberta para em [dockTop]
  /// (pontos abaixo do topo da área que rola).
  void toggle(
    String id, {
    required ScrollPosition? position,
    required double dockTop,
    required bool animate,
  }) {
    final closing = _openId == id;
    _openId = closing ? null : id;
    final target = closing ? 0.0 : 1.0;
    if (animate) {
      _focus.animateWith(
        SpringSimulation(sumulaSpring, _focus.value, target, _focus.velocity),
      );
    } else {
      _focus.value = target;
    }
    notifyListeners();
    if (position == null) return;
    // Só depois deste quadro o miolo da súmula existe e tem altura.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _follow(id, position, dockTop, closing, animate),
    );
  }

  void _follow(
    String id,
    ScrollPosition position,
    double dockTop,
    bool closing,
    bool animate,
  ) {
    final piece = _pieces[id];
    final box = piece?.box;
    if (piece == null || box == null || !box.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(box) as RenderBox?;
    if (viewport == null || !position.hasPixels) return;

    double yOf(RenderBox box) =>
        box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final from = yOf(box);
    final to = closing ? math.max(dockTop, from) : dockTop;

    // As que estão acima e ainda mudam de altura (a que recolhe quando outra
    // abre) empurram esta: o topo dela é calculado, e não lido do quadro
    // anterior, senão a rolagem anda sempre um quadro atrasada.
    final above = [
      for (final p in _pieces.values)
        if (p != piece &&
            (p.moving || p.openness > 0) &&
            p.box != null &&
            yOf(p.box!) < from)
          p,
    ];
    double pushed() => above.fold(
          0,
          (sum, p) => sum + (p.growBox?.extra ?? 0) * p.openness,
        );
    final top = position.pixels + from - pushed();

    double pixelsAt(double t) => (top + pushed() - (from + (to - from) * t))
        .clamp(position.minScrollExtent, position.maxScrollExtent);

    if (!animate) {
      position.jumpTo(pixelsAt(1));
      return;
    }
    if (position case final ScrollActivityDelegate delegate) {
      position.beginActivity(
        _FollowActivity(
          delegate,
          vsync: position.context.vsync,
          pixelsAt: pixelsAt,
          isSettled: () => !piece.moving && above.every((p) => !p.moving),
        ),
      );
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }
}

/// Rolagem que acompanha a súmula enquanto ela cresce ou recolhe. Sendo uma
/// atividade da própria lista, o dedo assume a qualquer momento: ao arrastar, a
/// lista troca de atividade e esta para.
class _FollowActivity extends ScrollActivity {
  _FollowActivity(
    super.delegate, {
    required TickerProvider vsync,
    required this.pixelsAt,
    required this.isSettled,
  }) {
    _ticker = vsync.createTicker(_tick)..start();
  }

  final double Function(double t) pixelsAt;
  final bool Function() isSettled;
  final SpringSimulation _spring = SpringSimulation(sumulaSpring, 0, 1, 0);
  late final Ticker _ticker;

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    delegate.setPixels(pixelsAt(_spring.x(t)));
    if (_spring.isDone(t) && isSettled()) delegate.goIdle();
  }

  /// Os botões da súmula respondem mesmo antes de ela terminar de crescer.
  @override
  bool get shouldIgnorePointer => false;

  @override
  bool get isScrolling => true;

  @override
  double get velocity => 0;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
