import 'dart:math' as math;

/// Contas de movimento da credencial, todas em função do relógio (ms).

double credentialLerp(double a, double b, double k) => a + (b - a) * k;

/// De 0 a 1: a mola passa um pouco do alvo, e opacidade não pode.
double credentialUnit(double value) => value.clamp(0, 1).toDouble();

/// Mola leve resolvida na mão: passa ~1% do alvo e assenta em [duration].
///
/// [from] nulo é o que ainda não aconteceu. Com [still] (reduzir movimento)
/// vira degrau.
double credentialSpring(
  double now,
  double? from,
  double duration, {
  bool still = false,
}) {
  if (from == null) return 0;
  if (still) return now >= from ? 1 : 0;
  final x = (now - from) / duration;
  if (x <= 0) return 0;
  if (x >= 1) return 1;
  const damping = 0.84;
  const speed = 7.6;
  final root = math.sqrt(1 - damping * damping);
  final wave = speed * root * x;
  return 1 -
      math.exp(-damping * speed * x) *
          (math.cos(wave) + (damping / root) * math.sin(wave));
}

/// Rampa linear de 0 a 1.
double credentialRamp(
  double now,
  double? from,
  double duration, {
  bool still = false,
}) {
  if (from == null) return 0;
  if (still) return now >= from ? 1 : 0;
  return credentialUnit((now - from) / duration);
}
