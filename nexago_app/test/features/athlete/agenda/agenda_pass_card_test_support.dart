import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/location/user_location_snapshot.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_providers.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/weather/application/weather_providers.dart';
import 'package:nexago_app/features/weather/domain/weather_models.dart';

/// O que o passe e o baralho leem ao vivo, sem Firebase.
List<Override> agendaPassOverrides({
  BookingWeatherForecast? forecast,
  void Function(String bookingId)? onForecastRead,
  AthleteNextMatch? nextMatch,
  AthleteNextMatch? courtCall,
  int freeArenas = 0,
  bool friendlyMatchEnabled = true,
}) => [
  bookingWeatherForecastProvider.overrideWith((ref, id) async {
    onForecastRead?.call(id);
    return forecast;
  }),
  agendaTournamentNextMatchProvider.overrideWith((ref, id) async => nextMatch),
  athleteCourtCallMatchProvider.overrideWith((ref) => Stream.value(courtCall)),
  friendlyMatchConfigProvider.overrideWith(
    (ref) => Stream.value(FriendlyMatchConfig(enabled: friendlyMatchEnabled)),
  ),
  myBookingsNearbyTodayProvider.overrideWith(
    (ref) async => MyBookingsNearbySnapshot(
      totalAvailableToday: freeArenas,
      topArenas: const [],
      rankedArenas: const [],
      slotFilters: ArenaSearchSlotFilters(
        date: DateTime(2027, 1, 12),
        requestedTime: const TimeOfDay(hour: 17, minute: 20),
      ),
      userLocation: const UserLocationSnapshot(source: UserLocationSource.gps),
    ),
  ),
];

/// Tempo seco às 19h.
const agendaPassDryForecast = BookingWeatherForecast(
  hours: [WeatherHour(time: '19:00', probability: 5)],
);

const agendaPassRainForecast = BookingWeatherForecast(
  hours: [WeatherHour(time: '19:00', probability: 80)],
);

AthleteNextMatch agendaPassNextMatch({
  String tournamentId = 'open-verao',
  bool courtCall = false,
  DateTime? at,
}) => AthleteNextMatch(
  tournamentId: tournamentId,
  tournamentName: 'Open de Verão',
  isCourtCall: courtCall,
  match: TournamentMatch(
    id: 'm1',
    tournamentId: tournamentId,
    categoryId: 'misto-b',
    round: 1,
    matchType: 'Fase de grupos',
    poolId: '',
    teamAId: 'team-me',
    teamBId: 'team-other',
    status: TournamentMatchStatus.scheduled,
    resultA: '',
    resultB: '',
    isGroupMatch: false,
    matchNumber: 1,
    queueStatus: courtCall ? 'on_court' : '',
    courtName: '1',
    scheduleTime: at,
  ),
);

/// Desafio, que o apoio comum não tem.
AthleteAgendaItem agendaPassChallenge(String id, DateTime start) =>
    AthleteAgendaItem(
      id: id,
      kind: AthleteAgendaItemKind.challenge,
      startsAt: start,
      endsAt: start.add(const Duration(hours: 1)),
      title: 'Desafio com Bruno Reis',
      subtitle: 'Ranking geral',
      statusLabel: 'PENDENTE',
      accentColor: athleteAgendaChallengeAccent,
      challenge: AthleteAgendaChallengePayload(challengeId: id),
    );
