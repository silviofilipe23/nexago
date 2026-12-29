import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fonte do "agora" da tela de condições, injetável para teste.
final registrationSpotClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
