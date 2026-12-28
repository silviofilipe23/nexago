import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../agenda/agenda_widget_snapshot.dart';
import '../agenda/athlete_agenda_providers.dart';

/// O próximo compromisso do atleta para a faixa "Seu próximo jogo" da aba
/// Jogar: a mesma regra do widget da tela inicial (o que ainda não acabou,
/// sem cancelado). `null` sem nada marcado.
final jogarNextGameProvider = Provider.autoDispose<AgendaWidgetEntry?>((ref) {
  final entries = buildAgendaWidgetEntries(
    ref.watch(athleteAgendaItemsProvider).allItems,
    now: DateTime.now(),
    limit: 1,
  );
  return entries.isEmpty ? null : entries.first;
});

/// Relógio da contagem do próximo jogo; os testes trocam por uma hora fixa.
final jogarClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
