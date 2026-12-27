import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Relógio do hub de convites: os prazos ("restam 2h20") e a janela de
/// check-in saem daqui, para a tela poder ser testada num instante fixo.
final inviteHubClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
