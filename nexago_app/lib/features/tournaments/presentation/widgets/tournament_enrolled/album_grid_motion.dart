import 'package:flutter/material.dart';

/// Ritmo da grade do Álbum: a entrada escalonada dos blocos e o deslizar de
/// quando um deles abre.
abstract final class AlbumGridMotion {
  static const Curve curve = Cubic(0.2, 0.9, 0.25, 1);

  /// O bloco cresce e os vizinhos deslizam.
  static const Duration toggle = Duration(milliseconds: 320);

  static const Duration enter = Duration(milliseconds: 300);
  static const Duration enterStep = Duration(milliseconds: 22);

  /// Daqui em diante todos entram juntos: lista grande não vira fila.
  static const int enterMaxSteps = 10;
  static const double enterScale = 0.92;

  /// Os atletas aparecem dentro do bloco que abriu.
  static const Duration openFade = Duration(milliseconds: 200);

  static final Duration entrance = enter + enterStep * enterMaxSteps;
}

/// Um relógio só para a entrada da grade inteira. Bloco montado depois que ele
/// para (rolagem) já nasce no lugar.
class AlbumEntranceClock extends StatefulWidget {
  const AlbumEntranceClock({
    super.key,
    required this.resetKey,
    required this.builder,
  });

  /// Mudou (outra categoria): a entrada toca de novo.
  final Object resetKey;
  final Widget Function(BuildContext context, Animation<double> clock) builder;

  @override
  State<AlbumEntranceClock> createState() => _AlbumEntranceClockState();
}

class _AlbumEntranceClockState extends State<AlbumEntranceClock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: AlbumGridMotion.entrance,
  );

  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _clock.value = 1;
    } else if (_clock.isDismissed) {
      _clock.forward();
    }
  }

  @override
  void didUpdateWidget(AlbumEntranceClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey && !_reduceMotion) {
      _clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _clock);
}

/// Entrada de um bloco: aparece e cresce um pouco, na vez dele.
class AlbumEntrance extends StatelessWidget {
  const AlbumEntrance({
    super.key,
    required this.clock,
    required this.order,
    required this.child,
  });

  final Animation<double> clock;

  /// Posição na grade, a partir de zero.
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = AlbumGridMotion.entrance.inMicroseconds;
    final steps = order.clamp(0, AlbumGridMotion.enterMaxSteps);
    final begin = AlbumGridMotion.enterStep.inMicroseconds * steps / total;
    final end = begin + AlbumGridMotion.enter.inMicroseconds / total;
    final progress = clock.drive(
      CurveTween(
        curve: Interval(
          begin,
          end.clamp(begin, 1),
          curve: AlbumGridMotion.curve,
        ),
      ),
    );
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        scale: progress.drive(Tween(begin: AlbumGridMotion.enterScale, end: 1)),
        child: child,
      ),
    );
  }
}
