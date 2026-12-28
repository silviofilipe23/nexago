import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Altura do cabeçalho do cartão, que é também a aba no leque.
const double kHomePileHeaderHeight = 44;

/// Uma camada da pilha: subida, escala e quanto o véu escurece.
typedef HomePileLevel = ({double rise, double scale, double veil});

/// As medidas da pilha para uma área: onde cada profundidade fica, o leque e
/// quanto o dedo precisa andar. Sem estado; as medidas são as do protótipo
/// aprovado (390×844).
@immutable
class HomePileGeometry {
  const HomePileGeometry({required this.area});

  final Size area;

  /// Passou disto, soltar o cartão vale.
  static const double swipeDistance = 96;

  /// Acima disto (pontos por segundo) um peteleco basta…
  static const double flickVelocity = 500;

  /// …desde que o cartão tenha saído do lugar.
  static const double flickDistance = 24;

  /// Arrasto em que os de trás terminam de subir um lugar.
  static const double riseDistance = 240;

  /// Só três camadas aparecem; a quarta fica escondida atrás delas.
  static const int hiddenDepth = 4;

  static const double _maxTilt = 13 * math.pi / 180;
  static const double _tiltPerPoint = 0.035 * math.pi / 180;

  static const List<HomePileLevel> _roomy = [
    (rise: 0, scale: 1, veil: 0),
    (rise: 32, scale: 0.955, veil: 0.2),
    (rise: 62, scale: 0.91, veil: 0.32),
    (rise: 70, scale: 0.875, veil: 0.5),
    (rise: 70, scale: 0.85, veil: 0.6),
  ];

  /// Em tela baixa só a primeira aba se lê; o resto do espaço é do cartão.
  static const List<HomePileLevel> _tight = [
    (rise: 0, scale: 1, veil: 0),
    (rise: 31, scale: 0.955, veil: 0.2),
    (rise: 38, scale: 0.91, veil: 0.32),
    (rise: 43, scale: 0.875, veil: 0.5),
    (rise: 43, scale: 0.85, veil: 0.6),
  ];
  static const double _roomyHeight = 420;
  static const double _tightHeight = 300;

  double get _tightness =>
      ((_roomyHeight - area.height) / (_roomyHeight - _tightHeight)).clamp(
        0.0,
        1.0,
      );

  /// Espaço acima do cartão da frente, onde as abas de trás aparecem.
  double get peek => levelAt(hiddenDepth.toDouble()).rise + 1;

  double get cardHeight => math.max(kHomePileHeaderHeight, area.height - peek);

  /// Abaixo de zero o cartão passa um pouco do lugar da frente: é o balanço
  /// da mola ao chegar.
  HomePileLevel levelAt(double depth) {
    final d = depth.clamp(-0.5, hiddenDepth.toDouble());
    final lower = d.floor().clamp(0, hiddenDepth - 1);
    final t = d - lower;
    final (a, b) = (_level(lower), _level(lower + 1));
    return (
      rise: lerpDouble(a.rise, b.rise, t)!,
      scale: lerpDouble(a.scale, b.scale, t)!,
      veil: math.max(0, lerpDouble(a.veil, b.veil, t)!),
    );
  }

  HomePileLevel _level(int depth) {
    final (roomy, tight) = (_roomy[depth], _tight[depth]);
    return (
      rise: lerpDouble(roomy.rise, tight.rise, _tightness)!,
      scale: roomy.scale,
      veil: roomy.veil,
    );
  }

  /// A aba do cartão nesta profundidade mostra o texto inteiro. A que é só um
  /// fio de cor abre o leque em vez de trazer um cartão que não dá para ler.
  bool isTabReadable(int depth) =>
      levelAt(depth.toDouble()).rise - levelAt(depth - 1.0).rise >= 24;

  double tiltFor(double dx) => (dx * _tiltPerPoint).clamp(-_maxTilt, _maxTilt);

  // ── Sair para o lado e para cima ───────────────────────────────────────

  /// Aqui o cartão já não cobre a pilha: pode trocar de lugar nela sem corte.
  double get turnDistance => area.width + 24;

  /// Alvo da mola, além de [turnDistance] para o cartão passar com embalo.
  double get throwDistance => turnDistance * 1.2;

  double get leaveDistance => cardHeight + peek + 60;
  double get leaveTarget => leaveDistance * 1.2;

  /// Sem para onde ir, o cartão cede cada vez menos ao dedo.
  double resisted(double dx) =>
      dx.sign * _giveLimit * (1 - 1 / (dx.abs() * _give / _giveLimit + 1));

  /// O inverso de [resisted]: onde o dedo teria que estar.
  double fingerFor(double x) {
    final share = math.min(x.abs() / _giveLimit, 0.95);
    return x.sign * (1 / (1 - share) - 1) * _giveLimit / _give;
  }

  static const double _giveLimit = 90;
  static const double _give = 0.45;

  // ── Leque ──────────────────────────────────────────────────────────────

  static const double _fanMaxStep = 48;

  /// O cartão da frente continua à vista embaixo das abas.
  static const double _fanFrontRoom = 96;
  static const double _fanEdgeSquash = 0.08;

  double fanStep(int count) {
    if (count < 2) return _fanMaxStep;
    final fit = (area.height - _fanFrontRoom) / (count - 1);
    return fit.clamp(kHomePileHeaderHeight - 2, _fanMaxStep);
  }

  /// Topo do cartão da frente no leque. Nunca sobe em relação à pilha fechada.
  double fanFrontTop(int count) => math.max(peek, (count - 1) * fanStep(count));

  /// Quanto o leque rola quando tem mais abas do que cabe.
  double fanScrollExtent(int count) =>
      math.max(0, fanFrontTop(count) + _fanFrontRoom - area.height);

  /// Aba que passa do topo se junta às outras na borda em vez de sumir.
  double squashedAtTop(double top) =>
      top >= 0 ? top : math.max(top * _fanEdgeSquash, -8);

  @override
  bool operator ==(Object other) =>
      other is HomePileGeometry && other.area == area;

  @override
  int get hashCode => area.hashCode;
}
