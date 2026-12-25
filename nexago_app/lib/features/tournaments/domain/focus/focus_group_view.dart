import 'dart:math' as math;

import '../tournament_match.dart';
import '../tournament_match_display.dart';
import '../tournament_match_status.dart';
import 'focus_scenarios.dart';

/// A frase grande da seção Grupo, quando a partida que falta já permite uma:
/// "Vença e você avança.".
///
/// Só repete o que [roundScenariosOf] afirmou. `null` quando vencer não garante
/// nada: aí quem fala é a regra do grupo ("Dois avançam.").
String? focusGroupVerdictOf(List<RoundScenario> scenarios) {
  bool advances({required bool won}) =>
      scenarios.any((s) => s.won == won && s.qualifies == true);

  if (!advances(won: true)) return null;
  // A quebra é do desenho: a consequência fica inteira na segunda linha.
  return advances(won: false)
      ? 'Você avança\nde qualquer jeito.'
      : 'Vença e\nvocê avança.';
}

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
      title: 'Em aberto',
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

/// Quantas rodadas do grupo fecharam, com TODOS os jogos encerrados.
///
/// `poolCompletedRounds` conta a rodada assim que um jogo dela acaba, e a tela
/// diria "3 de 3 rodadas" acima de "Vença e você avança.".
int focusGroupClosedRoundsOf(List<TournamentMatch> poolMatches) {
  final closed = <int, bool>{};
  for (final m in poolMatches) {
    final over =
        TournamentMatchStatus.isCompleted(m.status) ||
        TournamentMatchStatus.isCanceled(m.status);
    closed.update(
      poolRoundDisplayNumberOf(poolMatches, m),
      (soFar) => soFar && over,
      ifAbsent: () => over,
    );
  }
  // Em grupo ímpar sem rodadas gravadas os blocos podem passar do total.
  return math.min(
    closed.values.where((c) => c).length,
    poolTotalRounds(poolMatches),
  );
}
