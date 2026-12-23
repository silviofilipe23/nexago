/// Leitura de uma partida na ótica de uma equipe do pódio: quem venceu, com
/// que placar e em que fase.
library;

import 'dart:math' as math;

import '../focus/focus_double_elimination.dart';
import '../kob/kob_labels.dart';
import '../tournament_group_standings_logic.dart' show poolLabelForId;
import '../tournament_match.dart';
import '../tournament_match_display.dart';
import '../tournament_match_type.dart';
import '../tournament_matches_logic.dart';

const _walkover = 'W.O.';
const _noScore = '–';

/// Rótulo da etapa ("Quartas") e a frase de quem parou nela.
typedef PodiumPhase = ({String label, String stoppedAt});

const PodiumPhase _final = (label: 'Final', stoppedAt: 'Parou na final');
const PodiumPhase _thirdPlace = (
  label: 'Disputa de 3º',
  stoppedAt: 'Parou na disputa de 3º lugar',
);
const PodiumPhase _semifinal = (
  label: 'Semifinal',
  stoppedAt: 'Parou na semifinal',
);
const PodiumPhase _quarterfinal = (
  label: 'Quartas',
  stoppedAt: 'Parou nas quartas',
);
const PodiumPhase _roundOf16 = (
  label: 'Oitavas',
  stoppedAt: 'Parou nas oitavas',
);
const PodiumPhase _roundOf32 = (
  label: '32 avos',
  stoppedAt: 'Parou nos 32 avos',
);
const PodiumPhase _knockout = (
  label: 'Mata-mata',
  stoppedAt: 'Parou no mata-mata',
);

/// Fases do mata-mata pela distância até a final.
const _phasesBeforeFinal = [_semifinal, _quarterfinal, _roundOf16, _roundOf32];

bool isPodiumFinal(TournamentMatch match) =>
    switch (TournamentMatchType.canonicalKey(match.matchType)) {
      'final' || 'koc final' || 'kob final' => true,
      _ => false,
    };

bool isPodiumThirdPlace(TournamentMatch match) =>
    switch (TournamentMatchType.canonicalKey(match.matchType)) {
      'third place' || '3rd place' => true,
      _ => false,
    };

bool isWalkover(TournamentMatch match) =>
    match.resultA.trim() == _walkover || match.resultB.trim() == _walkover;

/// No Rei/Rainha da Praia, quem joga a final como parceiro escolhido não
/// disputa o título.
bool isFinalPartner(TournamentMatch match, String teamId) {
  final kob = match.kob;
  return kob != null &&
      kob.isFinal &&
      kob.finalistA != teamId &&
      kob.finalistB != teamId;
}

/// A equipe jogou esta partida até o fim. Folga (um lado vazio) e partida
/// encerrada sem vencedor não contam.
bool wasPlayedBy(TournamentMatch match, String teamId) {
  if (!match.isCompleted || !matchInvolvesTeam(match, teamId)) return false;
  if (match.isKingOfCourt) return match.kocStandingTeamIds.contains(teamId);
  return match.teamAId.trim().isNotEmpty &&
      match.teamBId.trim().isNotEmpty &&
      matchTeamAWon(match) != null;
}

bool wasWonBy(TournamentMatch match, String teamId) =>
    isMatchTeamWinner(match, isTeamA: match.sideOfTeam(teamId) == 'A');

/// Placar em sets de cada lado, só com os sets jogados. Vazio sem parciais.
List<({int a, int b})> playedDisplaySets(TournamentMatch match) => [
  for (final set in matchClosedDisplaySets(match))
    if (set.a + set.b > 0) set,
];

/// Sets vencidos por cada lado; sem parciais, o resultado lançado só como
/// contagem ("2" e "1"). `null` sem placar nenhum.
({int a, int b})? setsWonOf(TournamentMatch match) {
  final sets = playedDisplaySets(match);
  if (sets.isNotEmpty) {
    return (
      a: sets.where((s) => s.a > s.b).length,
      b: sets.where((s) => s.b > s.a).length,
    );
  }
  final a = int.tryParse(match.resultA.trim());
  final b = int.tryParse(match.resultB.trim());
  return a == null || b == null || a + b == 0 ? null : (a: a, b: b);
}

/// "21-14" em set único, "2 × 1" em sets: sempre a equipe primeiro.
String podiumScoreFor(TournamentMatch match, String teamId) {
  if (isWalkover(match)) return _walkover;
  final sideA = match.sideOfTeam(teamId) == 'A';
  if (playedDisplaySets(match).length == 1) {
    final played = matchClosedDisplaySets(
      match,
    ).indexWhere((s) => s.a + s.b > 0);
    return matchClosedSetTextsForSide(match, sideA: sideA)[played];
  }
  final won = setsWonOf(match);
  if (won == null) return _noScore;
  return sideA ? '${won.a} × ${won.b}' : '${won.b} × ${won.a}';
}

PodiumPhase podiumPhaseOf(
  TournamentMatch match,
  List<TournamentMatch> categoryMatches,
) {
  if (match.kob case final kob?) {
    final stage = kobPhaseLabel(kob);
    return kob.isFinal
        ? _final
        : (label: stage, stoppedAt: 'Parou na ${stage.toLowerCase()}');
  }
  if (match.isKingOfCourt) return _kingOfCourtPhase(match);
  if (isPodiumFinal(match)) return _final;
  if (isPodiumThirdPlace(match)) return _thirdPlace;
  if (match.isPoolMatch) {
    return (
      label: match.poolId.trim().isEmpty
          ? 'Grupos'
          : poolLabelForId(match.poolId),
      stoppedAt: 'Parou na fase de grupos',
    );
  }
  return _knockoutPhase(match, categoryMatches);
}

PodiumPhase _kingOfCourtPhase(TournamentMatch match) =>
    switch (TournamentMatchType.canonicalKey(match.matchType)) {
      'koc final' => (label: 'Final', stoppedAt: 'Parou na rodada final'),
      'koc semifinal' => _semifinal,
      _ => (label: 'Classificatória', stoppedAt: 'Parou na classificatória'),
    };

PodiumPhase _knockoutPhase(
  TournamentMatch match,
  List<TournamentMatch> categoryMatches,
) {
  final type = TournamentMatchType.canonicalKey(match.matchType);
  if (type == kMatchTypeWinnersBracket) {
    return (
      label: 'Principal R${match.round}',
      stoppedAt: 'Parou na chave principal',
    );
  }
  if (type == kMatchTypeLosersBracket) {
    return (
      label: 'Repescagem R${match.round}',
      stoppedAt: 'Parou na repescagem',
    );
  }
  if (type == 'knockout') return _genericPhase(match, categoryMatches);

  final label = matchPhaseDisplayLabel(match).toLowerCase();
  if (label.contains('semi')) return _semifinal;
  if (label.contains('quartas')) return _quarterfinal;
  if (label.contains('oitavas')) return _roundOf16;
  if (label.contains('32 avos')) return _roundOf32;
  return _knockout;
}

/// O gerador grava "knockout" + rodada. A fase sai da distância até a final, e
/// não de quantos jogos há na rodada: com folgas, as quartas de uma chave de
/// seis duplas têm só dois jogos.
PodiumPhase _genericPhase(
  TournamentMatch match,
  List<TournamentMatch> categoryMatches,
) {
  final rounds = [
    for (final m in categoryMatches)
      if (TournamentMatchType.canonicalKey(m.matchType) == 'knockout') m.round,
  ];
  if (rounds.isEmpty || !categoryMatches.any(isPodiumFinal)) return _knockout;
  final distance = rounds.reduce(math.max) - match.round;
  return _phasesBeforeFinal.elementAtOrNull(distance) ?? _knockout;
}
