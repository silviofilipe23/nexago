import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/onboarding_credential_motion.dart';

/// O relógio da credencial do cadastro: anda só enquanto algo se move.
class OnboardingCredentialController extends ChangeNotifier {
  OnboardingCredentialController(TickerProvider vsync, this.motion) {
    _ticker = vsync.createTicker(_onTick);
  }

  final OnboardingCredentialMotion motion;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  bool get isRunning => _ticker.isActive;

  /// Mexe na física e acorda o relógio.
  void apply(void Function(OnboardingCredentialMotion motion) change) {
    change(motion);
    run();
    notifyListeners();
  }

  /// Segue o dedo na rolagem: repinta sem acordar o relógio.
  void nudge(void Function(OnboardingCredentialMotion motion) change) {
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
