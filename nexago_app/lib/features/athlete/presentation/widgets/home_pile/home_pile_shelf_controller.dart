import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Abre, fecha e diz quanto a prateleira está aberta.
///
/// Quem cria é a página, que encolhe e escurece a pilha pelo [progress]. Os
/// métodos de arrasto são da própria `HomePileShelf`.
class HomePileShelfController {
  static final SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 230,
    damping: 27,
  );

  /// Dedo mais rápido que isto (pontos por segundo) decide pela direção.
  static const double flickVelocity = 400;

  /// Quanto a folha ainda cede depois de cada encaixe.
  static const double _rubberBand = 0.2;

  final ValueNotifier<double> _position = ValueNotifier(0);
  final ValueNotifier<double> _progress = ValueNotifier(0);
  final ValueNotifier<bool> _isOpen = ValueNotifier(false);

  AnimationController? _animation;
  bool Function() _reducesMotion = () => false;
  double _dragPosition = 0;
  bool _isDisposed = false;

  /// 0 recolhida, 1 aberta.
  ValueListenable<double> get progress => _progress;

  /// Aberta ou a caminho disso.
  ValueListenable<bool> get isOpen => _isOpen;

  /// O [progress] com a folga da mola e do elástico (passa de 0 e de 1).
  ValueListenable<double> get position => _position;

  void open() => _settle(true);
  void close() => _settle(false);
  void toggle() => _settle(!_isOpen.value);

  /// Recolhe sem animar: a prateleira ficou sem conteúdo.
  void reset() {
    _animation?.stop();
    _isOpen.value = false;
    _moveTo(0);
  }

  void attach({
    required TickerProvider vsync,
    required bool Function() reducesMotion,
  }) {
    _animation?.dispose();
    _reducesMotion = reducesMotion;
    final animation = AnimationController.unbounded(
      vsync: vsync,
      value: _position.value,
    );
    animation.addListener(() => _moveTo(animation.value));
    _animation = animation;
  }

  void detach() {
    _animation?.dispose();
    _animation = null;
    // Interrompida no meio: vai direto para onde ia parar. Depois do quadro,
    // porque quem ouve o [progress] pode estar sendo desmontado agora.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed || (_animation?.isAnimating ?? false)) return;
      _moveTo(_isOpen.value ? 1 : 0);
    });
  }

  void dispose() {
    _isDisposed = true;
    _animation?.dispose();
    _animation = null;
    _position.dispose();
    _progress.dispose();
    _isOpen.dispose();
  }

  void grab() {
    _animation?.stop();
    _dragPosition = _withoutRubber(_position.value);
  }

  /// [delta] em fração do curso; positivo abre.
  void dragBy(double delta) {
    _dragPosition += delta;
    _moveTo(_withRubber(_dragPosition));
  }

  /// Solta o dedo com [velocity] em pontos por segundo (positivo abre) num
  /// curso de [travel] pontos.
  void release({required double velocity, required double travel}) {
    final opens = velocity.abs() > flickVelocity
        ? velocity > 0
        : _position.value > 0.5;
    _settle(opens, velocity: travel <= 0 ? 0 : velocity / travel);
  }

  void _settle(bool opens, {double? velocity}) {
    final target = opens ? 1.0 : 0.0;
    _isOpen.value = opens;
    final animation = _animation;
    if (animation == null || _reducesMotion()) {
      animation?.stop();
      _moveTo(target);
      return;
    }
    if (_position.value == target && (velocity ?? 0) == 0) return;
    final carried = animation.isAnimating ? animation.velocity : 0.0;
    animation.animateWith(
      SpringSimulation(
        _spring,
        _position.value,
        target,
        velocity ?? carried,
        snapToEnd: true,
      ),
    );
  }

  void _moveTo(double value) {
    _position.value = value;
    _progress.value = value.clamp(0.0, 1.0);
  }

  static double _withRubber(double raw) {
    if (raw < 0) return raw * _rubberBand;
    return raw > 1 ? 1 + (raw - 1) * _rubberBand : raw;
  }

  static double _withoutRubber(double shown) {
    if (shown < 0) return shown / _rubberBand;
    return shown > 1 ? 1 + (shown - 1) / _rubberBand : shown;
  }
}
