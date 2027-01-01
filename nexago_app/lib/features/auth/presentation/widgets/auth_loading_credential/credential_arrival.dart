import 'package:flutter/foundation.dart';

/// A credencial do login voando para o lugar da que carrega. São uma só para
/// quem vê: a do carregamento fica escondida e parada até a outra pousar.
abstract final class CredentialArrival {
  /// A peça do login está no ar.
  static final ValueNotifier<bool> inFlight = ValueNotifier(false);

  /// O carregamento já está montado e com a tela dele inteira à vista: pode
  /// receber a peça.
  static bool isAwaited = false;

  /// A abertura da peça que carrega, já acontecida há muito (ms): ela nasce no
  /// lugar e na pose em que a do login pousa.
  static const double openedLongAgo = -1000;
}
