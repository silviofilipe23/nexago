import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/credential_hanging_motion.dart';

/// O relógio de uma credencial pendurada: anda só enquanto algo se move.
class CredentialMotionController<M extends CredentialHangingMotion>
    extends ChangeNotifier {
  CredentialMotionController(TickerProvider vsync, this.motion) {
    _ticker = vsync.createTicker(_onTick);
  }

  final M motion;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  bool get isRunning => _ticker.isActive;

  /// Mexe na física e acorda o relógio.
  void apply(void Function(M motion) change) {
    change(motion);
    run();
    notifyListeners();
  }

  /// Segue o dedo na rolagem: repinta sem acordar o relógio.
  void nudge(void Function(M motion) change) {
    change(motion);
    notifyListeners();
  }

  void run() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final step = elapsed - _last;
    _last = elapsed;
    motion.advance(step.inMicroseconds / Duration.microsecondsPerMillisecond);
    if (motion.isResting) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
