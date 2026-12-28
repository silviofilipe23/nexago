import 'dart:math' as math;

import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_geometry.dart';
import 'home_pile_spring.dart';

/// O que um cartão está fazendo além de ocupar o lugar dele na pilha.
enum HomePileFlight {
  none,

  /// Saindo para o lado por cima: ao passar da borda vai para trás da pilha,
  /// ou some se já saiu da lista.
  thrown,

  /// Puxado de baixo para o lado: ao passar da borda volta por cima.
  pulled,

  /// Fora da lista, subindo para sair da tela.
  leaving,
}

/// Onde desenhar um cartão agora.
typedef HomePilePose = ({
  double dx,
  double dy,
  double scale,
  double tilt,
  double veil,
  double opacity,
});

/// O estado físico de um cartão: profundidade na pilha e deslocamento, cada um
/// na sua mola. Continua vivo depois que o cartão sai da lista, até terminar
/// de sair da tela.
class HomePileCardMotion {
  HomePileCardMotion(this.card, {required int index, required this.count})
    : index = index,
      depth = HomePileSpring(index.toDouble());

  HomePileCard card;

  /// Lugar na lista; -1 quando já não está nela.
  int index;

  /// O "N" do "1 de N". Quem saiu da lista guarda o que mostrava.
  int count;

  final HomePileSpring depth;
  final HomePileSpring x = HomePileSpring.pixels(0);
  final HomePileSpring y = HomePileSpring.pixels(0);

  /// De 0 a 1 para quem chega por trás.
  final HomePileSpring presence = HomePileSpring(1, tolerance: 0.01);

  HomePileFlight flight = HomePileFlight.none;
  double _flightLayer = 0;

  String get id => card.id;
  bool get isListed => index >= 0;

  /// Ordem de pintura; maior fica por cima.
  double get layer =>
      flight == HomePileFlight.none ? -index.toDouble() : _flightLayer;

  List<HomePileSpring> get springs => [depth, x, y, presence];

  /// O corpo só é montado para quem pode aparecer: o da frente, o próximo e
  /// quem está em movimento por fora da pilha.
  bool get showsBody =>
      index == 0 || index == 1 || flight != HomePileFlight.none || x.value != 0;

  void startFlight(HomePileFlight flight, {required double layer}) {
    this.flight = flight;
    _flightLayer = layer;
  }

  void land() => flight = HomePileFlight.none;

  HomePilePose poseIn(HomePileGeometry geometry, HomePileFanPose fan) {
    final level = geometry.levelAt(depth.value);
    final fanTop = geometry.squashedAtTop(
      fan.frontTop - depth.value * fan.step - fan.scroll,
    );
    double spread(double pile, double fanned) =>
        pile + (fanned - pile) * fan.amount;
    final lift = 1 + math.min(0, y.value) / _shrinkPerLift;
    return (
      dx: x.value,
      dy: spread(-level.rise, fanTop - geometry.peek) + y.value,
      scale: spread(level.scale, 1) * lift,
      tilt: geometry.tiltFor(x.value),
      veil: spread(level.veil, 0).clamp(0.0, 1.0),
      opacity: _opacity(geometry, fan.amount),
    );
  }

  static const _shrinkPerLift = 2600;

  double _opacity(HomePileGeometry geometry, double fanAmount) {
    // O leque acende logo as abas do fundo: meio transparentes, o texto de uma
    // vaza na outra.
    final fromDepth = math.max(
      _unit(HomePileGeometry.hiddenDepth - depth.value),
      _unit(fanAmount * _fanLightUp),
    );
    // Fora do lugar o cartão aparece mesmo que a profundidade dele não apareça.
    final outside = _unit(x.value.abs() / _visibleOffset);
    final base = math.max(fromDepth, outside) * _unit(presence.value);
    final risen = _unit(y.value.abs() / geometry.leaveDistance * 2 - 1);
    final goneAside = isListed
        ? 0.0
        : _unit(x.value.abs() / geometry.turnDistance * 2 - 1);
    return base * (1 - math.max(risen, goneAside));
  }

  static const _visibleOffset = 160;
  static const _fanLightUp = 5;
}

/// O leque agora: quanto está aberto, onde fica o da frente, a distância entre
/// abas e a rolagem.
typedef HomePileFanPose = ({
  double amount,
  double frontTop,
  double step,
  double scroll,
});

double _unit(double value) => value.clamp(0.0, 1.0);
