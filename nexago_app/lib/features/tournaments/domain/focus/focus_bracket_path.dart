import '../../../../core/time/nexago_event_timezone.dart';
import '../extra_qualifiers_logic.dart';
import '../overall_qualifiers_logic.dart';
import '../tournament_group_standings_logic.dart';
import '../tournament_match.dart';
import '../tournament_match_display.dart';
import '../tournament_match_status.dart';
import '../tournament_matches_logic.dart';
import 'campaign_share_data.dart';
import 'focus_journey_logic.dart';

/// O que a seção "Chave" do Focus conta sobre o atleta: quantas vitórias faltam,
/// por onde passa o caminho e em que pé ele está.
///
/// Módulo puro. O número é o de [winsToTitleOf], o caminho é o de [happyPathOf]
/// e a colocação é a de [campaignPlacementOf]; aqui se decide quando NÃO repetir
/// o que eles dizem. De conta própria há só o que nenhum deles responde: as
/// vitórias já feitas na chave, a próxima partida quando a fiação não chega à
/// final, as fases de uma chave sem fiação e o 4º lugar.

enum FocusBracketStage {
  /// Categoria sem partida nenhuma, ou formato sem mata-mata.
  noBracket,

  /// Grupos em andamento e mata-mata ainda por gerar.
  groupsOpen,

  /// Grupos encerrados e mata-mata ainda por gerar.
  awaitingDraw,

  /// A chave existe, mas a vaga do atleta ainda não.
  awaitingSeat,

  /// Venceu (ou caiu para a repescagem) e a partida seguinte ainda não o tem.
  awaitingAdvance,

  /// Tem partida de mata-mata pela frente.
  playing,

  /// Campanha encerrada: título, pódio ou eliminação.
  ended,
}

/// O que a fase de grupos já decidiu sobre a vaga do atleta no mata-mata.
enum FocusGroupSeat {
  /// O grupo dele ainda joga.
  open,

  /// O grupo ainda joga, mas o título já não está ao alcance; a disputa de 3º
  /// lugar é que sai da colocação final.
  openForThirdPlace,

  /// Grupo encerrado, dentro das vagas; o servidor só o põe na chave quando
  /// todos os grupos da categoria fecham.
  qualified,

  /// Grupo encerrado, e a vaga depende da comparação com os outros.
  undecided,

  /// "Todos contra todos": 3º e 4º do grupo ainda jogam entre si.
  thirdPlace,

  /// Grupo encerrado, fora das vagas.
  out,
}

/// Uma fase do caminho depois da próxima partida.
class FocusBracketStep {
  const FocusBracketStep({
    required this.label,
    this.match,
    this.scheduleTime,
    this.opponentTeamId,
    this.hasBye = false,
  });

  final String label;

  /// `null` quando a fase tem várias partidas e não dá para saber qual delas
  /// seria a do atleta.
  final TournamentMatch? match;
  final DateTime? scheduleTime;

  /// Só quando a dupla do outro lado já está definida.
  final String? opponentTeamId;

  /// Parte das duplas folga nesta fase, e ainda não se sabe se o atleta é uma.
  final bool hasBye;
}

/// Como a campanha terminou.
class FocusBracketOutcome {
  const FocusBracketOutcome({this.place, this.match, this.phaseLabel});

  /// 1 a 4, quando saiu da final ou da disputa de 3º lugar.
  final int? place;

  /// A partida que decidiu; `null` para quem não passou dos grupos.
  final TournamentMatch? match;
  final String? phaseLabel;
}

class FocusBracketView {
  const FocusBracketView({
    required this.stage,
    this.winsToTitle,
    this.winsDone = 0,
    this.next,
    this.steps = const [],
    this.outcome,
    this.seat,
    this.groupsPending = false,
  });

  final FocusBracketStage stage;

  /// `null` quando não dá para afirmar: a tela mostra o caminho sem número.
  final int? winsToTitle;

  /// Vitórias do atleta no mata-mata até aqui, sem a disputa de 3º lugar.
  final int winsDone;
  final TournamentMatch? next;
  final List<FocusBracketStep> steps;
  final FocusBracketOutcome? outcome;

  /// Só em [FocusBracketStage.awaitingSeat], e `null` sem fase de grupos.
  final FocusGroupSeat? seat;

  /// Algum grupo da categoria ainda não fechou.
  final bool groupsPending;
}

bool isThirdPlaceMatch(TournamentMatch m) {
  final type = m.matchType.trim().toLowerCase();
  return type.contains('third') || type.contains('3rd');
}

bool _isPending(TournamentMatch m) =>
    !TournamentMatchStatus.isCompleted(m.status) &&
    !TournamentMatchStatus.isCanceled(m.status);

bool _isDecided(TournamentMatch m) =>
    TournamentMatchStatus.isCompleted(m.status) &&
    (m.winnerId?.trim() ?? '').isNotEmpty;

/// [campaignEnded] vem de `athleteFocusCampaignEnded`, a mesma resposta do
/// Agora: sem ela, quem caiu nos grupos leria "3 vitórias do título". Ela só
/// olha as vagas do título, então aqui a de 3º lugar tem a palavra final.
FocusBracketView focusBracketViewOf({
  required List<TournamentMatch> matches,
  required String categoryId,
  required Set<String> myTeamIds,
  required bool isDoubleElimination,
  required bool campaignEnded,
  int qualifiersPerGroup = 2,
  int overallQualifiers = 0,
  int extraQualifiers = 0,
}) {
  final category = [
    for (final m in matches)
      if (m.categoryId == categoryId && !m.isKingOfCourt && !m.isKingOfBeach) m,
  ];
  final bracket = bracketMatchesForCategory(category, categoryId);
  final mine = [
    for (final m in bracket)
      if (matchSideOfAnyTeam(m, myTeamIds) != null) m,
  ]..sort((a, b) => a.matchNumber.compareTo(b.matchNumber));

  final wins = myTeamIds.isEmpty
      ? null
      : winsToTitleOf(
          category,
          categoryId,
          myTeamIds,
          isDoubleElimination: isDoubleElimination,
        );
  if (wins == 0) {
    return FocusBracketView(
      stage: FocusBracketStage.ended,
      outcome: _outcomeOf(mine, category, categoryId, myTeamIds),
    );
  }

  final path = happyPathOf(category, categoryId, myTeamIds);
  final next =
      path?.first ?? _nextWithoutPath(mine, myTeamIds, isDoubleElimination);
  // Categoria que só classifica para outra não tem final: a conta por fases
  // devolveria um número, mas não há título no fim dela.
  final hasFinal = bracket.any(isFinalMatchTypeOf);

  if (next != null) {
    // A fiação e a contagem por fases precisam concordar; se não, vale a
    // contagem e as fases aparecem sem partida.
    final wired = path != null && (isDoubleElimination || path.length == wins);
    return FocusBracketView(
      stage: FocusBracketStage.playing,
      // `winsToTitleOf` conta por rodada, e a disputa de 3º lugar divide a dela
      // com a final: quem chega lá pelo grupo, sem derrota na chave, leria 1.
      winsToTitle: hasFinal && !isThirdPlaceMatch(next) ? wins : null,
      winsDone: mine
          .where(
            (m) =>
                _isDecided(m) &&
                !isThirdPlaceMatch(m) &&
                matchWonByAnyTeam(m, myTeamIds),
          )
          .length,
      next: next,
      steps: wired
          ? _wiredSteps(path, category)
          : isDoubleElimination || wins == null
          ? const []
          : _roundSteps(bracket, category, categoryId, wins).skip(1).toList(),
    );
  }

  if (mine.isNotEmpty) {
    final outcome = _outcomeOf(mine, category, categoryId, myTeamIds);
    // Na dupla eliminação uma derrota só não encerra nada: a vaga na
    // repescagem é que ainda não foi preenchida.
    final ended = campaignEnded || (outcome != null && outcome.place != null);
    return ended
        ? FocusBracketView(stage: FocusBracketStage.ended, outcome: outcome)
        : const FocusBracketView(stage: FocusBracketStage.awaitingAdvance);
  }

  final seat = focusGroupSeatOf(
    category: category,
    myTeamIds: myTeamIds,
    campaignEnded: campaignEnded,
    qualifiersPerGroup: qualifiersPerGroup,
    overallQualifiers: overallQualifiers,
    extraQualifiers: extraQualifiers,
  );
  if (seat == FocusGroupSeat.out || (seat == null && campaignEnded)) {
    return const FocusBracketView(
      stage: FocusBracketStage.ended,
      outcome: FocusBracketOutcome(),
    );
  }
  if (bracket.isEmpty) {
    final pool = category.where((m) => m.isPoolMatch);
    return FocusBracketView(
      stage: pool.isEmpty
          ? FocusBracketStage.noBracket
          : pool.any(_isPending)
          ? FocusBracketStage.groupsOpen
          : FocusBracketStage.awaitingDraw,
    );
  }
  final groupsPending = _anyGroupOpen(category);
  if (seat == FocusGroupSeat.thirdPlace ||
      seat == FocusGroupSeat.openForThirdPlace) {
    final third = bracket.where(isThirdPlaceMatch).first;
    return FocusBracketView(
      stage: FocusBracketStage.awaitingSeat,
      seat: seat,
      groupsPending: groupsPending,
      steps: [
        FocusBracketStep(
          label: focusBracketPhaseLabel(third, category),
          match: third,
          scheduleTime: third.scheduleTime,
        ),
      ],
    );
  }
  return FocusBracketView(
    stage: FocusBracketStage.awaitingSeat,
    seat: seat,
    groupsPending: groupsPending,
    // Com folga na primeira rodada o número depende de onde o atleta cair.
    winsToTitle: hasFinal && !bracket.any((m) => focusIsBye(m, bracket))
        ? wins
        : null,
    steps: isDoubleElimination || wins == null
        ? const []
        : _roundSteps(bracket, category, categoryId, wins),
  );
}

/// Os grupos como o servidor os vê antes de preencher a chave: completo é ter
/// todos os jogos encerrados E com vencedor.
bool _anyGroupOpen(List<TournamentMatch> category) {
  final pool = category.where((m) => m.isPoolMatch).toList();
  return {for (final m in pool) m.poolId.trim()}.any((id) {
    final games = [
      for (final m in pool)
        if (m.poolId.trim() == id) m,
    ];
    return !isPoolRoundRobinComplete(id, teamIdsInPool(games), games);
  });
}

/// `null` quando o atleta não está em grupo nenhum.
///
/// A classificação é a de [computePoolStandings] e a leitura das vagas é a das
/// mesmas funções que a seção Grupo consulta.
FocusGroupSeat? focusGroupSeatOf({
  required List<TournamentMatch> category,
  required Set<String> myTeamIds,
  required bool campaignEnded,
  required int qualifiersPerGroup,
  int overallQualifiers = 0,
  int extraQualifiers = 0,
}) {
  final poolId = category
      .where((m) => m.isPoolMatch && matchSideOfAnyTeam(m, myTeamIds) != null)
      .firstOrNull
      ?.poolId
      .trim();
  if (poolId == null || poolId.isEmpty) return null;
  final pool = [
    for (final m in category)
      if (m.isPoolMatch && m.poolId.trim() == poolId) m,
  ];
  final teamIds = teamIdsInPool(pool);

  // As vagas do mata-mata que este grupo ainda vai preencher, por colocação.
  final slots = [
    for (final m in category)
      if (!m.isPoolMatch)
        for (final (id, description) in [
          (m.teamAId, m.teamADescription),
          (m.teamBId, m.teamBDescription),
        ])
          if (id.trim().isEmpty)
            if (_groupSlot.firstMatch(description?.trim() ?? '') case final s?)
              if (s[2] == poolId)
                (place: int.parse(s[1]!), third: isThirdPlaceMatch(m)),
  ];

  if (!isPoolRoundRobinComplete(poolId, teamIds, pool)) {
    if (!campaignEnded) return FocusGroupSeat.open;
    return slots.any((s) => s.third)
        ? FocusGroupSeat.openForThirdPlace
        : FocusGroupSeat.out;
  }

  final rank =
      computePoolStandings(
        poolId,
        teamIds,
        pool,
      ).indexWhere(myTeamIds.contains) +
      1;
  // A vaga desenhada na chave vale mais que a regra declarada na categoria.
  final mine = slots.where((s) => s.place == rank);
  if (mine.isNotEmpty) {
    return mine.every((s) => s.third)
        ? FocusGroupSeat.thirdPlace
        : FocusGroupSeat.qualified;
  }
  if (campaignEnded) return FocusGroupSeat.out;

  final byComparison = overallQualifiers > 0
      ? overallQualificationOf(categoryMatches: category, myTeamIds: myTeamIds)
      : isExtraQualifiersMode(
          qualifiersPerGroup: qualifiersPerGroup,
          extraQualifiers: extraQualifiers,
        )
      ? extraQualificationOf(
          categoryMatches: category,
          myTeamIds: myTeamIds,
          qualifiersPerGroup: qualifiersPerGroup,
          extraQualifiers: extraQualifiers,
        )
      : null;
  return switch (byComparison) {
    OverallQualification.qualified => FocusGroupSeat.qualified,
    OverallQualification.eliminated => FocusGroupSeat.out,
    OverallQualification.open => FocusGroupSeat.undecided,
    null =>
      rank <= qualifiersPerGroup
          ? FocusGroupSeat.qualified
          : FocusGroupSeat.out,
  };
}

/// Folga: partida da primeira rodada com um lado só ocupado, por dupla ou por
/// vaga de grupo. Nas rodadas seguintes o lado vazio espera um vencedor.
bool focusIsBye(TournamentMatch match, List<TournamentMatch> bracket) {
  if (isThirdPlaceMatch(match) || isFinalMatchTypeOf(match)) return false;
  if (bracket.any((m) => !isThirdPlaceMatch(m) && m.round < match.round)) {
    return false;
  }
  return _isEmptySide(match.teamAId, match.teamADescription) !=
      _isEmptySide(match.teamBId, match.teamBDescription);
}

bool _isEmptySide(String id, String? description) =>
    id.trim().isEmpty && (description?.trim() ?? '').isEmpty;

/// A próxima partida quando a fiação não leva ao título: disputa de 3º lugar,
/// torneio antigo sem `winnerAdvance` ou planta quebrada.
TournamentMatch? _nextWithoutPath(
  List<TournamentMatch> mine,
  Set<String> myTeamIds,
  bool isDoubleElimination,
) {
  if (!isDoubleElimination) {
    return pendingKnockoutsOf(mine, myTeamIds).firstOrNull;
  }
  // Aqui `round` não ordena nada (WB e LB numeram cada uma a sua), então o bye
  // se reconhece pelo slot vazio com outra pendente do atleta mais à frente.
  final pending = mine.where(_isPending).toList();
  return pending
          .where((m) => m.teamAId.isNotEmpty && m.teamBId.isNotEmpty)
          .firstOrNull ??
      pending.lastOrNull;
}

FocusBracketOutcome? _outcomeOf(
  List<TournamentMatch> mine,
  List<TournamentMatch> category,
  String categoryId,
  Set<String> myTeamIds,
) {
  final decided = mine.where(_isDecided).toList();
  FocusBracketOutcome outcome(TournamentMatch m, [int? place]) =>
      FocusBracketOutcome(
        place: place,
        match: m,
        phaseLabel: focusBracketPhaseLabel(m, category),
      );

  TournamentMatch lastWhere(bool Function(TournamentMatch) test) =>
      decided.lastWhere(test);
  // A colocação é a mesma que a arte da campanha estampa.
  switch (campaignPlacementOf(category, categoryId, myTeamIds)) {
    case CampaignPlacement.champion:
      return outcome(lastWhere(isFinalMatchTypeOf), 1);
    case CampaignPlacement.runnerUp:
      return outcome(lastWhere(isFinalMatchTypeOf), 2);
    case CampaignPlacement.third:
      return outcome(lastWhere(isThirdPlaceMatch), 3);
    case CampaignPlacement.none:
      break;
  }
  // Ela não distingue o 4º lugar de quem parou antes.
  final third = decided.where(isThirdPlaceMatch).firstOrNull;
  if (third != null) return outcome(third, 4);
  final loss = decided
      .where((m) => !matchWonByAnyTeam(m, myTeamIds))
      .lastOrNull;
  return loss == null ? null : outcome(loss);
}

List<FocusBracketStep> _wiredSteps(
  List<TournamentMatch> path,
  List<TournamentMatch> category,
) => [
  for (var i = 1; i < path.length; i++)
    FocusBracketStep(
      label: focusBracketPhaseLabel(path[i], category),
      match: path[i],
      scheduleTime: path[i].scheduleTime,
      opponentTeamId: switch (path[i - 1].winnerAdvanceSlot) {
        'A' when path[i].teamBId.isNotEmpty => path[i].teamBId,
        'B' when path[i].teamAId.isNotEmpty => path[i].teamAId,
        _ => null,
      },
    ),
];

/// As últimas [wins] fases da eliminação simples.
///
/// O horário só sai quando é o mesmo em toda a fase: o de uma partida qualquer
/// mandaria o atleta para a quadra na hora de outra dupla.
List<FocusBracketStep> _roundSteps(
  List<TournamentMatch> bracket,
  List<TournamentMatch> category,
  String categoryId,
  int wins,
) {
  final rounds = knockoutRounds(category, categoryId);
  if (wins > rounds.length) return const [];
  final steps = <FocusBracketStep>[];
  for (final round in rounds.sublist(rounds.length - wins)) {
    // A disputa de 3º lugar tem o mesmo `round` da final.
    final inRound = [
      for (final m in bracket)
        if (m.round == round && !isThirdPlaceMatch(m)) m,
    ];
    if (inRound.isEmpty) continue;
    final only = inRound.length == 1 ? inRound.single : null;
    final times = {for (final m in inRound) m.scheduleTime};
    steps.add(
      FocusBracketStep(
        label: focusBracketPhaseLabel(inRound.first, category),
        match: only,
        scheduleTime: times.length == 1 ? times.single : null,
        hasBye: inRound.any((m) => focusIsBye(m, bracket)),
      ),
    );
  }
  return steps;
}

/// "Quartas de final", "Semifinal", "Repescagem · Rodada 2".
///
/// Parte de [matchPhaseDisplayLabel] e troca o que ali é sigla ou plural: "LB2"
/// é vocabulário de quem monta a chave, e no caminho cada fase é UMA partida.
String focusBracketPhaseLabel(
  TournamentMatch match,
  List<TournamentMatch> categoryMatches,
) {
  final type = match.matchType.trim().toLowerCase();
  if (type == 'wb') return 'Vencedores · Rodada ${match.round}';
  if (type == 'lb') return 'Repescagem · Rodada ${match.round}';
  if (isThirdPlaceMatch(match)) return 'Disputa do 3º lugar';
  if (isFinalMatchTypeOf(match)) {
    final isDouble = categoryMatches.any(
      (m) => m.matchType.trim().toLowerCase() == 'wb',
    );
    return isDouble ? 'Grande final' : 'Final';
  }
  final label = matchPhaseDisplayLabel(
    match,
    categoryMatches: categoryMatches,
  ).toLowerCase();
  if (label == 'semifinais') return 'Semifinal';
  return label.isEmpty ? label : label[0].toUpperCase() + label.substring(1);
}

/// De onde vem quem ainda não está definido: "Vencedor do Jogo 12",
/// "1º do Grupo A". `null` quando a chave não diz.
String? focusSlotSourceLabel(
  TournamentMatch match,
  String side,
  List<TournamentMatch> bracket,
) {
  final raw =
      (side == 'A' ? match.teamADescription : match.teamBDescription)?.trim() ??
      '';
  if (raw.isNotEmpty) {
    final fed = _fedBy.firstMatch(raw);
    if (fed != null) return '${fed[1]} do Jogo ${fed[2]}';
    final group = _groupSlot.firstMatch(raw);
    if (group != null) return '${group[1]}º do Grupo ${group[2]}';
    return raw;
  }
  for (final m in bracket) {
    if (m.winnerAdvanceMatchNumber == match.matchNumber &&
        m.winnerAdvanceSlot == side) {
      return 'Vencedor do Jogo ${m.matchNumber}';
    }
    if (m.loserAdvanceMatchNumber == match.matchNumber &&
        m.loserAdvanceSlot == side) {
      return 'Perdedor do Jogo ${m.matchNumber}';
    }
  }
  return null;
}

final _fedBy = RegExp(
  r'^(Vencedor|Perdedor)(?:\s+d[oe])?\s+Jogo\s+#?(\d+)$',
  caseSensitive: false,
);
final _groupSlot = RegExp(
  r'^(\d+)º\s+(?:do\s+)?Grupo\s+(\S+)$',
  caseSensitive: false,
);

/// "1ºA" a partir da vaga de grupo ("1º Grupo A"). O servidor mantém o texto da
/// vaga depois de a dupla entrar nela, então ele é a semente dela na chave.
String? focusGroupSeedOf(String? description) {
  final slot = _groupSlot.firstMatch(description?.trim() ?? '');
  return slot == null ? null : '${slot[1]}º${slot[2]}';
}

/// A semente de cada dupla, para as fases em que a vaga já é "Vencedor Jogo #N".
Map<String, String> focusGroupSeedsByTeam(List<TournamentMatch> bracket) {
  final seeds = <String, String>{};
  for (final m in bracket) {
    for (final (id, description) in [
      (m.teamAId, m.teamADescription),
      (m.teamBId, m.teamBDescription),
    ]) {
      final seed = focusGroupSeedOf(description);
      if (id.isNotEmpty && seed != null) seeds.putIfAbsent(id, () => seed);
    }
  }
  return seeds;
}

/// A rodada que a prévia da chave mostra.
class FocusBracketRound {
  const FocusBracketRound({
    required this.label,
    required this.matches,
    required this.total,
  });

  final String label;
  final List<TournamentMatch> matches;

  /// Quantas partidas a rodada tem; [matches] pode trazer só parte delas.
  final int total;
}

/// A rodada de [mine] (a próxima partida do atleta, ou a que encerrou a
/// campanha) ou, sem ela, a primeira ainda em aberto.
///
/// Rodada grande sai em blocos de [limit], e o bloco é o do atleta: são os
/// vizinhos dele na chave, de onde vêm os próximos adversários.
FocusBracketRound? focusCurrentRoundOf(
  List<TournamentMatch> bracket,
  TournamentMatch? mine, {
  int limit = 4,
}) {
  final rounds = groupBracketMatchesByRound(bracket);
  if (rounds.isEmpty) return null;
  final round =
      rounds
          .where((r) => mine != null && r.matches.any((m) => m.id == mine.id))
          .firstOrNull ??
      rounds.where((r) => r.matches.any(_isPlayable)).firstOrNull ??
      rounds.last;
  final index = mine == null
      ? 0
      : round.matches.indexWhere((m) => m.id == mine.id);
  final start = index <= 0 ? 0 : index ~/ limit * limit;
  return FocusBracketRound(
    label: focusBracketPhaseLabel(round.matches.first, bracket),
    matches: round.matches.skip(start).take(limit).toList(),
    total: round.matches.length,
  );
}

/// Um bye fica `Scheduled` para sempre: contá-lo como aberto prenderia a prévia
/// na primeira rodada.
bool _isPlayable(TournamentMatch m) {
  return _isPending(m) &&
      !_isEmptySide(m.teamAId, m.teamADescription) &&
      !_isEmptySide(m.teamBId, m.teamBDescription);
}

/// "17:00" no fuso do evento, com o dia à parte quando não é hoje
/// ("Dom 28/12").
({String time, String? day}) focusBracketClock(DateTime at, DateTime now) {
  final local = toNexagoEventLocal(at);
  final today = toNexagoEventLocal(now);
  String two(int n) => n.toString().padLeft(2, '0');
  final sameDay =
      local.year == today.year &&
      local.month == today.month &&
      local.day == today.day;
  const weekdays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
  return (
    time: '${two(local.hour)}:${two(local.minute)}',
    day: sameDay
        ? null
        : '${weekdays[local.weekday - 1]} ${two(local.day)}/${two(local.month)}',
  );
}
