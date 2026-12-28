import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../tournaments/domain/athlete_tournament_day_logic.dart';
import '../../../../tournaments/domain/athlete_tournament_day_providers.dart';
import '../../../../weather/application/weather_providers.dart';
import '../../../domain/agenda/agenda_card_context.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import '../../../domain/agenda/athlete_agenda_providers.dart';
import 'agenda_pass_card_face.dart';
import 'agenda_pass_card_parts.dart';
import 'agenda_pass_palette.dart';

/// Um compromisso como passe, na cor do tipo. Ocupa o espaço que o pai der.
class AgendaPassCard extends ConsumerWidget {
  const AgendaPassCard({
    super.key,
    required this.item,
    required this.deck,
    required this.now,
    this.onTap,
  });

  final AthleteAgendaItem item;

  /// Os compromissos do baralho: a linha do dia mostra os do mesmo dia.
  final List<AthleteAgendaItem> deck;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = agendaPassMoment(item, now: now);
    final data = _faceData(moment, _nextMatch(ref, moment), _rain(ref));
    final palette = agendaPassPalette(
      agendaPassKindColor(item.kind),
      style: moment == AgendaPassMoment.done
          ? AgendaPassStyle.used
          : AgendaPassStyle.issued,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    return Semantics(
      container: true,
      button: true,
      label:
          'Abrir detalhe: ${data.kindLabel}, ${data.title}, ${data.whenLabel}',
      value: _spokenDetails(data),
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AgendaPassFace(data: data, palette: palette),
      ),
    );
  }

  AgendaPassFaceData _faceData(
    AgendaPassMoment moment,
    AthleteNextMatch? nextMatch,
    AgendaRainBadge? rain,
  ) => AgendaPassFaceData(
    icon: agendaPassKindIcon(item.kind),
    kindLabel: agendaPassKindLabel(item),
    whenLabel: agendaPassWhenLabel(item, now: now),
    title: item.title,
    subtitle: _subtitle(item),
    hero: agendaPassHero(item, now: now, nextMatch: nextMatch),
    dayLine: agendaPassDayLine(item, deck: deck, now: now),
    fields: [
      for (final f in agendaPassFields(
        item,
        now: now,
        rain: rain,
        nextMatch: nextMatch,
      ))
        AgendaPassFieldSpec(f.label, f.value),
    ],
    footer: agendaPassFooter(item),
    noteIcon: _noteIcon(moment),
    isLive:
        item.kind == AthleteAgendaItemKind.tournament &&
        moment == AgendaPassMoment.live,
  );

  /// Previsão real do servidor, só na janela de 48h (fora dela nem pergunta).
  AgendaRainBadge? _rain(WidgetRef ref) {
    final rental = item.rental;
    if (rental == null || !agendaRainWindowOpen(rental, now: now)) return null;
    final forecast = ref
        .watch(bookingWeatherForecastProvider(rental.bookingId))
        .valueOrNull;
    return agendaRainBadge(
      forecast,
      game: (start: rental.startAt, end: rental.endAt),
    );
  }

  /// A próxima partida no torneio que está rolando. A chamada de quadra chega
  /// ao vivo e passa na frente.
  AthleteNextMatch? _nextMatch(WidgetRef ref, AgendaPassMoment moment) {
    final tournamentId = item.tournament?.tournamentId;
    if (tournamentId == null || moment != AgendaPassMoment.live) return null;
    final call = ref.watch(athleteCourtCallMatchProvider).valueOrNull;
    if (call != null && call.tournamentId == tournamentId) return call;
    return ref
        .watch(agendaTournamentNextMatchProvider(tournamentId))
        .valueOrNull;
  }

  IconData? _noteIcon(AgendaPassMoment moment) {
    if (item.clubSession?.pendingPayment == true) {
      return Icons.schedule_rounded;
    }
    final confirmed =
        item.kind == AthleteAgendaItemKind.clubSession ||
        item.kind == AthleteAgendaItemKind.tournament;
    return confirmed && moment == AgendaPassMoment.upcoming
        ? Icons.check_circle_outline_rounded
        : null;
  }
}

/// O subtítulo sem o que o passe já diz em outro lugar: o tipo (no topo) e a
/// quadra da reserva (nos campos).
String _subtitle(AthleteAgendaItem item) {
  final repeated = {
    agendaPassKindLabel(item).toLowerCase(),
    item.title.trim().toLowerCase(),
    ?item.rental?.courtName.trim().toLowerCase(),
  };
  return item.subtitle
      .split(' · ')
      .map((part) => part.trim())
      .where((p) => p.isNotEmpty && !repeated.contains(p.toLowerCase()))
      .join(' · ');
}

/// O resto do passe para o leitor de tela, em uma frase.
String _spokenDetails(AgendaPassFaceData data) => [
  if (data.isLive) 'Ao vivo',
  '${data.hero.eyebrow.toLowerCase()} ${data.hero.spoken}',
  if (data.subtitle.isNotEmpty) data.subtitle,
  for (final f in data.fields) '${f.label.toLowerCase()} ${f.value}',
  if (data.footer.note.isNotEmpty) data.footer.note,
  ?data.footer.badge,
].join('. ');
