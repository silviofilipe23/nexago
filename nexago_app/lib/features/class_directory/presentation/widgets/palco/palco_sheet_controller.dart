import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../imersiva/class_look.dart';

/// A folha e o conteúdo dela andam numa rolagem só: os primeiros [travel]
/// pontos levam a folha do encaixe do meio ao cheio, e daí em diante o
/// conteúdo rola. Por isso não há troca de reconhecedor no meio do gesto, e o
/// dedo que sobe a folha segue rolando sem salto.
class PalcoSheetController {
  PalcoSheetController() {
    scroll.addListener(_sync);
  }

  final ScrollController scroll = ScrollController(keepScrollOffset: false);
  late final ScrollPhysics physics = PalcoSheetPhysics(this);

  /// Folha no encaixe cheio (muda no meio do caminho entre os dois).
  final ValueNotifier<bool> full = ValueNotifier(false);

  /// O [progress] para quem desenha: só avisa quando ele muda, e não a cada
  /// ponto que o conteúdo rola com a folha já cheia. O valor na hora de
  /// construir é sempre o de [progress].
  ValueListenable<double> get progressChanges => _progress;
  final ValueNotifier<double> _progress = ValueNotifier(0);

  bool _still = false;
  bool _disposed = false;

  /// O encaixe em que a folha estava quando o do meio deixou de caber.
  bool _fullBeforeLock = true;

  /// Movimento reduzido: encaixa sem percurso.
  bool get still => _still;

  /// Altura do cabeçalho que some por baixo da régua, medida no layout.
  double headerExtent = 0;

  double _travel = 0;

  /// Distância entre os dois encaixes; zero quando só o cheio cabe na tela.
  double get travel => _travel;

  static const Duration _duration = Duration(milliseconds: 320);

  /// Menos que isto do encaixe é arredondamento.
  static const double _atRest = 0.5;

  double get offset =>
      scroll.hasClients && scroll.position.hasPixels ? scroll.offset : 0;

  /// 0 = encaixe do meio, 1 = cheio. Negativo enquanto a folha é puxada para
  /// baixo do encaixe do meio.
  double get progress => _travel <= 0 ? 1 : math.min(1, offset / _travel);

  /// Quanto o conteúdo rolou por dentro da folha cheia.
  double get scrolled => math.max(0, offset - _travel);

  /// Quem monta o palco e a folha chama antes de construir os dois, a cada
  /// layout: o palco já nasce no progresso certo. Quando a tela gira, mantém o
  /// encaixe e o que já tinha rolado, mesmo passando por uma tela em que só o
  /// cheio cabe.
  void configure({required double travel, required bool still}) {
    _still = still;
    if (travel == _travel) return;
    if (_travel > 0) _fullBeforeLock = progress > 0.5;
    final kept = scrolled;
    final stayFull = _fullBeforeLock || kept > _atRest;
    _travel = travel;
    if (scroll.hasClients && scroll.position.hasPixels) {
      scroll.position.correctPixels(stayFull ? travel + kept : 0);
    }
    // `correctPixels` não avisa, e aqui ainda é o layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) _sync();
    });
  }

  void _sync() {
    full.value = progress > 0.5;
    _progress.value = progress;
  }

  Future<void> open() => _settle(math.max(offset, _travel));

  Future<void> toggle() => _settle(full.value ? 0 : _travel);

  /// Folha cheia com a régua recém-presa e as turmas logo abaixo.
  Future<void> showClasses() => _settle(_travel + headerExtent);

  /// Folha cheia com [target] logo abaixo da régua presa.
  Future<void> reveal(BuildContext target, {double gap = 0}) {
    final box = target.findRenderObject();
    if (box == null) return open();
    final top = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    return _settle(math.max(_travel, top - gap));
  }

  Future<void> _settle(double to) async {
    if (!scroll.hasClients) return;
    final position = scroll.position;
    final target =
        to.clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    if ((position.pixels - target).abs() < _atRest) return;
    if (still) return scroll.jumpTo(target);
    return scroll.animateTo(
      target,
      duration: _duration,
      curve: ClassLook.curve,
    );
  }

  void dispose() {
    _disposed = true;
    scroll.dispose();
    full.dispose();
    _progress.dispose();
  }
}

/// Entre os dois encaixes a folha nunca para no meio; acima do cheio é a
/// rolagem elástica de sempre, que não deixa a folha descer só com o embalo.
class PalcoSheetPhysics extends BouncingScrollPhysics {
  const PalcoSheetPhysics(this.controller, {super.parent});

  final PalcoSheetController controller;

  /// Pontos por segundo a partir dos quais vale a direção do gesto, e não o
  /// encaixe mais perto.
  static const double _flick = 350;

  static final SpringDescription _spring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 420);

  @override
  PalcoSheetPhysics applyTo(ScrollPhysics? ancestor) =>
      PalcoSheetPhysics(controller, parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    final travel = controller.travel;
    final pixels = position.pixels;
    if (pixels < travel - tolerance.distance) {
      final up = velocity.abs() > _flick ? velocity > 0 : pixels > travel / 2;
      final target = up ? travel : 0.0;
      if ((pixels - target).abs() <= tolerance.distance) return null;
      if (controller.still) return _Immediate(target);
      // Passar do cheio rolaria o conteúdo; passar do meio, desgrudaria a
      // folha do lugar.
      final rising = target > pixels;
      return _StopAt(
        ScrollSpringSimulation(
          _spring,
          pixels,
          target,
          pixels < 0 ? math.max(0, velocity) : velocity,
          tolerance: tolerance,
        ),
        floor: rising ? double.negativeInfinity : target,
        ceiling: rising ? target : double.infinity,
      );
    }
    final free = super.createBallisticSimulation(position, velocity);
    return free == null || travel <= 0
        ? free
        : _StopAt(free, floor: math.min(pixels, travel));
  }
}

/// Termina ao cruzar um dos limites. O `ClampedSimulation` só segura a
/// posição: a de dentro continua, parada na tela, e a rolagem ainda ativa come
/// o próximo toque.
class _StopAt extends Simulation {
  _StopAt(
    this.inner, {
    required this.floor,
    this.ceiling = double.infinity,
  });

  final Simulation inner;
  final double floor;
  final double ceiling;

  bool _crossed(double time) {
    final x = inner.x(time);
    return x < floor || x > ceiling;
  }

  @override
  double x(double time) => inner.x(time).clamp(floor, ceiling);

  @override
  double dx(double time) => _crossed(time) ? 0 : inner.dx(time);

  @override
  bool isDone(double time) => _crossed(time) || inner.isDone(time);
}

class _Immediate extends Simulation {
  _Immediate(this.target);

  final double target;

  @override
  double x(double time) => target;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => true;
}
