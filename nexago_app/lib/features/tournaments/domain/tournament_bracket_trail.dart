import 'athlete_tournament_day_logic.dart';
import 'tournament_bracket_tracks.dart';
import 'tournament_match.dart';
import 'tournament_match_type.dart';
import 'tournament_matches_logic.dart';

/// "Minha trilha": a chave contada a partir do atleta — o que já jogou, o jogo
/// de agora e o caminho que ainda existe até a final.
///
/// É a abertura da tela "Chave e Jogos" para quem está inscrito na categoria.
/// Fica no domínio porque responde a perguntas de regra ("qual é o meu próximo
/// jogo?", "quem decide o meu adversário?", "ainda estou vivo?") que o widget
/// só desenha.

/// Como o passo se relaciona com o momento do atleta.
enum BracketTrailStepKind {
  /// Partida do atleta já encerrada (ou cancelada).
  played,

  /// A partida do atleta AGORA: chamada de quadra, ao vivo ou a próxima.
  /// Existe no máximo uma por trilha.
  current,

  /// Ainda não é dele: só acontece se o passo anterior terminar do jeito
  /// certo (vitória; na dupla eliminação, também derrota — ver
  /// [BracketTrailStep.viaLoss]).
  projected,
}

/// Onde o atleta está na categoria.
enum BracketTrailOutcome {
  /// Tem partida pendente (o passo [BracketTrailStepKind.current]).
  inPlay,

  /// Sem partida pendente e sem desfecho: terminou os grupos e o mata-mata
  /// ainda não foi sorteado, ou a próxima partida ainda não foi criada.
  awaitingBracket,

  champion,
  runnerUp,
  thirdPlace,

  /// Perdeu numa partida sem caminho de volta.
  eliminated,
}

class BracketTrailStep {
  const BracketTrailStep({
    required this.match,
    required this.phaseLabel,
    required this.kind,
    this.won,
    this.viaLoss = false,
    this.isConfirmed = false,
    this.opponentFeeder,
  });

  final TournamentMatch match;

  /// "Grupo A", "Oitavas de final", "Semifinais", "Final", "3º lugar" e, na
  /// dupla eliminação, "Principal R2" / "Repescagem R1".
  final String phaseLabel;

  final BracketTrailStepKind kind;

  /// Só em [BracketTrailStepKind.played]: `true` venceu, `false` perdeu,
  /// `null` sem vencedor gravado (cancelada, W.O. sem registro).
  final bool? won;

  /// Passo projetado alcançado por DERROTA no passo anterior (repescagem da
  /// dupla eliminação). `false` no caminho normal de vitória.
  final bool viaLoss;

  /// Só em [BracketTrailStepKind.projected]: a partida JÁ é do atleta, não
  /// depende do resultado da anterior — os outros jogos do grupo dele. Não
  /// cabe "se vencer" nem "se perder" aqui.
  final bool isConfirmed;

  /// Partida ainda NÃO encerrada que decide o adversário deste passo — o
  /// "de olho" da trilha ("seu adversário sai de #26, ao vivo 4–3").
  /// `null` quando o adversário já está definido ou não há fiação para saber.
  final TournamentMatch? opponentFeeder;
}

class BracketTrail {
  const BracketTrail({
    required this.teamId,
    required this.steps,
    required this.outcome,
    this.stoppedAtPhaseLabel,
  });

  /// A equipe do atleta nesta categoria (uma das recebidas em
  /// `athleteTeamIds`).
  final String teamId;

  /// Em ordem de leitura: jogadas (cronológico), a atual, as projetadas (da
  /// mais próxima para a final). O destino de derrota
  /// ([BracketTrailStep.viaLoss]) vem logo depois da atual, antes do caminho
  /// de vitória.
  final List<BracketTrailStep> steps;

  final BracketTrailOutcome outcome;

  /// Só em [BracketTrailOutcome.eliminated]: a fase em que parou
  /// ("Quartas de final").
  final String? stoppedAtPhaseLabel;

  BracketTrailStep? get current {
    for (final step in steps) {
      if (step.kind == BracketTrailStepKind.current) return step;
    }
    return null;
  }

  Iterable<BracketTrailStep> get played =>
      steps.where((s) => s.kind == BracketTrailStepKind.played);

  Iterable<BracketTrailStep> get projected =>
      steps.where((s) => s.kind == BracketTrailStepKind.projected);

  int get wins => played.where((s) => s.won == true).length;

  int get losses => played.where((s) => s.won == false).length;

  /// O passo cujo adversário ainda está sendo decidido em quadra: primeiro o
  /// atual, depois o primeiro projetado — o do caminho de vitória antes do de
  /// derrota. É o cartão "de olho" da trilha.
  BracketTrailStep? get watchStep {
    BracketTrailStep? viaLoss;
    for (final step in steps) {
      if (step.kind == BracketTrailStepKind.played) continue;
      if (step.opponentFeeder == null) continue;
      if (!step.viaLoss) return step;
      viaLoss ??= step;
    }
    return viaLoss;
  }
}

/// Monta a trilha do atleta numa categoria.
///
/// [categoryMatches] são TODAS as partidas da categoria (grupos + mata-mata);
/// a função ignora o que não é duelo. Devolve `null` quando nenhuma das
/// [athleteTeamIds] joga na categoria — aí a tela abre direto na chave
/// completa.
BracketTrail? buildBracketTrail({
  required List<TournamentMatch> categoryMatches,
  required Set<String> athleteTeamIds,
}) {
  // Rei/Rainha da Praia é duelo, mas não é chave: ninguém avança de um jogo
  // para outro, e perder uma rodada não elimina.
  final duels = [
    for (final m in categoryMatches)
      if (m.isDuel && !m.isKingOfBeach) m,
  ];
  final bracket = bracketMatchesForCategory(duels, '');
  final teamId = _trailTeamId(duels, bracket, athleteTeamIds);
  if (teamId == null) return null;

  return _TrailBuilder(
    teamId: teamId,
    mine: [
      for (final m in duels)
        if (matchInvolvesTeam(m, teamId) && !isConsumedBracketBye(m, bracket))
          m,
    ],
    pools: poolMatchesForCategory(duels, ''),
    bracket: bracket,
  ).build();
}

/// BYE já consumido: partida de mata-mata com um lado só, cuja dupla JÁ está
/// na partida seguinte.
///
/// O gerador grava a folga como partida real (`Scheduled`, um lado vazio) que
/// nunca é jogada. Sem esta guarda ela seria "o próximo jogo" do atleta para
/// sempre e a primeira fase da chave nunca apareceria encerrada. O lado vazio
/// sozinho não basta: uma partida que espera o alimentador também o tem.
bool isConsumedBracketBye(
  TournamentMatch match,
  List<TournamentMatch> bracket,
) {
  if (!match.isBracketMatch || !_isPending(match) || match.isInProgress) {
    return false;
  }
  final a = match.teamAId.trim();
  final b = match.teamBId.trim();
  if (a.isEmpty == b.isEmpty) return false;
  final solo = a.isEmpty ? b : a;

  final destination = match.winnerAdvanceMatchNumber;
  if (destination != null) {
    return bracket.any(
      (m) => m.matchNumber == destination && matchInvolvesTeam(m, solo),
    );
  }
  // Chave sem fiação: a mesma dupla numa fase posterior diz a mesma coisa.
  final order = bracketGroupSortOrder(match);
  return bracket.any(
    (m) => bracketGroupSortOrder(m) > order && matchInvolvesTeam(m, solo),
  );
}

/// Final ou Grand Final pelo tipo gravado.
bool isBracketFinalType(TournamentMatch match) =>
    switch (TournamentMatchType.canonicalKey(match.matchType)) {
      'final' || 'grand final' => true,
      _ => false,
    };

bool isBracketThirdPlaceType(TournamentMatch match) =>
    TournamentMatchType.canonicalKey(match.matchType) == 'third place';

/// A partida que vale o título, ou `null` se a chave não chega a uma.
///
/// Com Final e Grand Final na mesma chave, é a Grand Final. Sem nenhuma das
/// duas, a última rodada `knockout` com um jogo só faz o papel: há chaves
/// gravadas inteiras com o tipo genérico.
TournamentMatch? decisiveBracketMatch(List<TournamentMatch> bracket) {
  final groups = groupBracketMatchesByRound([
    for (final m in bracket)
      if (!isBracketThirdPlaceType(m)) m,
  ]);
  if (groups.isEmpty) return null;
  for (final group in groups.reversed) {
    if (isBracketFinalType(group.matches.first)) return group.matches.last;
  }
  final last = groups.last.matches;
  final isKnockout =
      TournamentMatchType.canonicalKey(last.first.matchType) == 'knockout';
  return isKnockout && last.length == 1 ? last.single : null;
}

bool _isPending(TournamentMatch m) => !m.isCompleted && !m.isCanceled;

/// A equipe do atleta na categoria. Com mais de uma (reinscrição com outro
/// parceiro), vale a que ainda tem jogo; empatadas, a que tem mais partidas.
String? _trailTeamId(
  List<TournamentMatch> duels,
  List<TournamentMatch> bracket,
  Set<String> athleteTeamIds,
) {
  String? best;
  var bestScore = (pending: false, count: 0);
  for (final raw in athleteTeamIds) {
    final id = raw.trim();
    final own = duels.where((m) => matchInvolvesTeam(m, id)).toList();
    if (own.isEmpty) continue;
    final score = (
      pending: own.any(
        (m) => _isPending(m) && !isConsumedBracketBye(m, bracket),
      ),
      count: own.length,
    );
    final wins = score.pending == bestScore.pending
        ? score.count > bestScore.count
        : score.pending;
    if (best == null || wins) {
      best = id;
      bestScore = score;
    }
  }
  return best;
}

class _TrailBuilder {
  _TrailBuilder({
    required this.teamId,
    required this.mine,
    required this.pools,
    required this.bracket,
  }) : decisive = decisiveBracketMatch(bracket) {
    for (final m in bracket) {
      if (m.matchNumber > 0) _byNumber.putIfAbsent(m.matchNumber, () => m);
    }
    for (final group in groupMatchesByPool(pools)) {
      for (final m in group.matches) {
        _labels[m.id] = group.poolLabel;
      }
    }
    _labels.addAll(bracketPhaseLabels(bracket, title: decisive));
    // Final gravada como `knockout`: o rótulo por contagem diria
    // "Eliminatórias" justo no jogo do título.
    final title = decisive;
    if (title != null && !isBracketFinalType(title)) {
      _labels[title.id] = 'Final';
    }
  }

  final String teamId;

  /// Partidas do atleta, já sem byes consumidos.
  final List<TournamentMatch> mine;
  final List<TournamentMatch> pools;
  final List<TournamentMatch> bracket;
  final TournamentMatch? decisive;

  final _byNumber = <int, TournamentMatch>{};
  final _labels = <String, String>{};

  BracketTrail build() {
    final played = _chronological([
      for (final m in mine)
        if (!_isPending(m)) m,
    ]);
    final pending = mine.where(_isPending).toList()..sort(_comparePending);
    final current = pending.firstOrNull;
    final (outcome, stoppedAt) = current != null
        ? (BracketTrailOutcome.inPlay, null)
        : _outcomeOf(played);

    return BracketTrail(
      teamId: teamId,
      steps: [
        // Cancelada entra na linha do tempo, sem vencedor: sumir com o jogo
        // deixaria o atleta procurando por ele.
        for (final m in played)
          BracketTrailStep(
            match: m,
            phaseLabel: _labelOf(m),
            kind: BracketTrailStepKind.played,
            won: _wonOf(m),
          ),
        if (current != null) ...[
          BracketTrailStep(
            match: current,
            phaseLabel: _labelOf(current),
            kind: BracketTrailStepKind.current,
            opponentFeeder: _feederOf(current),
          ),
          ..._projectedFrom(current, pending.skip(1)),
        ],
      ],
      outcome: outcome,
      stoppedAtPhaseLabel: stoppedAt,
    );
  }

  String _labelOf(TournamentMatch m) => _labels[m.id] ?? '';

  /// `null` sem vencedor confiável: cancelada, W.O. sem registro ou
  /// `winnerId` que não é nenhum dos dois lados.
  bool? _wonOf(TournamentMatch m) {
    if (!m.isCompleted || m.winnerSide == null) return null;
    return m.athleteTeamWon(teamId);
  }

  /// Hora de fim/início/agendada, depois o número. Se falta a hora de alguma,
  /// vale o número para todas: misturar os dois critérios não dá uma ordem
  /// consistente, e `matchNumber` é cronológico no gerador.
  List<TournamentMatch> _chronological(List<TournamentMatch> matches) {
    DateTime? timeOf(TournamentMatch m) =>
        m.matchEndedAt ?? m.matchStartedAt ?? m.scheduleTime;
    final allTimed = matches.every((m) => timeOf(m) != null);
    return matches
      ..sort((a, b) {
        if (allTimed) {
          final byTime = timeOf(a)!.compareTo(timeOf(b)!);
          if (byTime != 0) return byTime;
        }
        return a.matchNumber.compareTo(b.matchNumber);
      });
  }

  /// Chamada > ao vivo > agendada mais próxima > fila.
  int _comparePending(TournamentMatch a, TournamentMatch b) {
    final byPriority = athleteMatchPriority(
      a,
      teamId,
    ).compareTo(athleteMatchPriority(b, teamId));
    if (byPriority != 0) return byPriority;
    final aTime = a.scheduleTime;
    final bTime = b.scheduleTime;
    if (aTime != null && bTime != null) {
      final byTime = aTime.compareTo(bTime);
      if (byTime != 0) return byTime;
    } else if (aTime != null || bTime != null) {
      return aTime != null ? -1 : 1;
    }
    final byQueue = a.queueOrder.compareTo(b.queueOrder);
    if (byQueue != 0) return byQueue;
    return a.matchNumber.compareTo(b.matchNumber);
  }

  List<BracketTrailStep> _projectedFrom(
    TournamentMatch current,
    Iterable<TournamentMatch> otherPending,
  ) {
    final seen = <String>{current.id, for (final m in otherPending) m.id};

    BracketTrailStep? advance(TournamentMatch from, {required bool viaLoss}) {
      final target = _byNumber[viaLoss
          ? from.loserAdvanceMatchNumber
          : from.winnerAdvanceMatchNumber];
      // `seen` também segura fiação circular (planta quebrada).
      if (target == null || !_isPending(target) || !seen.add(target.id)) {
        return null;
      }
      return BracketTrailStep(
        match: target,
        phaseLabel: _labelOf(target),
        kind: BracketTrailStepKind.projected,
        viaLoss: viaLoss,
        opponentFeeder: _feederOf(
          target,
          from: from,
          entrySlot: viaLoss ? from.loserAdvanceSlot : from.winnerAdvanceSlot,
        ),
      );
    }

    final steps = <BracketTrailStep>[];
    if (current.isBracketMatch) {
      final loss = advance(current, viaLoss: true);
      if (loss != null) steps.add(loss);
    }
    for (final m in otherPending) {
      steps.add(
        BracketTrailStep(
          match: m,
          phaseLabel: _labelOf(m),
          kind: BracketTrailStepKind.projected,
          isConfirmed: true,
          opponentFeeder: _feederOf(m),
        ),
      );
    }
    if (current.isBracketMatch) {
      var step = advance(current, viaLoss: false);
      while (step != null) {
        steps.add(step);
        step = advance(step.match, viaLoss: false);
      }
    }
    return steps;
  }

  /// A partida em aberto que decide o adversário em [match]. [from] e
  /// [entrySlot] dizem por onde o atleta entraria num passo projetado; numa
  /// partida que já é dele, o lado sai da própria partida.
  TournamentMatch? _feederOf(
    TournamentMatch match, {
    TournamentMatch? from,
    String? entrySlot,
  }) {
    if (!match.isBracketMatch) return null;
    final mySlot = match.sideOfTeam(teamId) ?? entrySlot;
    final a = match.teamAId.trim();
    final b = match.teamBId.trim();
    final opponentDefined = switch (mySlot) {
      'A' => b.isNotEmpty,
      'B' => a.isNotEmpty,
      _ => a.isNotEmpty || b.isNotEmpty,
    };
    if (opponentDefined) return null;

    final feeders = <TournamentMatch>[];
    for (final m in bracket) {
      if (m.id == from?.id || m.id == match.id) continue;
      final byWin = m.winnerAdvanceMatchNumber == match.matchNumber;
      final byLoss = m.loserAdvanceMatchNumber == match.matchNumber;
      if (!byWin && !byLoss) continue;
      final slot = byWin ? m.winnerAdvanceSlot : m.loserAdvanceSlot;
      // O alimentador do lado do próprio atleta não decide o adversário.
      if (mySlot != null && slot == mySlot) continue;
      feeders.add(m);
    }
    // Mais de um candidato só acontece com slot não gravado: não dá para
    // afirmar qual deles é.
    if (feeders.length != 1) return null;
    final feeder = feeders.single;
    return _isPending(feeder) && !matchInvolvesTeam(feeder, teamId)
        ? feeder
        : null;
  }

  /// Desfecho de quem não tem partida pendente.
  (BracketTrailOutcome, String?) _outcomeOf(List<TournamentMatch> played) {
    const awaiting = (BracketTrailOutcome.awaitingBracket, null);

    final title = decisive;
    if (title != null && matchInvolvesTeam(title, teamId)) {
      final won = _wonOf(title);
      if (won != null) {
        return (
          won ? BracketTrailOutcome.champion : BracketTrailOutcome.runnerUp,
          null,
        );
      }
    }

    final myBracket = played.where((m) => m.isBracketMatch);
    if (myBracket.isEmpty) {
      return _bracketClosedWithoutTeam()
          ? (BracketTrailOutcome.eliminated, 'Fase de grupos')
          : awaiting;
    }
    final last = myBracket.where((m) => m.isCompleted).lastOrNull;
    if (last == null) return awaiting;
    final won = _wonOf(last);
    if (isBracketThirdPlaceType(last)) {
      return switch (won) {
        true => (BracketTrailOutcome.thirdPlace, null),
        // O 4º lugar não tem desfecho próprio e a campanha acabou. O rótulo da
        // fase ("3º lugar") diria ao atleta uma colocação que não é a dele.
        false => (BracketTrailOutcome.eliminated, 'Disputa de 3º lugar'),
        null => awaiting,
      };
    }
    if (won != false || _lossHasWayBack(last)) return awaiting;
    return (BracketTrailOutcome.eliminated, _labelOf(last));
  }

  /// Perdeu [lost], mas ainda há vaga reservada para o perdedor: o servidor só
  /// não gravou a dupla lá. Dizer "eliminado" nessa janela seria falso.
  bool _lossHasWayBack(TournamentMatch lost) {
    final destination = lost.loserAdvanceMatchNumber;
    if (destination != null) {
      final target = _byNumber[destination];
      return target != null && _isPending(target);
    }
    // Chave sem fiação: a vaga ainda se anuncia pelo texto do slot.
    bool waitsLoser(String slotTeamId, String? description) {
      if (slotTeamId.trim().isNotEmpty) return false;
      final number = _loserPlaceholder.firstMatch(description ?? '')?.group(1);
      return number != null && int.tryParse(number) == lost.matchNumber;
    }

    return bracket.any(
      (m) =>
          _isPending(m) &&
          (waitsLoser(m.teamAId, m.teamADescription) ||
              waitsLoser(m.teamBId, m.teamBDescription)),
    );
  }

  /// O mata-mata já está todo preenchido e a dupla não está nele: parou nos
  /// grupos.
  ///
  /// Não simula classificação nem desempate — só lê as vagas. Enquanto houver
  /// uma que não seja alimentada por outro jogo da chave (vaga de grupo ainda
  /// aberta, chave sem fiação), a resposta é "não sei".
  bool _bracketClosedWithoutTeam() {
    if (bracket.isEmpty) return false;
    bool isFed(TournamentMatch target, String slot) => bracket.any(
          (m) =>
              (m.winnerAdvanceMatchNumber == target.matchNumber &&
                  m.winnerAdvanceSlot == slot) ||
              (m.loserAdvanceMatchNumber == target.matchNumber &&
                  m.loserAdvanceSlot == slot),
        );
    return bracket.every(
      (m) =>
          !_isPending(m) ||
          isConsumedBracketBye(m, bracket) ||
          ((m.teamAId.trim().isNotEmpty || isFed(m, 'A')) &&
              (m.teamBId.trim().isNotEmpty || isFed(m, 'B'))),
    );
  }
}

/// "Perdedor Jogo #29" — o texto que o gerador põe no slot à espera.
final _loserPlaceholder = RegExp(r'perdedor.*#\s*(\d+)', caseSensitive: false);
