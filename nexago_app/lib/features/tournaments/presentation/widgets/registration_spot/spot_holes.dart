import 'dart:math' as math;

/// Um lugar aberto: canto e diâmetro, em partes do encaixe redondo (0 a 1).
typedef SpotHole = ({double left, double top, double size});

/// Folga entre os lugares e a borda, em partes do encaixe.
const double _air = 0.011;

/// O maior lugar de um conjunto: com dois, metade do encaixe.
const double _maxRadius = 0.25;

/// [count] lugares iguais em roda dentro do mesmo encaixe: três fazem um
/// triângulo, dois ficam lado a lado.
List<SpotHole> spotHoles(int count) {
  if (count < 1) return const [];
  if (count == 1) return const [(left: 0, top: 0, size: 1)];
  final sine = math.sin(math.pi / count);
  final radius = math.min(_maxRadius, 0.5 * sine / (1 + sine)) - _air;
  final orbit = 0.5 - radius - _air;
  final start = count == 2 ? 0.0 : -math.pi / 2;
  return [
    for (var i = 0; i < count; i++)
      (
        left: 0.5 + orbit * math.cos(start + i * 2 * math.pi / count) - radius,
        top: 0.5 + orbit * math.sin(start + i * 2 * math.pi / count) - radius,
        size: radius * 2,
      ),
  ];
}
