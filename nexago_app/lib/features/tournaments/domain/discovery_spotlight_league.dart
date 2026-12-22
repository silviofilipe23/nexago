/// Monta pôster e linha de liga: régua de etapas, próxima etapa e situação.
library;

import 'dart:math' as math;

import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'discovery_spotlight_tournament.dart';
import 'tournament_discovery_helpers.dart';
import 'tournament_discovery_labels.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';

String stageOrdinalLabel(int number) => '$numberª etapa';

/// Leitura da liga num instante: o que já foi, onde está e o que vem.
class LeagueSpotlightProgress {
  const LeagueSpotlightProgress({
    required this.steps,
    required this.stageTournaments,
    this.currentNumber,
    this.nextTournament,
  });

  final List<SpotlightStepState> steps;

  /// Torneios conhecidos da liga, na ordem das etapas.
  final List<DiscoveryTournament> stageTournaments;

  /// Etapa em curso ou a próxima, contando de 1. Nulo = acabou (ou vazia).
  final int? currentNumber;

  /// Torneio que dá data e local à etapa [currentNumber].
  final DiscoveryTournament? nextTournament;

  int get total => steps.length;
  int get doneCount => steps.where((s) => s == SpotlightStepState.done).length;
  bool get isFinished => total > 0 && doneCount == total;
  bool get isLive => stageTournaments.any(isSpotlightLive);
}

LeagueSpotlightProgress resolveLeagueSpotlightProgress(
  DiscoveryLeague league,
  Map<String, DiscoveryTournament> tournamentsById,
) {
  final stages = sortedLeagueStages(league);
  final done = [for (final s in stages) _isStageDone(s, tournamentsById)];
  final current = league.isLadder
      ? stages.indexWhere((s) => s.state == LeagueStageState.current)
      : _circuitCurrentIndex(stages, done, tournamentsById);
  // Etapa prevista e ainda não criada também é "a próxima".
  final total = math.max(league.totalStagesCount, stages.length);
  final hasPlannedNext =
      !league.isLadder && current < 0 && total > stages.length;
  final currentIndex = hasPlannedNext ? stages.length : current;
  return LeagueSpotlightProgress(
    steps: [
      for (var i = 0; i < total; i++)
        if (i < done.length && done[i])
          SpotlightStepState.done
        else if (i == currentIndex)
          SpotlightStepState.current
        else
          SpotlightStepState.upcoming,
    ],
    stageTournaments: [
      for (final stage in stages) ..._tournamentsOf(stage, tournamentsById),
    ],
    currentNumber: currentIndex < 0 ? null : currentIndex + 1,
    nextTournament: current < 0
        ? null
        : _nextTournamentOf(stages[current], tournamentsById),
  );
}

/// Primeira etapa por jogar com torneio conhecido; sem nenhuma, a que vem
/// depois da última concluída. Etapa antiga cujo torneio saiu do ar não volta
/// a ser "a próxima".
int _circuitCurrentIndex(
  List<DiscoveryLeagueStage> stages,
  List<bool> done,
  Map<String, DiscoveryTournament> byId,
) {
  for (final (i, stage) in stages.indexed) {
    if (!done[i] && _tournamentsOf(stage, byId).isNotEmpty) return i;
  }
  return done.indexOf(false, done.lastIndexOf(true) + 1);
}

List<DiscoveryLeagueStage> sortedLeagueStages(DiscoveryLeague league) =>
    [...league.stages]..sort((a, b) => a.order.compareTo(b.order));

List<DiscoveryTournament> _tournamentsOf(
  DiscoveryLeagueStage stage,
  Map<String, DiscoveryTournament> byId,
) =>
    [
      for (final id in stage.tournamentIds)
        if (byId[id] case final tournament?) tournament,
    ];

bool _isStageDone(
  DiscoveryLeagueStage stage,
  Map<String, DiscoveryTournament> byId,
) {
  if (stage.state case final state?) return state == LeagueStageState.done;
  // Como em `leagueCompletedStagesCount`, um torneio basta; aqui o encerrado
  // também conta, senão a etapa que acabou voltaria a ser a próxima.
  return _tournamentsOf(stage, byId).any((t) => isTournamentTerminal(t.status));
}

DiscoveryTournament? _nextTournamentOf(
  DiscoveryLeagueStage stage,
  Map<String, DiscoveryTournament> byId,
) {
  final sorted = _tournamentsOf(stage, byId)
    ..sort((a, b) => a.startDate.compareTo(b.startDate));
  return sorted.where(isSpotlightLive).firstOrNull ?? sorted.firstOrNull;
}

/// Data que posiciona a liga no baralho: a da próxima etapa.
/// `discoveryLeagueNearestStartDate` sozinha devolve a 1ª etapa, já passada,
/// numa liga em andamento.
DateTime? leagueSpotlightDate(
  DiscoveryLeague league,
  LeagueSpotlightProgress progress,
  Map<String, DiscoveryTournament> tournamentsById,
) =>
    progress.nextTournament?.startDate ??
    discoveryLeagueNearestStartDate(league, tournamentsById);

String _kindLabel(DiscoveryLeague league) =>
    league.isLadder ? 'Liga em escada' : 'Liga por etapas';

SpotlightStatus _leagueStatus(
  DiscoveryLeague league,
  LeagueSpotlightProgress progress,
  DateTime now,
) {
  if (progress.isLive) {
    return (label: 'Em andamento', tone: SpotlightTone.live);
  }
  if (isLadderLeagueOpen(league) ||
      progress.stageTournaments.any((t) => canRegisterOnSpotlight(t, now))) {
    return (label: 'Inscrições abertas', tone: SpotlightTone.win);
  }
  if (progress.stageTournaments.any((t) => isSpotlightOpeningSoon(t, now))) {
    return (label: 'Inscrições em breve', tone: SpotlightTone.muted);
  }
  return (
    label: progress.isFinished ? 'Concluída' : _kindLabel(league),
    tone: SpotlightTone.muted,
  );
}

SpotlightCapacity _leagueCapacity(
  DiscoveryLeague league,
  LeagueSpotlightProgress progress,
) {
  final LeagueSpotlightProgress(:steps, :total, :doneCount) = progress;
  final current = progress.currentNumber;
  if (league.isLadder && current != null) {
    return SpotlightCapacity(
      label: 'RODADA ATUAL',
      valueLabel: '$current de $total',
      steps: steps,
    );
  }
  final unit = switch ((league.isLadder, total == 1)) {
    (true, true) => 'rodada',
    (true, false) => 'rodadas',
    (false, true) => 'etapa',
    (false, false) => 'etapas',
  };
  return SpotlightCapacity(
    label: league.isLadder ? 'RODADAS CONCLUÍDAS' : 'ETAPAS CONCLUÍDAS',
    valueLabel: total == 0 ? '' : '$doneCount/$total $unit',
    steps: steps,
  );
}

/// "2/6" (circuito) ou "3/8" (rodada em curso da escada).
String _progressLabel(
  DiscoveryLeague league,
  LeagueSpotlightProgress progress,
) {
  if (progress.total == 0) return '';
  final number = league.isLadder
      ? progress.currentNumber ?? progress.doneCount
      : progress.doneCount;
  return '$number/${progress.total}';
}

/// Sem data de etapa, o lugar da data mostra o andamento: "3/8 RODADA".
SpotlightDate _leagueDate(
  DiscoveryLeague league,
  LeagueSpotlightProgress progress,
) {
  final next = progress.nextTournament;
  if (next != null) return tournamentSpotlightDate(next);
  final label = _progressLabel(league, progress);
  if (label.isEmpty) return (big: '', month: '');
  return (big: label, month: league.isLadder ? 'RODADA' : 'ETAPAS');
}

/// "Próxima: 3ª etapa", "Agora: 3ª etapa" ou o tipo da liga.
String _stageTitle(DiscoveryLeague league, LeagueSpotlightProgress progress) {
  final number = progress.currentNumber;
  if (league.isLadder || number == null) return _kindLabel(league);
  final next = progress.nextTournament;
  final moment = next != null && isSpotlightLive(next) ? 'Agora' : 'Próxima';
  return '$moment: ${stageOrdinalLabel(number)}';
}

String _posterSubtitle(DiscoveryLeague league, LeagueSpotlightProgress p) {
  if (league.isLadder) {
    return joinSpotlightParts([_kindLabel(league), league.city]);
  }
  return joinSpotlightParts([
    league.city,
    if (p.total > 0) p.total == 1 ? '1 etapa' : '${p.total} etapas',
  ]);
}

/// Números (de 1) das etapas em que o atleta tem inscrição.
List<int> _registeredStageNumbers(
  DiscoveryLeague league,
  List<MyTournamentRegistration> registrations,
) {
  final ids = {for (final r in registrations) r.tournamentId};
  return [
    for (final (i, stage) in sortedLeagueStages(league).indexed)
      if (stage.tournamentIds.any(ids.contains)) i + 1,
  ];
}

String? _registeredNote(
  DiscoveryLeague league,
  List<MyTournamentRegistration> registrations,
) {
  final numbers = _registeredStageNumbers(league, registrations);
  if (numbers.isEmpty) return null;
  if (numbers.length == 1) {
    return 'Sua inscrição: ${stageOrdinalLabel(numbers.single)}.';
  }
  return 'Suas inscrições: ${joinWithAnd(numbers.map((n) => '$nª'))} etapas.';
}

/// [registrations]: as do atleta em etapas desta liga, ativas primeiro.
SpotlightItem buildLeagueSpotlightItem(
  DiscoveryLeague league, {
  required LeagueSpotlightProgress progress,
  required List<MyTournamentRegistration> registrations,
  required DateTime now,
}) {
  final isEnrolled = registrations.isNotEmpty;
  final status = _leagueStatus(league, progress, now);
  final badge = spotlightBadge(isEnrolled: isEnrolled, isLive: progress.isLive);
  final date = _leagueDate(league, progress);
  final next = progress.nextTournament;
  final season = blankToNull(league.seasonLabel);
  return SpotlightItem(
    id: 'l:${league.id}',
    kind: SpotlightItemKind.league,
    league: league,
    registration: registrations.firstOrNull,
    coverUrl: league.coverUrl,
    sport: league.sport,
    badgeLabel: badge.label,
    badgeTone: badge.tone,
    eyebrow: joinSpotlightParts(['LIGA', season?.toUpperCase()]),
    title: league.name,
    posterSubtitle: _posterSubtitle(league, progress),
    statusLabel: status.label,
    statusTone: status.tone,
    countdownLabel:
        next == null ? null : tournamentSpotlightCountdown(next, now),
    dateBig: date.big,
    dateMonth: date.month,
    placeTitle: _stageTitle(league, progress),
    placeSubtitle: next == null
        ? blankToNull(league.city)
        : blankToNull(joinSpotlightParts([next.location, next.city])),
    capacity: _leagueCapacity(league, progress),
    note: _registeredNote(league, registrations),
    ctaLabel: isEnrolled ? 'Ver inscrição' : 'Ver liga',
  );
}

SpotlightRow buildLeagueSpotlightRow(
  DiscoveryLeague league, {
  required LeagueSpotlightProgress progress,
  required List<MyTournamentRegistration> registrations,
  required DateTime now,
}) {
  final status = registrations.isNotEmpty
      ? spotlightEnrolledStatus
      : _leagueStatus(league, progress, now);
  final next = progress.nextTournament;
  final date =
      next == null ? (big: '', month: '') : tournamentSpotlightDate(next);
  return SpotlightRow(
    id: 'l:${league.id}',
    kind: SpotlightItemKind.league,
    league: league,
    registration: registrations.firstOrNull,
    coverUrl: league.coverUrl,
    sport: league.sport,
    dateBig: date.big,
    dateMonth: date.month,
    statusLabel: status.label,
    statusTone: status.tone,
    trailingLabel: blankToNull(league.city),
    title: league.name,
    subtitle: _rowSubtitle(league, progress),
    fillLabel: blankToNull(_progressLabel(league, progress)),
    steps: progress.steps,
    dimmed: progress.isFinished,
  );
}

String _rowSubtitle(DiscoveryLeague league, LeagueSpotlightProgress progress) {
  final title = _stageTitle(league, progress);
  if (league.isLadder) return joinSpotlightParts([title, league.seasonLabel]);
  final next = progress.nextTournament;
  if (next == null || isSpotlightLive(next)) return title;
  final start = tournamentEventDateLocal(next.startDate);
  return '$title em ${start.day} ${tournamentShortMonth(start.month)}';
}
