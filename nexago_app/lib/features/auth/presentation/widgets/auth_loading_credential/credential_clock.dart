import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// O relógio da credencial, em ms. Parado, não custa quadro nenhum.
class CredentialClock extends ChangeNotifier {
  CredentialClock(TickerProvider vsync, {double startAt = 0})
      : _now = startAt,
        _base = startAt {
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;
  double _now;
  double _base;

  double get now => _now;

  void run() {
    if (_ticker.isActive) return;
    _base = _now;
    _ticker.start();
  }

  void stop() => _ticker.stop();

  void _onTick(Duration elapsed) {
    _now = _base + elapsed.inMicroseconds / Duration.microsecondsPerMillisecond;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
