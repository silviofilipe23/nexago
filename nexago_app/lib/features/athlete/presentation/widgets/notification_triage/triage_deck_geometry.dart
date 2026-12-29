import 'dart:math' as math;
import 'dart:ui';

import '../home_pile/home_pile_geometry.dart';

/// Altura do cabeçalho do cartão, que é também a aba quando ele está atrás.
const double kTriageDeckHeaderHeight = 44;

const double kTriageDeckCardRadius = 28;

/// Margem lateral: os cartões ficam dentro dela e saem para a borda da tela.
const double kTriageDeckInset = 20;

/// Onde fica cada profundidade do baralho e quanto o dedo precisa andar. As
/// medidas são as do protótipo aprovado; os limiares do gesto, os da Pilha da
/// Início ([HomePileGeometry]).
abstract final class TriageDeckGeometry {
  /// Só três cartões aparecem; o quarto fica escondido atrás do terceiro.
  static const int visibleCount = 3;
  static const double hiddenDepth = 3;

  static const List<HomePileLevel> _levels = [
    (rise: 0, scale: 1, veil: 0),
    (rise: 32, scale: 0.955, veil: 0.2),
    (rise: 62, scale: 0.91, veil: 0.3),
    (rise: 62, scale: 0.88, veil: 0.6),
  ];

  /// Abaixo de zero o cartão passa um pouco do lugar da frente: é o balanço
  /// da mola ao chegar.
  static HomePileLevel levelAt(double depth) {
    final d = depth.clamp(-0.5, hiddenDepth);
    final lower = d.floor().clamp(0, _levels.length - 2);
    final (a, b, t) = (_levels[lower], _levels[lower + 1], d - lower);
    return (
      rise: lerpDouble(a.rise, b.rise, t)!,
      scale: lerpDouble(a.scale, b.scale, t)!,
      veil: math.max(0, lerpDouble(a.veil, b.veil, t)!),
    );
  }

  /// O espaço das abas acima do cartão da frente.
  static double peekFor(int count) => count == 0
      ? 0
      : levelAt(math.min(count, visibleCount) - 1).rise + _topRoom;

  static const double _topRoom = 4;

  static double tiltFor(double dx) =>
      (dx * _tiltPerPoint).clamp(-_maxTilt, _maxTilt);

  static const double _maxTilt = 13 * math.pi / 180;
  static const double _tiltPerPoint = 0.035 * math.pi / 180;

  /// Longe assim o cartão já não cobre o baralho: troca de camada sem corte.
  static double turnDistance(double width) => width + 24;

  /// Alvo da mola, além de [turnDistance] para o cartão passar com embalo.
  static double throwDistance(double width) => turnDistance(width) * 1.2;

  /// Quanto desce o cartão resolvido: ele vai morar em Novidades.
  static const double settleDrop = 84;

  /// Quanto o cartão cede na dica de arrasto.
  static const double hintDistance = -34;

  /// Sem para onde ir, o cartão cede cada vez menos ao dedo.
  static double resisted(double dx) =>
      dx.sign * _giveLimit * (1 - 1 / (dx.abs() * _give / _giveLimit + 1));

  static const double _giveLimit = 90;
  static const double _give = 0.45;
}
