/// Leituras que mais de uma peça do Pôster usa, calculadas uma vez só.
library;

import '../data/tournament_inscriptions_repository.dart';
import 'discovery_spotlight_format.dart';
import 'tournament_detail_model.dart';
import 'tournament_detail_tabs_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';
import 'tournament_match.dart';
import 'tournament_match_card_view_model.dart';
import 'tournament_matches_logic.dart';
import 'tournament_poster_models.dart';

/// A inscrição do atleta numa categoria (na fila ou não).
class PosterEntry {
  const PosterEntry({
    required this.categoryId,
    required this.isWaitlist,
    this.offer,
    this.registration,
  });

  final String categoryId;
  final bool isWaitlist;

  /// Nulo quando a categoria saiu do torneio.
  final TournamentCategoryOffer? offer;
  final UserCategoryRegistration? registration;

  /// Falta parceiro ou pagamento. Quem está na fila não tem o que concluir.
  bool get isIncomplete => !isWaitlist && (registration?.isIncomplete ?? false);
}

class PosterContext {
  PosterContext(this.input);

  final TournamentPosterInput input;

  TournamentDetail get tournament => input.tournament;
  DateTime get now => input.now;

  late final DiscoveryTournament discovery = tournament.toDiscovery();

  /// Cancelado vira `ended` no enum: só o status bruto distingue.
  late final bool isCancelled = isCancelledListing(tournament.listingStatusRaw);
  late final bool isEventToday = tournamentIsEventToday(tournament, now);

  /// Os dias do evento já passaram, mesmo que ninguém tenha concluído o
  /// torneio.
  late final bool isPast = isSpotlightPast(discovery, now);

  /// Status aceita inscrição, a abertura não é futura e o evento não passou.
  /// O prazo é à parte: ver [isDeadlineOver].
  late final bool canRegister =
      !isCancelled && !isPast && canRegisterOnSpotlight(discovery, now);

  /// O prazo declarado das inscrições já passou.
  late final bool isDeadlineOver = switch (tournament.registrationClosesAt) {
    final closesAt? => now.isAfter(closesAt),
    null => false,
  };

  /// Sem perfil resolvido ninguém é dado como apto nem como bloqueado.
  bool get isAthleteKnown => input.profileResolved && input.profile != null;

  late final Set<String> myTeamIds = athleteTeamIdsForHighlight(
    input.teamIdsByCategoryId,
  );
  late final List<TournamentMatch> matches = [
    for (final card in input.cards) card.match,
  ];
  late final Map<String, TournamentMatchCardViewModel> _cardById = {
    for (final card in input.cards) card.match.id: card,
  };

  /// Partidas do atleta no dia de hoje, jogadas ou não.
  late final List<TournamentMatchCardViewModel> myDayCards = [
    for (final match in myTournamentDayTimeline(
      matches,
      myTeamIds,
      now,
      tournamentRunningToday: isEventToday,
    ))
      if (_cardById[match.id] case final card?) card,
  ];

  late final TournamentPosterMoment moment = _momentOf();

  bool get isOver =>
      moment == TournamentPosterMoment.finished ||
      moment == TournamentPosterMoment.cancelled;

  bool get isDuringEvent =>
      moment == TournamentPosterMoment.gameDay ||
      moment == TournamentPosterMoment.running;

  /// Em quadra agora. Partida esquecida aberta em torneio encerrado não conta.
  late final List<TournamentMatch> liveMatches = isOver
      ? const []
      : liveTournamentMatches(matches);

  /// As partidas carregadas mandam; sem elas vale o contador do documento.
  int get liveCount {
    if (isOver) return 0;
    return matches.isEmpty ? tournament.liveMatchesNow : liveMatches.length;
  }

  /// Inscrições do atleta na ordem das categorias do torneio.
  late final List<PosterEntry> entries = _entriesOf();

  PosterEntry? entryFor(TournamentCategoryOffer offer) {
    for (final entry in entries) {
      if (identical(entry.offer, offer)) return entry;
    }
    return null;
  }

  /// `matches.categoryId` e inscrição legados guardam o nome da categoria.
  TournamentCategoryOffer? offerOf(String categoryId) {
    final key = categoryId.trim();
    for (final offer in tournament.categoryOffers) {
      if (offer.id == key) return offer;
    }
    for (final offer in tournament.categoryOffers) {
      if (offer.name == key) return offer;
    }
    return null;
  }

  TournamentPosterMoment _momentOf() {
    if (isCancelled) return TournamentPosterMoment.cancelled;
    if (isTournamentTerminal(tournament.status)) {
      return TournamentPosterMoment.finished;
    }
    if (isEventToday && myDayCards.any((c) => isPosterMatchPending(c.match))) {
      return TournamentPosterMoment.gameDay;
    }
    if (isEventToday || isSpotlightLive(discovery)) {
      return TournamentPosterMoment.running;
    }
    return isPast
        ? TournamentPosterMoment.finished
        : TournamentPosterMoment.upcoming;
  }

  List<PosterEntry> _entriesOf() {
    final ids = {
      ...input.registrationsByCategoryId.keys,
      for (final MapEntry(:key, :value) in input.waitlistByCategoryId.entries)
        if (value) key,
    };
    final entries = [
      for (final id in ids)
        PosterEntry(
          categoryId: id,
          isWaitlist: input.waitlistByCategoryId[id] ?? false,
          offer: offerOf(id),
          registration: input.registrationsByCategoryId[id],
        ),
    ];
    return [
      for (final offer in tournament.categoryOffers)
        ...entries.where((e) => identical(e.offer, offer)),
      ...entries.where((e) => e.offer == null),
    ];
  }
}

bool isPosterMatchPending(TournamentMatch match) =>
    !match.isCompleted && !match.isCanceled;
