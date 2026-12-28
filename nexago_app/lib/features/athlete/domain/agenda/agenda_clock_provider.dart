import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Relógio da Agenda: a contagem do passe ("começa em 1h40") lê a hora daqui.
/// Os testes trocam por uma hora fixa.
final agendaClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
