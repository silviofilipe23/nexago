import 'package:flutter/foundation.dart';

import '../../../../../core/location/br_locations_data.dart';
import '../../../../../core/profiles/app_user_profile.dart';
import '../../../../../core/text/safe_display_text.dart';
import '../../podium/podium_match_reading.dart';
import '../../tournament_detail_model.dart';
import '../../tournament_enrolled_athletes_logic.dart'
    show enrolledAthleteLevelLabel;
import '../../tournament_match.dart';
import '../../tournament_match_card_view_model.dart';
import '../tournament_prediction_entry.dart';
import '../tournament_predictions_logic.dart';
import 'prediction_ranking_view.dart';

const _unnamedPerson = 'Atleta';
const _unknownInitials = '?';

/// Uma pessoa com lugar no ranking e o que se sabe dos palpites dela.
@immutable
class PredictionPlace {
  const PredictionPlace({
    required this.person,
    required this.profile,
    required this.picks,
    required this.rank,
    required this.delta,
    required this.points,
    required this.hits,
    required this.decided,
    required this.inPlay,
    required this.isViewer,
  });

  final PredictionRankingPerson person;

  /// Nulo quando o perfil não carregou ou não existe.
  final AppUserProfile? profile;

  /// Partida → equipe escolhida.
  final Map<String, String> picks;
  final int rank;
  final int? delta;
  final int points;
  final int hits;

  /// Palpites em partidas com resultado.
  final int decided;

  /// Palpites em partidas ainda sem resultado, fora as canceladas.
  final int inPlay;
  final bool isViewer;

  String? pickFor(String matchId) => picks[matchId];
}

/// Os dados do ranking já cruzados: a base da tela e da folha de cada pessoa.
@immutable
class PredictionRankingBoard {
  const PredictionRankingBoard({
    required this.tournament,
    required this.places,
    required this.viewer,
    required this.viewerProfile,
    required this.allMatches,
    required this.cards,
    required this.matchesLoaded,
  });

  final TournamentDetail? tournament;

  /// Na ordem canônica do ranking.
  final List<PredictionPlace> places;

  /// O lugar de quem olha; nulo para quem não palpitou ou não entrou na conta.
  final PredictionPlace? viewer;
  final AppUserProfile? viewerProfile;

  /// Todas as partidas do torneio: a fase de uma sai da distância às outras.
  final List<TournamentMatch> allMatches;

  /// Só as partidas palpitáveis.
  final List<TournamentMatchCardViewModel> cards;

  /// `false` quando a leitura das partidas falhou: aí nada se afirma sobre
  /// partida aberta ou acerto.
  final bool matchesLoaded;

  int get decidedCount =>
      cards.where((card) => isDecidedMatch(card.match)).length;

  int get liveCount => cards.where((card) => card.match.isInProgress).length;

  /// Partidas abertas em que quem olha ainda não palpitou.
  int get openForViewer => unpickedOpenPredictionCount(
    cards: cards,
    draftPicks: viewer?.picks ?? const {},
  );

  PredictionRankingPhase get phase {
    // Sem ninguém não há classificação a mostrar, com ou sem resultado.
    if (places.isEmpty) return PredictionRankingPhase.lineup;
    final started = cards.isEmpty
        ? places.any((place) => place.points > 0 || place.delta != null)
        : decidedCount > 0;
    return started
        ? PredictionRankingPhase.standings
        : PredictionRankingPhase.lineup;
  }

  PredictionPlace? placeOf(String userId) {
    for (final place in places) {
      if (place.person.userId == userId) return place;
    }
    return null;
  }

  /// "Masculino Intermediário, Grupo B".
  String whereLabel(TournamentMatch match) {
    final offers = tournament?.categoryOffers ?? const [];
    final category = [
      for (final offer in offers)
        if (offer.id == match.categoryId) offer.name.trim(),
    ].firstOrNull;
    final phase = podiumPhaseOf(match, [
      for (final other in allMatches)
        if (other.categoryId == match.categoryId) other,
    ]).label;
    return [
      if (category != null && category.isNotEmpty) category,
      phase,
    ].join(', ');
  }
}

/// Partida com vencedor: é o que o servidor pontua.
bool isDecidedMatch(TournamentMatch match) =>
    match.isCompleted && (match.winnerId?.trim() ?? '').isNotEmpty;

/// Cruza ranking, partidas e perfis.
///
/// [cards] nulo quando as partidas não puderam ser lidas. [viewerEntry] só
/// serve se o ranking lido ainda não trouxer quem olha: ele é relido a cada
/// palpite salvo, e a entrada avulsa não.
PredictionRankingBoard buildPredictionRankingBoard({
  required List<TournamentPredictionEntry> entries,
  required List<TournamentMatchCardViewModel>? cards,
  Map<String, AppUserProfile> profiles = const {},
  TournamentDetail? tournament,
  String? viewerId,
  TournamentPredictionEntry? viewerEntry,
}) {
  final viewerUid = viewerId?.trim() ?? '';
  final everyone = _withViewer(entries, viewerUid, viewerEntry);
  final predictable = predictableMatchCards(cards ?? const []);
  final places = _placesOf(
    everyone,
    profiles: profiles,
    matches: [for (final card in predictable) card.match],
    viewerUid: viewerUid,
  );
  return PredictionRankingBoard(
    tournament: tournament,
    places: places,
    viewer: places.where((place) => place.isViewer).firstOrNull,
    viewerProfile: profiles[viewerUid],
    allMatches: [for (final card in cards ?? const []) card.match],
    cards: predictable,
    matchesLoaded: cards != null,
  );
}

List<TournamentPredictionEntry> _withViewer(
  List<TournamentPredictionEntry> entries,
  String viewerUid,
  TournamentPredictionEntry? viewerEntry,
) {
  if (viewerEntry == null || viewerEntry.userId != viewerUid) return entries;
  if (viewerEntry.picks.isEmpty) return entries;
  if (entries.any((entry) => entry.userId == viewerUid)) return entries;
  return [...entries, viewerEntry];
}

List<PredictionPlace> _placesOf(
  List<TournamentPredictionEntry> entries, {
  required Map<String, AppUserProfile> profiles,
  required List<TournamentMatch> matches,
  required String viewerUid,
}) {
  final entryById = {for (final entry in entries) entry.userId: entry};
  final contested = [
    for (final match in matches)
      if (!match.isCanceled) match,
  ];
  final rows = buildPredictionLeaderboard(
    entries,
    profiles: profiles,
    matches: matches,
    currentUserId: viewerUid,
  );
  return [
    for (final row in rows)
      _placeOf(row, entryById[row.entry.entityId], contested, profiles),
  ];
}

PredictionPlace _placeOf(
  PredictionLeaderboardRow row,
  TournamentPredictionEntry? entry,
  List<TournamentMatch> contested,
  Map<String, AppUserProfile> profiles,
) {
  final userId = row.entry.entityId;
  final stats = predictionStatsOf(entry, contested, const []);
  return PredictionPlace(
    person: predictionPersonOf(userId, profiles[userId]),
    profile: profiles[userId],
    picks: entry?.picks ?? const {},
    rank: row.entry.rank,
    delta: row.delta,
    points: row.entry.points,
    hits: stats.hits,
    decided: stats.decided,
    inPlay: stats.pending,
    isViewer: row.entry.isCurrentUser,
  );
}

/// Apelido, senão o nome. O e-mail, último recurso de `appUserDisplayName`,
/// fica de fora: o ranking é público.
PredictionRankingPerson predictionPersonOf(
  String userId,
  AppUserProfile? profile,
) {
  final readable =
      readableNicknameCandidate(profile?.nickname) ??
      readableNameCandidate(profile?.fullName);
  final name = readable == null ? _unnamedPerson : sanitizeUtf16(readable);
  return PredictionRankingPerson(
    userId: userId,
    name: name,
    firstName: name.split(RegExp(r'\s+')).first,
    initials: readable == null
        ? _unknownInitials
        : initialsFromDisplayName(name),
    photoUrl: appUserProfilePhotoUrl(profile),
  );
}

/// Nível no esporte do torneio e cidade. Vazio em perfil privado.
List<String> predictionPersonFacts(
  AppUserProfile? profile, {
  required String sport,
}) {
  if (profile == null || profile.isProfilePrivate) return const [];
  final level = enrolledAthleteLevelLabel(profile, sport: sport);
  // Perfil antigo guarda "Goiânia · GO" ou "Goiânia - GO" num campo só.
  final city = BrLocationsData.parseLegacyLocation(
    profile.city ?? '',
  ).city.replaceFirst(RegExp(r'[\s,/-]+$'), '');
  return [?level, if (city.isNotEmpty) city];
}
