/// As páginas de etapa: aberta, encerrada e prevista.
library;

import '../discovery_spotlight_format.dart';
import '../discovery_spotlight_models.dart';
import '../tournament_discovery_models.dart';
import '../tournament_listing_status.dart';
import 'league_season_dates.dart';
import 'league_season_facts.dart';
import 'league_season_scoring.dart';
import 'league_season_view.dart';
import 'league_season_words.dart';

const String _liveLabel = 'Ao vivo';
const String _unpublishedStage =
    'O torneio desta etapa ainda não foi publicado. '
    'Ele aparece aqui quando as inscrições abrirem.';
const String _unpublishedLeague =
    'As etapas desta liga ainda não foram publicadas.';

/// 2º, 1º, 3º: a ordem do desenho.
const List<int> _podiumOrder = [2, 1, 3];

/// Página da liga que ainda não criou etapa.
const LeagueStagePlannedPage emptySeasonPage = LeagueStagePlannedPage(
  stageLabel: 'Etapa 1',
  title: 'Etapa 1',
  message: _unpublishedLeague,
);

LeagueSeasonPage buildLeagueStagePage(LeagueSeasonFacts facts, int index) {
  final stage = facts.stages[index];
  final main = stage.main;
  if (stage.isFinished) return _finishedPage(facts, index);
  if (main != null) return _openPage(facts, index, main);
  final startAt = stage.stage?.startAt;
  return LeagueStagePlannedPage(
    stageLabel: stage.label,
    title: stage.title,
    message: _unpublishedStage,
    dateLine: startAt != null
        ? leagueMonthAndYear(startAt)
        : blankToNull(stage.stage?.dateLabel),
    standing: buildLeagueStanding(facts, index),
  );
}

List<LeagueStageTournamentLink> _others(LeagueStageFacts stage) => [
  for (final tournament in stage.others)
    LeagueStageTournamentLink(
      tournamentId: tournament.id,
      name: tournament.name,
      detail: blankToNull(
        joinSpotlightParts([
          leagueDayRange(_daysOf(tournament)),
          leagueVenueOf(tournament),
        ]),
      ),
    ),
];

LeagueDays _daysOf(DiscoveryTournament tournament) =>
    leagueDays(tournament.startDate, tournament.endDate);

// ── Etapa aberta ────────────────────────────────────────────────────────────

LeagueStageOpenPage _openPage(
  LeagueSeasonFacts facts,
  int index,
  DiscoveryTournament main,
) {
  final stage = facts.stages[index];
  final now = facts.input.now;
  final status = _statusOf(main, now);
  return LeagueStageOpenPage(
    stageId: stage.stage?.id ?? '',
    stageLabel: stage.label,
    tournamentId: main.id,
    tournamentName: main.name,
    statusLabel: status.label,
    statusTone: status.tone,
    statusPulses: isSpotlightLive(main) && main.liveMatchesNow > 0,
    headline: _headline(main, now),
    dateLine: leagueDateLine(_daysOf(main)),
    placeLine: leaguePlaceLine(main),
    sport: _sportOf(facts, main),
    coverUrl: main.imageUrl,
    standing: buildLeagueStanding(facts, index),
    otherTournaments: _others(stage),
  );
}

String _sportOf(LeagueSeasonFacts facts, DiscoveryTournament? tournament) =>
    blankToNull(tournament?.sport) ?? facts.league.sport;

SpotlightStatus _statusOf(DiscoveryTournament tournament, DateTime now) {
  if (isSpotlightLive(tournament)) {
    return (label: _liveLabel, tone: SpotlightTone.live);
  }
  if (tournament.status == TournamentListingStatus.scheduled) {
    return (label: 'Em breve', tone: SpotlightTone.muted);
  }
  return tournamentSpotlightStatus(tournament, now);
}

LeagueStageHeadline _headline(DiscoveryTournament tournament, DateTime now) {
  if (isSpotlightLive(tournament)) {
    final count = tournament.liveMatchesNow;
    return LeagueStageHeadline(
      value: _liveLabel,
      unit: count <= 0 ? '' : '$count ${count == 1 ? 'jogo' : 'jogos'} agora',
    );
  }
  final days = _daysOf(tournament);
  final today = tournamentEventDateLocal(now);
  // Etapa de dois torneios em que só o de quem olha já acabou.
  if (isTournamentTerminal(tournament.status) || today.isAfter(days.last)) {
    return const LeagueStageHeadline(value: 'Encerrada');
  }
  return switch (leagueDaysBetween(today, days.first)) {
    <= 0 => const LeagueStageHeadline(value: 'Hoje'),
    1 => const LeagueStageHeadline(value: 'Amanhã'),
    final left => LeagueStageHeadline(
      lead: 'Faltam',
      value: '$left',
      unit: 'dias',
    ),
  };
}

// ── A frase que liga ao ranking ─────────────────────────────────────────────

LeagueStageStandingNote? buildLeagueStanding(
  LeagueSeasonFacts facts,
  int stageIndex,
) {
  final line = facts.viewerLine;
  if (line == null) return _circuitNote(facts);
  return LeagueStageStandingNote(
    strong: _viewerPosition(facts, line),
    text: _whatThisStageChanges(facts, line, stageIndex),
  );
}

LeagueStageStandingNote? _circuitNote(LeagueSeasonFacts facts) {
  final total = facts.totalStages;
  if (total <= 0) return null;
  final words = facts.words;
  final best = facts.bestCount;
  final month = facts.finalMonth;
  return LeagueStageStandingNote(
    strong: 'Circuito de $total ${total == 1 ? 'etapa' : 'etapas'}.',
    text: [
      best == null
          ? 'Todos os resultados ${words.ofOne} entram na soma.'
          : 'Valem os $best melhores resultados ${words.ofOne}.',
      if (facts.hasFinal)
        '${words.firstOnesGoToFinal(facts.finalSpots)}'
            '${month == null ? '' : ' em $month'}.',
    ].join(' '),
  );
}

String _viewerPosition(LeagueSeasonFacts facts, LeagueSeasonLine line) {
  final lines = facts.teamLinesOf(facts.viewerCategoryId);
  final zone = leagueZoneOf(line, lines, facts.finalSpots);
  if (zone == null) {
    return 'Você está em ${line.rank}º no ${facts.viewerCategory?.name}.';
  }
  if (zone.isInside) return 'Você está na zona da Grande Final.';
  final gap = zone.gap ?? 0;
  if (gap > 0) {
    return 'Você está ${leaguePoints(gap)} atrás da zona da Grande Final.';
  }
  return facts.words.isIndividual
      ? 'Você tem os mesmos pontos da última vaga da Grande Final.'
      : '${facts.words.viewer} está empatada em pontos com a última vaga da '
            'Grande Final.';
}

/// Vazio para quem já pontuou nesta etapa (o servidor pontua com o torneio em
/// curso) e quando a soma não fecha com o total do servidor.
String _whatThisStageChanges(
  LeagueSeasonFacts facts,
  LeagueSeasonLine line,
  int stageIndex,
) {
  if (line.inStage(stageIndex) != null || !line.explainsTotal) return '';
  final best = facts.bestCount;
  if (best == null || line.results.length < best) {
    return 'O que você fizer aqui soma ao seu total.';
  }
  final worst = line.counted
      .map((r) => r.points)
      .reduce((a, b) => a < b ? a : b);
  return 'Seu pior resultado que conta é ${leaguePoints(worst)}. '
      'Um melhor aqui entra no lugar dele.';
}

// ── Etapa encerrada ─────────────────────────────────────────────────────────

LeagueStageFinishedPage _finishedPage(LeagueSeasonFacts facts, int index) {
  final stage = facts.stages[index];
  final main = stage.main;
  final line = facts.viewerLine;
  final result = line?.inStage(index);
  final scorers = [
    for (final line in facts.teamLinesOf(facts.viewerCategoryId))
      if (line.inStage(index) case final result?) (line: line, result: result),
  ];
  return LeagueStageFinishedPage(
    stageId: stage.stage?.id ?? '',
    stageLabel: stage.label,
    tournamentId: main?.id ?? '',
    tournamentName: main?.name ?? _ownName(stage),
    statusLabel: main != null || stage.hasResults
        ? 'Encerrada'
        : 'Sem resultados',
    dateLine: _finishedDateLine(stage),
    dateTitle: _finishedDateTitle(stage),
    placeLine: main == null ? '' : leaguePlaceLine(main),
    sport: _sportOf(facts, main),
    coverUrl: main?.imageUrl,
    viewerResult: line == null || result == null
        ? null
        : _viewerResult(line, result),
    missedNote: line != null && result == null
        ? _missedNote(facts, line, index)
        : null,
    enrolledLabel: line == null ? _enrolledLabel(stage) : null,
    podiumCategoryName: facts.viewerCategory?.name ?? '',
    podium: main == null ? const [] : _podium(facts, scorers),
    scoredLabel: scorers.isEmpty ? null : facts.words.scored(scorers.length),
    otherTournaments: _others(stage),
  );
}

String _finishedDateLine(LeagueStageFacts stage) {
  final main = stage.main;
  if (main != null) return leagueDateLine(_daysOf(main));
  final startAt = stage.stage?.startAt;
  return startAt == null
      ? stage.stage?.dateLabel ?? ''
      : leagueDateLine(leagueDays(startAt, stage.stage?.endAt));
}

String _finishedDateTitle(LeagueStageFacts stage) {
  final main = stage.main;
  if (main != null) return leagueDayRange(_daysOf(main));
  final startAt = stage.stage?.startAt;
  return startAt == null
      ? ''
      : leagueDayRange(leagueDays(startAt, stage.stage?.endAt));
}

LeagueStageViewerResult _viewerResult(
  LeagueSeasonLine line,
  LeagueScoredResult result,
) => LeagueStageViewerResult(
  placeLabel: leaguePagePlace(result.result),
  pointsLabel: leaguePoints(result.points),
  counts: result.counts,
  note: !line.explainsTotal
      ? ''
      : result.counts
      ? 'Conta para o ranking'
      : 'Descartado: os ${line.counted.length} melhores valem mais',
);

String _missedNote(LeagueSeasonFacts facts, LeagueSeasonLine line, int index) {
  if (facts.viewerPlayedElsewhere(index)) {
    return 'Você jogou por ${facts.words.another}. Ela pontua à parte.';
  }
  // Sem resultado não quer dizer falta: há colocação que vale zero ponto.
  const missed = 'Sem pontos nesta etapa.';
  if (!line.explainsTotal) return missed;
  if (line.discarded.isNotEmpty) {
    return '$missed Valem os seus ${line.counted.length} melhores resultados.';
  }
  return switch (line.results.length) {
    0 => missed,
    1 => '$missed Seu outro resultado conta.',
    final others => '$missed Seus outros $others resultados contam.',
  };
}

String? _enrolledLabel(LeagueStageFacts stage) {
  final tournaments = [?stage.main, ...stage.others];
  final count = tournaments.fold(0, (sum, t) => sum + t.enrolledCount);
  if (count <= 0) return null;
  final units = {
    for (final tournament in tournaments)
      for (final offer in tournament.categoryOffers)
        LeagueEntrantWords.of(offer),
  };
  // Torneio que mistura duplas e equipes: nenhuma das duas palavras serve.
  if (units.length > 1) {
    return '$count ${count == 1 ? 'inscrição' : 'inscrições'} na etapa';
  }
  final words = units.firstOrNull ?? LeagueEntrantWords.of(null);
  final enrolled =
      '${words.isIndividual ? 'inscrito' : 'inscrita'}'
      '${count == 1 ? '' : 's'}';
  return '${words.count(count)} $enrolled na etapa';
}

typedef _Scorer = ({LeagueSeasonLine line, LeagueScoredResult result});

List<LeagueStagePodiumStep> _podium(
  LeagueSeasonFacts facts,
  List<_Scorer> scorers,
) {
  _Scorer? at(int place) =>
      scorers.where((s) => s.result.result.place == place).firstOrNull;
  if (at(1) == null) return const [];
  return [
    for (final place in _podiumOrder)
      if (at(place) case final scorer?) _podiumStep(facts, scorer.line, place),
  ];
}

LeagueStagePodiumStep _podiumStep(
  LeagueSeasonFacts facts,
  LeagueSeasonLine line,
  int place,
) {
  final name = facts.teamName(line.id, facts.words);
  return LeagueStagePodiumStep(
    place: place,
    placeLabel: '$placeº',
    teamId: line.id,
    nameLines: name.lines,
    initials: name.initials,
    semanticLabel: '$placeº lugar: ${name.full}. Perfil ${facts.words.ofOne}',
  );
}

/// O nome que o organizador deu à etapa sem torneio na vitrine. Vazio quando é
/// só "Etapa 2": o cabeçalho do cartão já diz isso.
String _ownName(LeagueStageFacts stage) =>
    stage.title == stage.label ? '' : stage.title;
