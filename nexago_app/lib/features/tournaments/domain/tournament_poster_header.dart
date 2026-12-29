/// Capa, "quando e onde" e endereço do Pôster.
library;

import 'package:intl/intl.dart';

import '../../../core/sports/sport_catalog.dart';
import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'tournament_detail_logic.dart';
import 'tournament_detail_model.dart';
import 'tournament_discovery_labels.dart';
import 'tournament_listing_status.dart';
import 'tournament_poster_context.dart';
import 'tournament_poster_models.dart';

/// O que o mapper grava quando o documento não tem local, cidade ou
/// data.
const String _unknownVenue = 'Local a confirmar';
const String _unknownCity = 'Cidade a confirmar';
const String _unknownDate = 'Data a confirmar';
const String _underwayLabel = 'Em andamento';
const String _closedLabel = 'Inscrições encerradas';

/// Acima disso os dias da semana dão a volta e não dizem nada.
const int _maxWeekdaySpan = 7;

PosterHeader buildPosterHeader(PosterContext context) {
  final tournament = context.tournament;
  final status = _statusOf(context);
  final liveCount = context.liveCount;
  return PosterHeader(
    title: tournament.name,
    sport: tournament.sport,
    coverUrl: tournament.imageUrl,
    eyebrow: _eyebrow(tournament),
    statusLabel: status.label,
    statusTone: status.tone,
    statusPulses: liveCount > 0,
    barSubtitle: _isUnderway(context)
        ? joinSpotlightParts([
            _underwayLabel,
            if (liveCount > 0) liveMatchesLabel(liveCount),
          ])
        : null,
    dimmed: context.isCancelled,
    reviewBadge: context.input.reviewBadge,
  );
}

/// Inscrição que fecha no próprio dia ainda está aberta de manhã: sem jogo em
/// quadra nem partida do atleta, o que vale anunciar é a inscrição.
bool _isUnderway(PosterContext context) =>
    context.moment == TournamentPosterMoment.gameDay ||
    (context.moment == TournamentPosterMoment.running &&
        (context.liveCount > 0 ||
            !context.canRegister ||
            context.isDeadlineOver));

SpotlightStatus _statusOf(PosterContext context) {
  final tournament = context.tournament;
  if (context.isCancelled) {
    return (label: 'Cancelado', tone: SpotlightTone.live);
  }
  if (_isUnderway(context)) {
    return (label: _underwayLabel, tone: SpotlightTone.live);
  }
  if (!context.isOver &&
      isRegistrationListingClosed(tournament.listingStatusRaw)) {
    return (
      label: tournamentStatusLabelFromRaw(
        status: tournament.status,
        listingStatusRaw: tournament.listingStatusRaw,
      ),
      tone: SpotlightTone.muted,
    );
  }
  // O status segue `open` depois do prazo e do próprio evento.
  final isLapsed = context.isOver
      ? !isTournamentTerminal(tournament.status)
      : context.canRegister && context.isDeadlineOver;
  if (isLapsed) return (label: _closedLabel, tone: SpotlightTone.muted);
  return tournamentSpotlightStatus(context.discovery, context.now);
}

String _eyebrow(TournamentDetail tournament) => joinSpotlightParts([
  SportCatalog.resolve(tournament.sport)?.label,
  _stageLabel(tournament),
]).toUpperCase();

/// "2ª etapa" ou o nome dela; nulo fora de liga.
String? _stageLabel(TournamentDetail tournament) {
  final isStage =
      blankToNull(tournament.leagueId) != null ||
      blankToNull(tournament.leagueStageId) != null;
  if (!isStage) return null;
  final order = tournament.leagueStageOrder;
  return blankToNull(tournament.leagueStageName) ??
      (order != null && order > 0 ? '$orderª etapa' : null);
}

// ── Quando e onde ───────────────────────────────────────────────────────────

PosterFacts buildPosterFacts(PosterContext context) => PosterFacts(
  dateTitle: _dateTitle(_eventDays(context.tournament)),
  dateSubtitle: _dateSubtitle(context),
  placeTitle: context.tournament.location,
  placeSubtitle: _knownCity(context.tournament),
);

PosterVenue buildPosterVenue(PosterContext context) {
  final tournament = context.tournament;
  return PosterVenue(
    title: blankToNull(tournament.locationAddress) ?? tournament.location,
    subtitle: _knownCity(tournament),
    mapsQuery: _hasKnownPlace(tournament)
        ? tournamentMapsQuery(tournament)
        : '',
  );
}

/// Buscar "Local a confirmar" no mapa não leva a lugar nenhum.
bool _hasKnownPlace(TournamentDetail tournament) =>
    _knownCity(tournament) != null ||
    [tournament.locationAddress, tournament.location].any((place) {
      final text = blankToNull(place);
      return text != null && text != _unknownVenue;
    });

String? _knownCity(TournamentDetail tournament) {
  final city = blankToNull(tournament.city);
  return city == _unknownCity ? null : city;
}

/// Primeiro e último dia, no calendário, e quantos dias dura.
typedef _EventDays = ({DateTime first, DateTime last, int count});

_EventDays _eventDays(TournamentDetail tournament) {
  final first = tournamentEventDateLocal(tournament.startDate);
  final end = tournamentEventDateLocal(
    tournament.endDate ?? tournament.startDate,
  );
  final last = end.isBefore(first) ? first : end;
  return (first: first, last: last, count: _daysBetween(first, last) + 1);
}

/// Dias de calendário, imune a horário de verão.
int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// "16 e 17 jan": os dias do torneio, como na capa do Pôster. Sem data no
/// documento o mapper põe o dia de hoje em `startDate`; vale o rótulo dele.
String tournamentDaysTitle(TournamentDetail tournament) =>
    tournament.dateLabel.trim() == _unknownDate
    ? _unknownDate
    : _dateTitle(_eventDays(tournament));

String _dateTitle(_EventDays days) {
  final (:first, :last, :count) = days;
  final lastLabel = '${last.day} ${tournamentShortMonth(last.month)}';
  if (count == 1) return lastLabel;
  if (first.month != last.month || first.year != last.year) {
    return '${first.day} ${tournamentShortMonth(first.month)} a $lastLabel';
  }
  return '${first.day} ${count == 2 ? 'e' : 'a'} $lastLabel';
}

String _dateSubtitle(PosterContext context) {
  final days = _eventDays(context.tournament);
  final weekdays = _weekdays(days);
  if (context.isCancelled) return weekdays;

  final today = tournamentEventDateLocal(context.now);
  if (today.isAfter(days.last)) {
    final ago = _daysBetween(days.last, today);
    return ago == 1 ? 'terminou ontem' : 'terminou há $ago dias';
  }
  if (context.moment == TournamentPosterMoment.finished) {
    return today == days.last ? 'terminou hoje' : weekdays;
  }
  if (!today.isBefore(days.first)) {
    final current = _daysBetween(days.first, today) + 1;
    return days.count == 1 ? 'hoje' : 'hoje, dia $current de ${days.count}';
  }
  final countdown = tournamentSpotlightCountdown(
    context.discovery,
    context.now,
  );
  return [
    weekdays,
    countdown,
  ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
}

/// "sáb", "sáb e dom", "sex a dom"; vazio quando dura mais de uma semana.
String _weekdays(_EventDays days) {
  if (days.count > _maxWeekdaySpan) return '';
  final first = _weekday(days.first);
  if (days.count == 1) return first;
  return '$first ${days.count == 2 ? 'e' : 'a'} ${_weekday(days.last)}';
}

String _weekday(DateTime day) =>
    DateFormat('EEE', 'pt_BR').format(day).replaceAll('.', '').toLowerCase();
