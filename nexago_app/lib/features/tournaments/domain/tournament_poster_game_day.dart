/// O dia do jogo no Pôster: ingresso, canhoto, jogos em quadra e pódio.
library;

import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'discovery_spotlight_tournament.dart';
import 'focus/focus_campaign_ended.dart';
import 'focus/focus_views_logic.dart';
import 'tournament_detail_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_group_standings_logic.dart';
import 'tournament_match.dart';
import 'tournament_match_card_view_model.dart';
import 'tournament_match_display.dart';
import 'tournament_matches_logic.dart';
import 'tournament_podium_logic.dart';
import 'tournament_poster_context.dart';
import 'tournament_poster_format.dart';
import 'tournament_poster_models.dart';

const int _maxLiveMatches = 6;
const String _noScore = '–';
const String _undefinedOpponent = 'A definir';

/// Um jogo visto do lado do atleta.
typedef _MySide = ({
  bool isSideA,
  TournamentMatchCardTeamViewModel mine,
  TournamentMatchCardTeamViewModel opponent,
  String opponentId,
});

_MySide _mySideOf(TournamentMatchCardViewModel card, Set<String> myTeamIds) {
  final isSideA = matchSideOfAnyTeam(card.match, myTeamIds) != 'B';
  return (
    isSideA: isSideA,
    mine: isSideA ? card.teamA : card.teamB,
    opponent: isSideA ? card.teamB : card.teamA,
    opponentId: (isSideA ? card.match.teamBId : card.match.teamAId).trim(),
  );
}

/// Sem equipe no outro lado, ou com uma que não carregou (o card cai no id).
bool _isOpponentUnknown(_MySide side) =>
    side.opponentId.isEmpty ||
    side.opponent.displayName.trim() == side.opponentId;

String _opponentsLabel(_MySide side) => _isOpponentUnknown(side)
    ? _undefinedOpponent
    : posterTeamName(side.opponent.displayName);

// ── Ingresso ────────────────────────────────────────────────────────────────

PosterTicket? buildPosterTicket(PosterContext context) {
  if (context.moment != TournamentPosterMoment.gameDay) return null;
  final pending = _pendingByPriority(context);
  if (pending.isEmpty) return null;
  final card = pending.first;
  final match = card.match;
  final side = _mySideOf(card, context.myTeamIds);
  final isCalled = !match.isInProgress && match.isOnCourt;
  final isWaiting = !match.isInProgress && !isCalled;
  return PosterTicket(
    matchId: match.id,
    categoryId: match.categoryId,
    eyebrow: match.isInProgress
        ? 'Você está em quadra'
        : (isCalled ? 'Chamaram seu jogo' : 'Você joga'),
    countdown: isWaiting ? _countdown(match, context.now) : null,
    timeLabel: match.isInProgress
        ? _liveScoreLabel(match, side)
        : _timeOr(match, context.now, 'Hoje'),
    courtLabel: blankToNull(matchCourtLabelForCard(match)),
    versusLead: _versusLead(side.mine, context.input.profile?.id),
    opponentsLabel: _opponentsLabel(side),
    opponents: _isOpponentUnknown(side)
        ? const []
        : posterAvatars(side.opponent.players),
    isLive: match.isInProgress,
    lastResult: _lastResult(context),
    group: _group(context, match),
    next: pending.length > 1 ? _nextOf(pending[1], context) : null,
  );
}

/// Em quadra, depois chamada, depois pela hora; sem horário fica por último
/// (a linha do tempo já vem nessa ordem).
List<TournamentMatchCardViewModel> _pendingByPriority(PosterContext context) {
  final pending = [
    for (final card in context.myDayCards)
      if (isPosterMatchPending(card.match)) card,
  ];
  bool isCalled(TournamentMatch m) => !m.isInProgress && m.isOnCourt;
  return [
    ...pending.where((c) => c.match.isInProgress),
    ...pending.where((c) => isCalled(c.match)),
    ...pending.where((c) => !c.match.isInProgress && !isCalled(c.match)),
  ];
}

String _timeOr(TournamentMatch match, DateTime now, String fallback) =>
    blankToNull(matchTimeLabelForCard(match, reference: now)) ?? fallback;

/// "em 30 min", "agora", "atrasada 30 min".
String? _countdown(TournamentMatch match, DateTime now) =>
    countdownLabelOf(match.scheduleTime, now)?.replaceFirst('começa ', '');

String _liveScoreLabel(TournamentMatch match, _MySide side) {
  final score = matchLiveSideScore(match, sideA: side.isSideA);
  return score == null ? 'Agora' : '${score.mine} × ${score.theirs}';
}

/// "você e Bia Rocha contra": só quando o elenco reconhece o atleta.
String _versusLead(TournamentMatchCardTeamViewModel mine, String? athleteId) {
  const fallback = 'contra';
  final uids = mine.rosterUids;
  if (athleteId == null ||
      !uids.contains(athleteId) ||
      uids.length != mine.rosterNames.length) {
    return fallback;
  }
  final partners = [
    for (final (i, uid) in uids.indexed)
      if (uid != athleteId)
        if (blankToNull(mine.rosterNames[i]) case final name?) name,
  ];
  return partners.isEmpty
      ? fallback
      : '${joinWithAnd(['você', ...partners])} contra';
}

PosterTicketNext _nextOf(
  TournamentMatchCardViewModel card,
  PosterContext context,
) => PosterTicketNext(
  matchId: card.match.id,
  timeLabel: _timeOr(card.match, context.now, 'Depois'),
  detail: joinSpotlightParts([
    matchCourtLabelForCard(card.match),
    _opponentsLabel(_mySideOf(card, context.myTeamIds)),
  ]),
);

// ── Canhoto ─────────────────────────────────────────────────────────────────

PosterTicketResult? _lastResult(PosterContext context) {
  final played = [
    for (final card in context.myDayCards)
      if (card.match.isCompleted) card,
  ]..sort((a, b) => compareMatchesChronologicallyDesc(a.match, b.match));
  if (played.isEmpty) return null;
  final card = played.first;
  final match = card.match;
  final side = _mySideOf(card, context.myTeamIds);
  final (outcome, tone) = switch (matchTeamAWon(match)) {
    null => ('Encerrado', SpotlightTone.muted),
    final teamAWon when teamAWon == side.isSideA => (
      'Vitória',
      SpotlightTone.win,
    ),
    _ => ('Derrota', SpotlightTone.live),
  };
  final time = blankToNull(
    matchTimeLabelForCard(match, reference: context.now),
  );
  return PosterTicketResult(
    matchId: match.id,
    title: time == null ? outcome : '$outcome às $time',
    tone: tone,
    score: _finalScore(match, isSideA: side.isSideA),
    opponentsLabel: _opponentsLabel(side),
  );
}

/// "21 × 17" num set só, "2 × 1" em sets.
String _finalScore(TournamentMatch match, {required bool isSideA}) {
  final sets = matchDisplaySets(match);
  final (int, int)? score = switch (sets) {
    [] => _rawScore(match),
    [final only] => (only.a, only.b),
    _ => setsWonCountForMatch(match),
  };
  if (score == null) return 'Sem placar';
  final (a, b) = score;
  return isSideA ? '$a × $b' : '$b × $a';
}

/// Placar legado lançado só como contagem ("2" e "1").
(int, int)? _rawScore(TournamentMatch match) {
  final a = int.tryParse(match.resultA.trim());
  final b = int.tryParse(match.resultB.trim());
  return a == null || b == null ? null : (a, b);
}

/// `poolId` só é único dentro da categoria. Sem jogo encerrado no grupo a
/// classificação é só a ordem da lista, e anunciar posição seria inventar.
PosterTicketGroup? _group(PosterContext context, TournamentMatch match) {
  final poolId = match.poolId.trim();
  if (!match.isPoolMatch || match.isKingOfBeach || poolId.isEmpty) return null;
  final hasResult = context.matches.any(
    (m) =>
        m.categoryId == match.categoryId &&
        m.poolId.trim() == poolId &&
        m.isCompleted,
  );
  if (!hasResult) return null;
  final rank = focusCampaignSummaryOf(
    matches: context.matches,
    categoryId: match.categoryId,
    myTeamIds: context.myTeamIds,
  ).groupRank;
  if (rank == null) return null;
  final offer = context.offerOf(match.categoryId);
  return PosterTicketGroup(
    categoryId: match.categoryId,
    poolId: poolId,
    title: poolLabelForId(poolId),
    rankLabel: '${focusCampaignRankLabel(rank)} lugar',
    caption: offer == null ? null : _qualifiersCaption(offer),
  );
}

/// Só quando a vaga sai do próprio grupo e existe fase seguinte.
String? _qualifiersCaption(TournamentCategoryOffer offer) {
  final count = offer.qualifiersPerGroup;
  final isRoundRobin =
      tournamentCategoryFormatName(offer) == bracketFormatLabel('round robin');
  if (offer.overallQualifiers != 0 ||
      offer.extraQualifiers != 0 ||
      count < 1 ||
      isRoundRobin) {
    return null;
  }
  return count == 1 ? 'passa 1 por grupo' : 'passam $count por grupo';
}

// ── Ao vivo agora ───────────────────────────────────────────────────────────

/// As partidas do atleta primeiro. Rodada King of the Court fica de fora: não
/// tem dois lados para mostrar.
List<PosterLiveMatch> buildPosterLiveMatches(PosterContext context) {
  final cardById = {
    for (final card in context.input.cards) card.match.id: card,
  };
  final duels = [
    for (final match in context.liveMatches)
      if (match.isDuel)
        if (cardById[match.id] case final card?) card,
  ];
  bool isMine(TournamentMatchCardViewModel card) =>
      matchInvolvesAnyTeam(card.match, context.myTeamIds);
  return [
    for (final card in [
      ...duels.where(isMine),
      ...duels.where((card) => !isMine(card)),
    ].take(_maxLiveMatches))
      _liveMatch(context, card, isMine: isMine(card)),
  ];
}

PosterLiveMatch _liveMatch(
  PosterContext context,
  TournamentMatchCardViewModel card, {
  required bool isMine,
}) {
  final match = card.match;
  final score = matchLiveSideScore(match, sideA: true);
  return PosterLiveMatch(
    matchId: match.id,
    categoryId: match.categoryId,
    courtLabel: matchCourtLabelForCard(match),
    phaseLine: joinSpotlightParts([
      context.offerOf(match.categoryId)?.name,
      _phaseLabel(match, context.matches),
    ]),
    teamA: posterTeamName(card.teamA.displayName),
    teamB: posterTeamName(card.teamB.displayName),
    scoreA: score == null ? _noScore : '${score.mine}',
    scoreB: score == null ? _noScore : '${score.theirs}',
    isMine: isMine,
  );
}

/// "Grupo A", "Quartas de final", "Final".
String _phaseLabel(TournamentMatch match, List<TournamentMatch> matches) {
  if (match.isPoolMatch && !match.isKingOfBeach) {
    return poolLabelForId(match.poolId);
  }
  if (match.matchType.trim().toLowerCase() != 'knockout') {
    return matchRoundLabel(match);
  }
  // Só o rótulo com a contagem da rodada sabe a fase do mata-mata genérico, e
  // ele vem em caixa alta.
  final label = matchPhaseDisplayLabel(
    match,
    categoryMatches: filterMatchesByCategory(matches, match.categoryId),
  );
  return label.isEmpty ? label : label[0] + label.substring(1).toLowerCase();
}

// ── Pódio ───────────────────────────────────────────────────────────────────

/// Categoria com final decidida já sobe ao pódio com o evento no ar: o
/// resultado não fica refém de o organizador encerrar o torneio (a regra de
/// `tournamentPodiumAvailable`).
List<PosterPodiumEntry> buildPosterPodium(PosterContext context) {
  final hasPodium = switch (context.moment) {
    TournamentPosterMoment.gameDay ||
    TournamentPosterMoment.running ||
    TournamentPosterMoment.finished => true,
    TournamentPosterMoment.upcoming ||
    TournamentPosterMoment.cancelled => false,
  };
  if (!hasPodium) return const [];
  final podiums = tournamentPodiumsByCategory(
    categories: context.tournament.categoryOffers,
    cards: context.input.cards,
  );
  return [
    for (final podium in podiums)
      if (podium.places.where((p) => p.place == 1).firstOrNull
          case final champion?)
        PosterPodiumEntry(
          categoryId: podium.categoryId,
          categoryName: podium.categoryName,
          championLabel: posterTeamName(champion.teamName),
          players: posterAvatars(champion.players),
        ),
  ];
}
