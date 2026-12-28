import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../domain/arena_club_session.dart';
import '../../../domain/club_session_schedule.dart';

/// Reconstrói só os textos de tempo, e só quando um deles muda.
///
/// O `RebuildAt` do core dispara uma vez, num instante dado por quem está em
/// volta. Aqui cada disparo marca o seguinte, e a volta do segundo plano
/// acerta a hora na chegada: com o aparelho dormindo o timer não corre.
class ClubSessionClock extends StatefulWidget {
  const ClubSessionClock({
    super.key,
    required this.session,
    required this.builder,
    this.clock = DateTime.now,
  });

  final ArenaClubSession session;
  final Widget Function(BuildContext context, DateTime now) builder;

  /// Fonte do "agora", injetável para teste.
  final DateTime Function() clock;

  @override
  State<ClubSessionClock> createState() => _ClubSessionClockState();
}

class _ClubSessionClockState extends State<ClubSessionClock> {
  /// Timer adiantado por arredondamento não vira laço apertado.
  static const _minDelay = Duration(milliseconds: 1);

  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _tick);
    _schedule();
  }

  @override
  void didUpdateWidget(ClubSessionClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    final now = widget.clock();
    final delay =
        clubSessionNextChange(widget.session, now: now).difference(now);
    _timer = Timer(delay < _minDelay ? _minDelay : delay, _tick);
  }

  void _tick() {
    if (!mounted) return;
    setState(() {});
    _schedule();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.clock());
}
