/// Leituras que mais de uma peça do detalhe da liga usa, calculadas uma vez.
library;

import 'dart:math' as math;

import '../discovery_spotlight_format.dart';
import '../league_ranking_models.dart';
import '../tournament_detail_logic.dart' show genderTagFromText;
import '../tournament_discovery_models.dart';
import '../tournament_listing_status.dart';
import 'league_season_dates.dart';
import 'league_season_input.dart';
import 'league_season_scoring.dart';
import 'league_season_words.dart';

enum LeagueStagePhase { finished, live, open, planned }

/// Uma etapa da temporada: criada pelo organizador ou só prevista.
class LeagueStageFacts {
  const LeagueStageFacts({
    required this.order,
    required this.phase,
    required this.acceptsRegistration,
    this.hasResults = false,
    this.stage,
    this.main,
    this.others = const [],
  });

  final int order;
  final LeagueStagePhase phase;

  /// O torneio principal recebe inscrição agora.
  final bool acceptsRegistration;

  /// Alguém no ranking da liga pontuou nela.
  final bool hasResults;

  /// Nula na etapa prevista que ainda não foi criada.
  final DiscoveryLeagueStage? stage;

  /// O torneio que tem a categoria de quem olha; senão o primeiro. Nulo sem
  /// torneio no catálogo.
  final DiscoveryTournament? main;
  final List<DiscoveryTournament> others;

  bool get isFinished => phase == LeagueStagePhase.finished;
  String get label => 'Etapa $order';

  /// "ago"; sem data, "E6".
  String get caption {
    final date = stage?.startAt ?? main?.startDate;
    return date == null ? 'E$order' : leagueShortMonth(date);
  }

  /// Nome que o organizador deu; sem nome próprio, [label].
  String get title {
    final name = blankToNull(stage?.name);
    return name == null || name == _defaultStageName ? label : name;
  }

  /// O que o mapper grava em etapa sem nome.
  static const _defaultStageName = 'Etapa';
}

class LeagueSeasonFacts {
  LeagueSeasonFacts(this.input);

  final LeagueSeasonInput input;

  DiscoveryLeague get league => input.league;

  late final Map<String, List<LeagueSeasonLine>> _teamLines = {
    for (final category in league.categories)
      category.id: rankLeagueLines([
        for (final entry in input.teamEntries)
          if (entry.categoryId == category.id)
            (
              id: entry.teamId,
              total: entry.effectivePoints,
              raw: entry.rawPoints,
              mode: entry.countingMode,
              results: entry.stageResults,
            ),
      ], _stageOfResult),
  };

  List<LeagueSeasonLine> teamLinesOf(String categoryId) =>
      _teamLines[categoryId] ?? const [];

  List<LeagueSeasonLine> athleteLinesOf(String categoryId) => rankLeagueLines([
    for (final entry in input.athleteEntries)
      if (entry.categoryId == categoryId)
        (
          id: entry.athleteId,
          total: entry.effectivePoints,
          raw: entry.rawPoints,
          mode: entry.countingMode,
          results: entry.stageResults,
        ),
  ], _stageOfResult);

  // ── Quem olha ─────────────────────────────────────────────────────────────

  /// A linha de quem olha numa categoria; com mais de uma, a mais bem
  /// colocada.
  LeagueSeasonLine? viewerLineIn(String categoryId) => teamLinesOf(
    categoryId,
  ).where((line) => input.viewerTeamIds.contains(line.id)).firstOrNull;

  /// A linha em [viewerCategory]; nula para quem não disputa a liga.
  late final LeagueSeasonLine? viewerLine = viewerLineIn(viewerCategoryId);

  late final DiscoveryLeagueCategory? _playedCategory = _bestPlayed();
  late final DiscoveryLeagueCategory? _genderCategory = _sameGender();

  /// Vazio sem categorias.
  late final DiscoveryLeagueCategory? viewerCategory =
      _playedCategory ??
      _genderCategory ??
      _firstWithRanking(league.categories);
  late final String viewerCategoryId = viewerCategory?.id ?? '';

  /// A categoria é mesmo dele, e não só a primeira da lista.
  bool get knowsViewerCategory =>
      _playedCategory != null || _genderCategory != null;

  DiscoveryLeagueCategory? _bestPlayed() {
    DiscoveryLeagueCategory? best;
    var bestTotal = -1;
    for (final category in league.categories) {
      final line = viewerLineIn(category.id);
      if (line == null || line.total <= bestTotal) continue;
      best = category;
      bestTotal = line.total;
    }
    return best;
  }

  DiscoveryLeagueCategory? _sameGender() {
    final gender = genderTagFromText(input.viewerGender ?? '');
    if (gender == null) return null;
    return _firstWithRanking(
      league.categories.where(
        (c) => genderTagFromText(c.genderType ?? c.name) == gender,
      ),
    );
  }

  /// A primeira que já tem alguém no ranking, para a tela não abrir numa
  /// categoria vazia; sem nenhuma, a primeira.
  DiscoveryLeagueCategory? _firstWithRanking(
    Iterable<DiscoveryLeagueCategory> options,
  ) =>
      options.where((c) => teamLinesOf(c.id).isNotEmpty).firstOrNull ??
      options.firstOrNull;

  /// Quem olha pontuou na etapa por outra equipe (outra parceria ou
  /// categoria), que tem a própria linha.
  bool viewerPlayedElsewhere(int stageIndex) => input.teamEntries.any(
    (entry) =>
        input.viewerTeamIds.contains(entry.teamId) &&
        !(entry.teamId == viewerLine?.id &&
            entry.categoryId == viewerCategoryId) &&
        entry.stageResults.any((r) => _stageOfResult(r).index == stageIndex),
  );

  // ── Categorias ────────────────────────────────────────────────────────────

  /// A de quem olha primeiro, depois a ordem da liga.
  late final List<DiscoveryLeagueCategory> categories = [
    ?viewerCategory,
    for (final category in league.categories)
      if (!identical(category, viewerCategory)) category,
  ];

  LeagueEntrantWords wordsOf(String categoryId) {
    for (final stage in league.stages) {
      for (final tournament in _tournamentsOf(stage)) {
        for (final offer in tournament.categoryOffers) {
          if (offer.id == categoryId) return LeagueEntrantWords.of(offer);
        }
      }
    }
    return LeagueEntrantWords.of(null);
  }

  /// As palavras da categoria de quem olha.
  late final LeagueEntrantWords words = wordsOf(viewerCategoryId);

  LeagueEntrantName teamName(String teamId, LeagueEntrantWords words) =>
      LeagueEntrantName.of(input.teamNames[teamId], id: teamId, words: words);

  // ── Etapas ────────────────────────────────────────────────────────────────

  /// As etapas comuns que o organizador criou, sem a Grande Final.
  late final List<DiscoveryLeagueStage> _created = [
    for (final stage in league.stages)
      if (!stage.isGrandFinal) stage,
  ]..sort((a, b) => a.order.compareTo(b.order));

  late final DiscoveryLeagueStage? _createdFinal = league.stages
      .where((stage) => stage.isGrandFinal)
      .firstOrNull;

  /// A etapa da Grande Final; nula quando o organizador não a criou.
  late final LeagueStageFacts? finalStage = switch (_createdFinal) {
    final stage? => _factsOf(stage),
    null => null,
  };

  /// As comuns criadas e, depois delas, as previstas. Vazio quando a liga
  /// ainda não criou nenhuma. A Grande Final fica em [finalStage].
  late final List<LeagueStageFacts> stages = [
    for (final stage in _created) _factsOf(stage),
    if (_created.isNotEmpty)
      for (var i = 1; i <= totalStages - _created.length; i++)
        LeagueStageFacts(
          order: _created.last.order + i,
          phase: LeagueStagePhase.planned,
          acceptsRegistration: false,
        ),
  ];

  /// Etapas comuns da temporada. O painel web conta a Grande Final dentro das
  /// planejadas; o app do organizador não conta, mas cria todas as etapas de
  /// uma vez: o maior dos dois números acerta os dois casos.
  late final int totalStages = math.max(_created.length, _plannedStages);

  int get _plannedStages {
    final planned = league.plannedStagesCount ?? 0;
    return _expectsFinal && planned > 1 ? planned - 1 : planned;
  }

  late final int finishedStages = stages.where((s) => s.isFinished).length;
  int get remainingStages => totalStages - finishedStages;

  /// As etapas comuns acabaram e a Grande Final também (ou ela não tem torneio
  /// no catálogo). Com a final por jogar o corte segue "de hoje": o servidor
  /// soma os pontos dela ao mesmo ranking, que ainda pode mudar.
  bool get isSeasonOver =>
      stages.isNotEmpty &&
      remainingStages == 0 &&
      (finalStage?.main == null || finalStage?.isFinished == true);
  late final LeagueStageFacts? nextStage = stages
      .where((s) => !s.isFinished)
      .firstOrNull;

  Iterable<DiscoveryTournament> _tournamentsOf(DiscoveryLeagueStage stage) => [
    for (final id in stage.tournamentIds) ?input.tournamentsById[id],
  ];

  LeagueStageFacts _factsOf(DiscoveryLeagueStage stage) {
    final tournaments = _tournamentsOf(stage).toList();
    final main =
        tournaments
            .where((t) => t.categoryOffers.any((o) => o.id == viewerCategoryId))
            .firstOrNull ??
        tournaments.firstOrNull;
    return LeagueStageFacts(
      order: stage.order,
      phase: _phaseOf(stage),
      acceptsRegistration:
          main != null && canRegisterOnSpotlight(main, input.now),
      hasResults: _scoredStages.contains(stage),
      stage: stage,
      main: main,
      others: [
        for (final tournament in tournaments)
          if (!identical(tournament, main)) tournament,
      ],
    );
  }

  /// O catálogo não traz torneio cancelado, só por link nem rascunho. Etapa sem
  /// data, atrás de outra que já andou, ficou para trás: sem isso a tela
  /// abriria nela para sempre. Com data por vir, quem manda é a data.
  LeagueStagePhase _phaseOf(DiscoveryLeagueStage stage) {
    final phase = _ownPhaseOf(stage);
    final wasLeftBehind =
        phase == LeagueStagePhase.planned &&
        _lastDayOf(stage) == null &&
        stage.order < _lastReachedOrder;
    return wasLeftBehind ? LeagueStagePhase.finished : phase;
  }

  /// A maior ordem entre as etapas encerradas, ao vivo ou abertas (a Grande
  /// Final inclusive).
  late final int _lastReachedOrder = [
    for (final stage in league.stages)
      if (_ownPhaseOf(stage) != LeagueStagePhase.planned) stage.order,
  ].fold(0, math.max);

  /// A situação da etapa sem olhar para as outras.
  LeagueStagePhase _ownPhaseOf(DiscoveryLeagueStage stage) {
    final tournaments = _tournamentsOf(stage);
    if (tournaments.isEmpty) {
      return stage.state == LeagueStageState.done ||
              _scoredStages.contains(stage) ||
              _isPast(stage)
          ? LeagueStagePhase.finished
          : LeagueStagePhase.planned;
    }
    if (tournaments.every((t) => isTournamentTerminal(t.status))) {
      return LeagueStagePhase.finished;
    }
    return tournaments.any((t) => t.status == TournamentListingStatus.live)
        ? LeagueStagePhase.live
        : LeagueStagePhase.open;
  }

  DateTime? _lastDayOf(DiscoveryLeagueStage stage) =>
      stage.endAt ?? stage.startAt;

  bool _isPast(DiscoveryLeagueStage stage) {
    final lastDay = _lastDayOf(stage);
    return lastDay != null &&
        tournamentEventDateLocal(
          input.now,
        ).isAfter(tournamentEventDateLocal(lastDay));
  }

  // ── Resultados ────────────────────────────────────────────────────────────

  late final Map<String, DiscoveryLeagueStage> _stageByTournament = {
    for (final stage in league.stages)
      for (final id in stage.tournamentIds) id: stage,
  };

  /// Etapas em que alguém pontuou, em qualquer categoria.
  late final Set<DiscoveryLeagueStage> _scoredStages = {
    for (final entry in input.teamEntries)
      for (final result in entry.stageResults) ?_stageFor(result),
    for (final entry in input.athleteEntries)
      for (final result in entry.stageResults) ?_stageFor(result),
  };

  /// Pelo torneio; torneio que a liga não lista mais, pela ordem da etapa.
  DiscoveryLeagueStage? _stageFor(LeagueStageResult result) =>
      _stageByTournament[result.tournamentId] ??
      [
        ..._created,
        ?_createdFinal,
      ].where((stage) => stage.order == result.stageOrder).firstOrNull;

  LeagueResultStage _stageOfResult(LeagueStageResult result) {
    final stage = _stageFor(result);
    final index = stage == null ? -1 : _created.indexOf(stage);
    final order = stage?.order ?? result.stageOrder;
    return (
      index: index < 0 ? null : index,
      order: order,
      label: stage?.isGrandFinal ?? false ? grandFinalTitle : 'Etapa $order',
    );
  }

  // ── Regra e Grande Final ──────────────────────────────────────────────────

  /// Quantos resultados valem; nulo quando todos contam (inclusive em liga
  /// com menos etapas do que os N melhores).
  late final int? bestCount = switch (leagueBestCount(
    league.countingStagesMode,
  )) {
    final best? when totalStages == 0 || totalStages > best => best,
    _ => null,
  };

  /// A etapa criada vale mesmo com a opção da liga desligada.
  bool get _expectsFinal => league.grandFinalEnabled || _createdFinal != null;

  bool get hasFinal => _expectsFinal && league.grandFinalSpots > 0;

  /// Zero sem Grande Final.
  int get finalSpots => hasFinal ? league.grandFinalSpots : 0;

  /// "março": o mês da etapa da final; sem data nela, o do fim da temporada.
  late final String? finalMonth = switch (finalStage?.main?.startDate ??
      _createdFinal?.startAt ??
      league.seasonEndAt) {
    final end? => leagueMonthName(end),
    null => null,
  };

  /// "Goiânia, GO"; nulo sem cidade nem estado.
  late final String? place = blankToNull(
    [?blankToNull(league.city), ?blankToNull(league.state)].join(', '),
  );
}
