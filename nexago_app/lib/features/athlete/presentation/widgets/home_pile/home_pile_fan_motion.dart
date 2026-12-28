import 'home_pile_card_motion.dart';
import 'home_pile_geometry.dart';
import 'home_pile_spring.dart';

/// O leque da pilha: abre, fecha, muda de tamanho quando a lista muda e rola
/// quando tem mais abas do que cabe.
class HomePileFanMotion {
  final HomePileSpring _amount = HomePileSpring(0, stiffness: 240, damping: 28);
  final HomePileSpring _frontTop = HomePileSpring.pixels(0);
  final HomePileSpring _step = HomePileSpring(0, tolerance: 0.05);
  final HomePileSpring _scroll = HomePileSpring.pixels(0);

  bool isOpen = false;

  /// Onde o dedo pôs a rolagem, sem o elástico das pontas.
  double _finger = 0;

  List<HomePileSpring> get springs => [_amount, _frontTop, _step, _scroll];

  HomePileFanPose get pose => (
    amount: _amount.value,
    frontTop: _frontTop.value,
    step: _step.value,
    scroll: _scroll.value,
  );

  void layout(HomePileGeometry geometry, int count) {
    _frontTop.jumpTo(geometry.fanFrontTop(count));
    _step.jumpTo(geometry.fanStep(count));
    _scroll.jumpTo(
      _scroll.target.clamp(0, geometry.fanScrollExtent(count)).toDouble(),
    );
  }

  /// Aberto, o leque se ajeita com mola; fechado, já fica do tamanho certo
  /// para a próxima vez. Com um cartão só não há o que abrir.
  void countChanged(HomePileGeometry geometry, int count) {
    if (count < 2) close();
    if (_amount.value == 0) return layout(geometry, count);
    _frontTop.springTo(geometry.fanFrontTop(count));
    _step.springTo(geometry.fanStep(count));
    _scroll.springTo(
      _scroll.target.clamp(0, geometry.fanScrollExtent(count)).toDouble(),
    );
  }

  /// Abre mostrando o da frente e os mais próximos; os do fundo, se não
  /// couberem, ficam juntos na borda de cima.
  void open(HomePileGeometry geometry, int count) {
    isOpen = true;
    final extent = geometry.fanScrollExtent(count);
    if (_amount.value == 0) {
      _scroll.jumpTo(extent);
    } else {
      _scroll.springTo(extent);
    }
    _amount.springTo(1);
  }

  void close() {
    isOpen = false;
    _amount.springTo(0);
  }

  void scrollBy(HomePileGeometry geometry, int count, double dy) {
    if (!_scroll.isHeld) _finger = _scroll.value;
    _finger -= dy;
    final inside = _finger.clamp(0, geometry.fanScrollExtent(count)).toDouble();
    _scroll.hold(inside + geometry.resisted(_finger - inside));
  }

  void endScroll(HomePileGeometry geometry, int count, double velocity) {
    if (!_scroll.isHeld) return;
    final landing = _scroll.value - velocity * _glideSeconds;
    _scroll.springTo(
      landing.clamp(0, geometry.fanScrollExtent(count)).toDouble(),
      velocity: -velocity,
    );
  }

  static const _glideSeconds = 0.18;
}
