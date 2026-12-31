import 'dart:ui' show Rect;

/// Onde a credencial das boas-vindas espera o cordão, em coordenadas da tela,
/// para a credencial da abertura do app ir ao encontro dela.
abstract final class OnboardingCredentialSpot {
  static Object? _owner;
  static Rect? _rect;

  /// `null` enquanto as boas-vindas não estiverem montadas.
  static Rect? get waitingRect => _rect;

  static void place(Object owner, Rect rect) {
    _owner = owner;
    _rect = rect;
  }

  static void clear(Object owner) {
    if (_owner != owner) return;
    _owner = null;
    _rect = null;
  }
}
