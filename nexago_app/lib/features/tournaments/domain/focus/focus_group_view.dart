import '../tournament_group_standings_logic.dart';
import '../tournament_match.dart';
import '../tournament_match_display.dart';
import '../tournament_match_status.dart';
import 'focus_scenarios.dart';

/// A frase grande da seção Grupo, quando a partida que falta já permite uma:
/// "Vença e você avança.".
///
/// Só repete o que os cenários afirmam, já conferidos por
/// [focusScenariosCheckedByWalkover], os mesmos dos cartões. `null` quando
/// vencer não garante nada: aí quem fala é a regra do grupo ("Dois avançam.").
String? focusGroupVerdictOf(List<RoundScenario> scenarios) {
  bool advances({required bool won}) =>
      scenarios.any((s) => s.won == won && s.qualifies == true);

  if (!advances(won: true)) return null;
  // A quebra é do desenho: a consequência fica inteira na segunda linha.
  return advances(won: false)
      ? 'Você avança\nde qualquer jeito.'
      : 'Vença e\nvocê avança.';
}

/// Se o grupo terminou pelo critério do servidor, que só preenche a chave com
/// TODOS os jogos completos e com vencedor. Um jogo cancelado não está pendente,
/// mas também não fecha a tabela.
bool focusGroupIsComplete(List<TournamentMatch> poolMatches) =>
    poolMatches.isNotEmpty &&
    isPoolRoundRobinComplete(
      poolMatches.first.poolId.trim(),
      teamIdsInPool(poolMatches),
      poolMatches,
    );

/// Os cenários de [roundScenariosOf] conferidos contra o desfecho que ele não
/// simula: a partida [mine] decidida por W.O.
///
/// O W.O. apaga os sets e não soma saldo, e os extremos simulados lá são todos
/// de jogo jogado: em set único, a vitória mais apertada vale +2 e a por W.O.
/// vale 0. Num empate decidido por saldo a colocação prometida cai. Aí o cenário
/// perde a posição e, se a vaga também muda, volta a ficar em aberto.
///
/// Também não afirma nada quando nem esta partida completa o grupo (há jogo
/// cancelado): o servidor não fecha a tabela.
List<RoundScenario> focusScenariosCheckedByWalkover(
  List<RoundScenario> scenarios, {
  required List<TournamentMatch> poolMatches,
  required TournamentMatch mine,
  required String myTeamId,
  required int qualifiersPerGroup,
  int overallQualifiers = 0,
  int extraQualifiers = 0,
}) {
  // A mesma régua de `roundScenariosOf`: `null` = depende dos outros grupos.
  bool? qualifiesAt(int rank) {
    if (overallQualifiers > 0) return null;
    if (extraQualifiers > 0 && qualifiersPerGroup >= 2) {
      return rank == qualifiersPerGroup ? null : rank < qualifiersPerGroup;
    }
    return rank <= qualifiersPerGroup;
  }

  RoundScenario check(RoundScenario s) {
    if (s.rank == null) return s;
    RoundScenario without({bool? qualifies, required String text}) =>
        RoundScenario(won: s.won, rank: null, qualifies: qualifies, text: text);

    final simulated = [
      for (final m in poolMatches)
        m.id == mine.id ? _asWalkover(m, myTeamId, won: s.won) : m,
    ];
    if (!focusGroupIsComplete(simulated)) {
      return without(
        text: 'O grupo tem jogo sem resultado: a posição ainda pode mudar.',
      );
    }
    final rank =
        computePoolStandings(
          mine.poolId.trim(),
          teamIdsInPool(simulated),
          simulated,
        ).indexOf(myTeamId) +
        1;
    if (rank == s.rank) return s;

    if (s.qualifies == true && qualifiesAt(rank) == true) {
      return without(qualifies: true, text: 'A posição depende do placar.');
    }
    // Sem vaga garantida, nem "fica fora": o 3º ou o 4º pode ainda ter jogo.
    return without(
      text: s.qualifies == true
          ? 'Depende do placar: por W.O. a vaga não é garantida.'
          : 'Depende do placar: por W.O. a posição muda.',
    );
  }

  return [for (final s in scenarios) check(s)];
}

TournamentMatch _asWalkover(
  TournamentMatch m,
  String myTeamId, {
  required bool won,
}) => TournamentMatch(
  id: m.id,
  tournamentId: m.tournamentId,
  categoryId: m.categoryId,
  round: m.round,
  matchType: m.matchType,
  poolId: m.poolId,
  teamAId: m.teamAId,
  teamBId: m.teamBId,
  status: TournamentMatchStatus.completed,
  resultA: '',
  resultB: '',
  isGroupMatch: m.isGroupMatch,
  matchNumber: m.matchNumber,
  winnerId: (m.teamAId == myTeamId) == won ? m.teamAId : m.teamBId,
  bestOf: m.bestOf,
  scoringProfile: m.scoringProfile,
);

/// O fim de grupo de quem ficou fora das vagas mas ainda joga: a disputa de 3º
/// do "todos contra todos".
String focusGroupPlacementNoteOf(int rank, String destination) =>
    'Grupo encerrado em $rankº. Você ainda joga: ${destination.trim()}.';

/// O texto de um meio-cartão VENCE/PERDE: o desfecho em cima, o detalhe embaixo.
({String title, String detail}) focusScenarioFaceOf(
  RoundScenario scenario, {
  String? destination,
}) {
  final rank = scenario.rank;
  if (rank == null) {
    // "Vencendo, sua posição depende…": o cartão já diz VENCE.
    final text = scenario.text.replaceFirst(
      RegExp(r'^(Vencendo|Perdendo), '),
      '',
    );
    return (
      // A vaga pode ser certa e só a posição variar.
      title: scenario.qualifies == true ? 'Avança' : 'Em aberto',
      detail: text.isEmpty ? '' : text[0].toUpperCase() + text.substring(1),
    );
  }

  final target = destination?.trim() ?? '';
  switch (scenario.qualifies) {
    case true:
      return (
        // Sem destino declarado, o título já disse tudo.
        title: 'Avança em $rankº',
        detail: _capitalized(target),
      );
    case false:
      // Sem vaga entre os que avançam, mas com jogo pela frente (3º × 4º).
      if (target.isNotEmpty) {
        return (title: 'Termina em $rankº', detail: _capitalized(target));
      }
      return (title: 'Fica fora', detail: scenario.text);
    case null:
      // "2º do grupo · a vaga depende…": posição certa, vaga não.
      final parts = scenario.text.split(' · ');
      return (
        title: parts.first,
        detail: _capitalized(parts.skip(1).join(' · ')),
      );
  }
}

String _capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// Um picote da classificação, logo abaixo da colocação [after].
class FocusGroupCut {
  const FocusGroupCut({
    required this.after,
    required this.label,
    this.disputed = false,
  });

  final int after;
  final String label;

  /// A vaga acima deste picote depende dos outros grupos.
  final bool disputed;
}

/// Onde a classificação de um grupo é cortada, nos três modos de vaga.
///
/// Por grupo: um corte depois dos N que passam (no fim, se o grupo todo passa).
/// Vagas extras ([extraQualifiers] > 0): a última colocação que classifica
/// ([qualifiersPerGroup]) é a disputada com os outros grupos, então os diretos
/// são cortados antes dela. Melhores campanhas ([overallQualifiers] > 0): nenhum
/// corte, porque a colocação no grupo não decide vaga.
List<FocusGroupCut> focusGroupCutsOf({
  required int rowCount,
  required int qualifiersPerGroup,
  int overallQualifiers = 0,
  int extraQualifiers = 0,
}) {
  if (rowCount <= 0 || overallQualifiers > 0) return const [];
  // Mesmo piso de `buildPoolStandingsGroups`.
  final qualifiers = qualifiersPerGroup < 1 ? 2 : qualifiersPerGroup;

  FocusGroupCut direct(int count) {
    final after = count > rowCount ? rowCount : count;
    return FocusGroupCut(
      after: after,
      label: after == 1 ? 'avança 1' : 'avançam $after',
    );
  }

  if (extraQualifiers <= 0 || qualifiers < 2) return [direct(qualifiers)];
  return [
    direct(qualifiers - 1),
    if (rowCount >= qualifiers)
      FocusGroupCut(
        after: qualifiers,
        label: extraQualifiers == 1
            ? '+ o melhor $qualifiersº'
            : '+ os $extraQualifiers melhores $qualifiersºs',
        disputed: true,
      ),
  ];
}

/// Se a vaga de [row] já é dela, para a fita dizer isso: a colocação só confirma
/// com o grupo completo; antes, só a vaga que a posição não explica (veio da
/// comparação com os outros grupos ou da chave já montada).
bool focusGroupSlotConfirmed(
  TournamentPoolStandingsGroup group,
  TournamentPoolStandingsRow row,
  List<FocusGroupCut> cuts,
) {
  if (!row.qualifies) return false;
  if (group.isComplete || cuts.isEmpty) return true;
  return cuts.any((c) => c.disputed && c.after == row.rank);
}

/// Quantas rodadas do grupo fecharam e quantas são.
///
/// Conta própria porque as compartilhadas erram aqui: `poolCompletedRounds` conta
/// uma rodada gravada assim que um jogo dela acaba, e `poolTotalRounds` diz
/// "times − 1", mas grupo ímpar tem uma rodada por time (sempre alguém folga).
/// As duas saem de [poolRoundDisplayNumberOf], então todo jogo está em alguma
/// rodada, e uma rodada só fecha com todos COMPLETOS: com jogo pendente ou
/// cancelado nunca dá "3 de 3".
({int closed, int total}) focusGroupRoundsOf(
  List<TournamentMatch> poolMatches,
) {
  final rounds = <int, bool>{};
  for (final m in poolMatches) {
    final over = TournamentMatchStatus.isCompleted(m.status);
    rounds.update(
      poolRoundDisplayNumberOf(poolMatches, m),
      (soFar) => soFar && over,
      ifAbsent: () => over,
    );
  }
  return (closed: rounds.values.where((c) => c).length, total: rounds.length);
}
