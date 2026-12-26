import 'dart:math' as math;
import 'dart:ui';

/// Contas do radar e do herói, sem widget.

const double kEvolutionRadarMin = 2;
const double kEvolutionRadarMax = 10;
const double _maxRadius = 132;

/// Largura do herói no desenho (390 menos 10 de cada lado).
const double _designWidth = 370;

/// Nota na escala radial: centro = 2, borda = 10.
double radarFraction(double score) =>
    ((score - kEvolutionRadarMin) / (kEvolutionRadarMax - kEvolutionRadarMin))
        .clamp(0.0, 1.0);

/// Ponto a [distance] do centro no eixo [axis]; o primeiro aponta para cima e
/// os outros seguem no sentido horário.
Offset radarAxisPoint(Offset center, double distance, double axis, int axes) {
  final angle = 2 * math.pi * axis / axes;
  return center + Offset(math.sin(angle), -math.cos(angle)) * distance;
}

Offset radarPoint(
  Offset center,
  double radius,
  double score,
  int axis,
  int axes,
) =>
    radarAxisPoint(center, radius * radarFraction(score), axis.toDouble(), axes);

/// Onde fica o herói: o radar e um retângulo por chip. Os chips têm largura
/// variável ("Mental", "Posicionamento ▲ +1,0"), então a posição sai do
/// tamanho medido de cada um, para nenhum cobrir o radar, outro chip ou os
/// blocos do topo.
class EvolutionHeroLayout {
  const EvolutionHeroLayout._({
    required this.center,
    required this.radius,
    required this.chips,
    required this.height,
  });

  /// Vale para os 6 e os 4 fundamentos que existem: sempre um eixo para cima,
  /// um para baixo e os demais nos lados.
  factory EvolutionHeroLayout({
    required double width,
    required List<Size> chips,
    required Rect overall,
    required Rect legend,
  }) {
    final axes = chips.length;
    final cx = width / 2;
    final radius = _maxRadius * math.min(1, width / _designWidth);
    // Primeiro com o topo do radar em y = 0; depois tudo desce junto.
    final center = Offset(cx, radius);
    final rects = List<Rect>.filled(axes, Rect.zero);

    for (var i = 1; i < axes; i++) {
      if (i * 2 == axes) continue;
      final size = chips[i];
      final vertex = radarAxisPoint(center, radius, i.toDouble(), axes);
      final right = vertex.dx > cx;
      final upper = vertex.dy <= center.dy + 0.01;
      final reach = cx - size.width;
      final t = (reach / (vertex.dx - cx).abs()).clamp(0.0, 1.0);
      final poleY = upper ? 0.0 : radius * 2;
      // Altura da borda do radar no canto de dentro do chip.
      final edgeY = poleY + (vertex.dy - poleY) * t;
      final top = upper
          ? math.min(vertex.dy - 14, edgeY - 5) - size.height
          : math.max(vertex.dy + 22, edgeY + 5);
      rects[i] = Offset(right ? width - size.width : 0, top) & size;
    }
    // Os dois lados na mesma altura: vale a do chip mais afastado do centro.
    for (var i = 1; i < axes - i; i++) {
      final a = rects[i], b = rects[axes - i];
      final upper = a.center.dy < center.dy;
      final top = upper ? math.min(a.top, b.top) : math.max(a.top, b.top);
      rects[i] = a.translate(0, top - a.top);
      rects[axes - i] = b.translate(0, top - b.top);
    }

    Rect pole(Size size, {required bool upper}) {
      var rect = Offset(
            cx - size.width / 2,
            upper ? -6 - size.height : radius * 2 + 6,
          ) &
          size;
      for (final side in rects) {
        if (side.isEmpty || !side.inflate(4).overlaps(rect)) continue;
        rect = rect.translate(
          0,
          upper ? side.top - 4 - rect.bottom : side.bottom + 4 - rect.top,
        );
      }
      return rect;
    }

    final topChip = pole(chips.first, upper: true);
    final bottomChip = pole(chips[axes ~/ 2], upper: false);
    rects[0] = topChip;
    rects[axes ~/ 2] = bottomChip;

    var shift = 0.0;
    for (final rect in rects) {
      shift = math.max(shift, 4 - rect.top);
      for (final block in [overall, legend]) {
        final apart =
            rect.left >= block.right + 8 || rect.right <= block.left - 8;
        if (!apart) shift = math.max(shift, block.bottom + 6 - rect.top);
      }
    }
    final down = Offset(0, shift);
    return EvolutionHeroLayout._(
      center: center + down,
      radius: radius,
      chips: [for (final r in rects) r.shift(down)],
      height: rects.map((r) => r.bottom).reduce(math.max) + shift,
    );
  }

  final Offset center;
  final double radius;

  /// Na ordem dos eixos.
  final List<Rect> chips;
  final double height;
}
