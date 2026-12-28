import 'package:flutter/widgets.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';

/// O encolher da peça sob o dedo: desce rápido e volta com mola.
class HubMosaicTilePress extends ChangeNotifier {
  HubMosaicTilePress(TickerProvider vsync)
      : _controller = AnimationController(
          vsync: vsync,
          duration: _downDuration,
          reverseDuration: _upDuration,
        ) {
    _controller.addListener(notifyListeners);
  }

  static const Duration _downDuration = Duration(milliseconds: 140);
  static const Duration _upDuration = Duration(milliseconds: 340);

  static final CurveTween _down = CurveTween(curve: Curves.easeOutCubic);

  /// Na volta passa um pouco do tamanho cheio antes de assentar.
  static final CurveTween _up =
      CurveTween(curve: const Cubic(0.3, 1.7, 0.5, 1).flipped);

  final AnimationController _controller;
  bool reduceMotion = false;
  bool _held = false;
  bool _pressed = false;

  double get scale {
    final curve = _controller.status == AnimationStatus.reverse ? _up : _down;
    final t = curve.transform(_controller.value);
    return 1 - (1 - HubMosaicMetrics.pressedScale) * t;
  }

  void down() {
    _pressed = true;
    if (reduceMotion) {
      _controller.value = 1;
      return;
    }
    // Toque rápido solta antes de a peça descer: termina a descida e só então
    // volta, senão o toque não teria retorno visível.
    _controller.forward().then((_) {
      if (!_pressed && !_held) _controller.reverse();
    });
  }

  void up() {
    _pressed = false;
    if (_held) return;
    if (reduceMotion) {
      _controller.value = 0;
      return;
    }
    if (_controller.status != AnimationStatus.forward) _controller.reverse();
  }

  /// O toque virou toque longo: a peça segue encolhida até o menu levantá-la.
  /// Pelo "⋯" ela nem chegou a encolher, e continua como está.
  void hold() {
    _held = true;
    if (_controller.value > 0) _controller.forward();
  }

  /// O menu saiu: a peça volta ao tamanho cheio, sem animar (a foto dela já
  /// fez a volta).
  void reset() {
    _held = false;
    _pressed = false;
    _controller.value = 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
