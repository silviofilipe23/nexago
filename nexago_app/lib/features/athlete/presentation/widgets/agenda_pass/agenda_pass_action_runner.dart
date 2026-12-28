import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/formatting/app_date_format.dart';
import '../../../../../core/links/open_external_url.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../../arenas/data/pelada_live_draft_store.dart';
import '../../../../arenas/domain/arena_list_item.dart';
import '../../../../arenas/domain/arenas_providers.dart';
import '../../../../arenas/domain/booking_story.dart';
import '../../../../arenas/presentation/booking_result_page.dart';
import '../../../../arenas/presentation/booking_story_page.dart';
import '../../../../arenas/presentation/lancar_placar/lancar_placar_page.dart';
import '../../../domain/agenda/agenda_card_context.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import '../../class_story_page.dart';
import 'agenda_item_navigation.dart';

/// Nome que a reserva traz quando o documento não diz a arena.
const _genericArenaName = 'Arena';

/// Quanto o toque espera pelo cadastro da arena (endereço do mapa) antes de
/// seguir só com o nome.
const _arenaLookupTimeout = Duration(seconds: 2);

/// O nome da reserva; se ela só diz "Arena", o do cadastro ([managedName]).
String agendaRentalArenaName(
  AthleteAgendaRentalPayload rental, {
  String? managedName,
}) {
  final own = rental.arenaName.trim();
  if (own.isNotEmpty && own != _genericArenaName) return own;
  final managed = managedName?.trim() ?? '';
  return managed.isEmpty ? _genericArenaName : managed;
}

/// O que o story, o pós-jogo e o placar precisam saber da reserva.
BookingStoryArgs agendaRentalStoryArgs(
  AthleteAgendaRentalPayload rental, {
  required String arenaName,
}) {
  final hm = DateFormat('HH:mm', 'pt_BR');
  return BookingStoryArgs(
    bookingId: rental.bookingId,
    arenaName: arenaName,
    courtName: rental.courtName,
    dateKey: calendarDateKey(rental.startAt),
    arenaId: rental.arenaId,
    startTime: hm.format(rental.startAt),
    endTime: hm.format(rental.endAt),
  );
}

/// Executa a ação de um passe (ou de uma linha da folha). Ação que não se
/// aplica ao tipo do compromisso não faz nada.
Future<void> runAgendaPassAction(
  BuildContext context,
  WidgetRef ref,
  AthleteAgendaItem item,
  AgendaPassActionKind kind,
) async {
  switch (kind) {
    case AgendaPassActionKind.openDetail:
      openAgendaItemDetail(context, item);
    case AgendaPassActionKind.pay:
      // Reserva e Clubinho se pagam dentro do próprio detalhe.
      if (item.rental != null || item.clubSession != null) {
        openAgendaItemDetail(context, item);
      }
    case AgendaPassActionKind.directions:
      await _openDirections(context, ref, item);
    case AgendaPassActionKind.addToCalendar:
      await _openCalendar(context, ref, item);
    case AgendaPassActionKind.postBookingStory:
      await _withStoryArgs(context, ref, item, openBookingStory);
    case AgendaPassActionKind.postResultStory:
      await _withStoryArgs(context, ref, item, openBookingResult);
    case AgendaPassActionKind.postClassStory:
      final entry = item.classSession?.entry;
      if (entry != null) await openClassStory(context, entry);
    case AgendaPassActionKind.scoreLive:
    case AgendaPassActionKind.continueScoring:
      await _openScore(context, ref, item, LancarPlacarMode.live);
    case AgendaPassActionKind.scoreTyped:
    case AgendaPassActionKind.launchScore:
      await _openScore(context, ref, item, LancarPlacarMode.typed);
    case AgendaPassActionKind.tournamentBracket:
      final tournament = item.tournament;
      if (tournament != null) openAgendaTournamentBracket(context, tournament);
    case AgendaPassActionKind.tournamentDetail:
      final tournament = item.tournament;
      if (tournament != null) {
        openAgendaTournamentDetail(context, tournament.tournamentId);
      }
  }
}

Future<void> _openDirections(
  BuildContext context,
  WidgetRef ref,
  AthleteAgendaItem item,
) async {
  final rental = item.rental;
  final arena = await _arenaOf(ref, rental?.arenaId);
  if (!context.mounted) return;
  final address = arena?.addressLine?.trim() ?? '';
  final venue = rental == null
      ? agendaItemVenueName(item)
      : agendaRentalArenaName(rental, managedName: arena?.name);
  // Procurar só por "Arena" abriria um mapa qualquer.
  final known =
      venue != null && (venue != _genericArenaName || address.isNotEmpty);
  await _openLink(
    context,
    known ? agendaRentalMapsUrl(arenaName: venue, addressLine: address) : null,
    'Não foi possível abrir o mapa.',
  );
}

Future<void> _openCalendar(
  BuildContext context,
  WidgetRef ref,
  AthleteAgendaItem item,
) async {
  final rental = item.rental;
  final String? url;
  if (rental == null) {
    url = agendaItemCalendarUrl(item);
  } else {
    final name = await _resolveArenaName(ref, rental);
    if (!context.mounted) return;
    url = agendaRentalCalendarUrl(rental, arenaName: name);
  }
  await _openLink(context, url, 'Não foi possível abrir o calendário.');
}

Future<void> _openLink(
  BuildContext context,
  String? url,
  String failure,
) async {
  final opened = url != null && await openExternalUrl(url);
  if (!opened && context.mounted) {
    showAppSnackBar(context, failure, isError: true);
  }
}

Future<void> _withStoryArgs(
  BuildContext context,
  WidgetRef ref,
  AthleteAgendaItem item,
  Future<void> Function(BuildContext context, BookingStoryArgs args) open,
) async {
  final rental = item.rental;
  if (rental == null) return;
  final name = await _resolveArenaName(ref, rental);
  if (!context.mounted) return;
  await open(context, agendaRentalStoryArgs(rental, arenaName: name));
}

Future<void> _openScore(
  BuildContext context,
  WidgetRef ref,
  AthleteAgendaItem item,
  LancarPlacarMode mode,
) async {
  final rental = item.rental;
  if (rental == null) return;
  // O botão pode sair da tela enquanto o placar está aberto (o passe virou):
  // o contêiner continua valendo, o `ref` dele não.
  final container = ProviderScope.containerOf(context, listen: false);
  await _withStoryArgs(
    context,
    ref,
    item,
    (context, args) => openLancarPlacar(context, args, mode: mode),
  );
  container.invalidate(peladaLiveDraftProvider(rental.bookingId));
}

/// Só consulta o cadastro quando a reserva não traz o nome da arena.
Future<String> _resolveArenaName(
  WidgetRef ref,
  AthleteAgendaRentalPayload rental,
) async {
  final own = agendaRentalArenaName(rental);
  if (own != _genericArenaName) return own;
  final arena = await _arenaOf(ref, rental.arenaId);
  return agendaRentalArenaName(rental, managedName: arena?.name);
}

/// Cadastro da arena, ou `null` se não chegar a tempo: o link sai só com o
/// nome.
Future<ArenaListItem?> _arenaOf(WidgetRef ref, String? arenaId) async {
  if (arenaId == null || arenaId.isEmpty) return null;
  // `read` num provider autoDispose sem ouvinte seria descartado no meio.
  final sub = ref.listenManual(arenaByIdProvider(arenaId).future, (_, _) {});
  try {
    return await sub.read().timeout(_arenaLookupTimeout);
  } on Object catch (error) {
    debugPrint('agenda: arena $arenaId sem cadastro para o link ($error)');
    return null;
  } finally {
    sub.close();
  }
}
