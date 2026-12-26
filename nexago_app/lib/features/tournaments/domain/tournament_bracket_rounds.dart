import 'tournament_bracket_tracks.dart';
import 'tournament_bracket_trail.dart';
import 'tournament_match.dart';
import 'tournament_match_type.dart';
import 'tournament_matches_logic.dart';

/// "Chave completa": a chave em rodadas — uma fase por página, arrastando de
/// lado, com trilho de fases na base.
///
/// O domínio entrega as fases já ordenadas, o estado de cada uma, a ordem das
/// partidas alinhada com a fase seguinte e a fiação entre elas; o widget só
/// pagina e desenha os conectores.
///
/// Na dupla eliminação a chave vira DUAS sequências, uma por chave
/// ([BracketRounds.tracks]): as rodadas da principal ou da repescagem,
/// seguidas das semifinais e da decisão, que são as mesmas nas duas. Assim a
/// página vizinha é sempre a fase para onde o vencedor vai. Intercalar as duas
/// chaves numa fila só, como elas são jogadas, deixava "Principal R2" ao lado
/// de "Repescagem R2", para onde vão os perdedores.

enum BracketRoundsPhaseKind {
  /// Fase de grupos: [BracketRoundsPhase.pools] preenchido.
  groups,

  /// Rodada do mata-mata (Oitavas, Quartas, rodada 2 da repescagem…).
  knockout,

  /// Página de decisão: Final (e Grand Final) seguidas do 3º lugar.
  finals,
}

enum BracketRoundsPhaseStatus { done, live, upcoming }

class BracketRoundsPhase {
  const BracketRoundsPhase({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.kind,
    required this.status,
    required this.matches,
    required this.advanceIndex,
    required this.hasAthleteMatch,
    this.pools = const [],
    this.track,
  }) : assert(advanceIndex.length == matches.length);

  /// Estável entre rebuilds (para manter a página ao chegar dado novo).
  /// Grupos usa [groupsKey]; mata-mata usa `bracketGroupKey`; as semifinais
  /// da dupla eliminação, [semifinalsKey]; a decisão, [finalsKey].
  final String key;

  /// Título da página: "Fase de grupos", "Oitavas de final", "Final". Numa
  /// sequência da dupla eliminação a rodada vem sem a chave ("Rodada 2"): quem
  /// diz se é principal ou repescagem é [track].
  final String label;

  /// Rótulo do trilho, curto: "Grupos", "Oitavas", "Quartas", "Semi", "Final",
  /// "R2".
  final String shortLabel;

  /// A chave da dupla eliminação a que a fase pertence. `null` nas fases
  /// comuns às duas (grupos, semifinais, decisão) e fora da dupla eliminação.
  final BracketTrack? track;

  /// O nome da fase longe da página dela (atalho "Meu jogo", leitor de tela):
  /// "Quartas", "Semi", "Repescagem R2".
  String get standaloneLabel =>
      track == null ? shortLabel : '${track!.label} $shortLabel';

  final BracketRoundsPhaseKind kind;

  /// `live` se alguma partida está em andamento; `done` se todas as não
  /// canceladas terminaram; senão `upcoming`. A folga (bye) já consumida não
  /// conta: fica `Scheduled` para sempre e prenderia a primeira fase em aberto.
  final BracketRoundsPhaseStatus status;

  /// Partidas na ordem de exibição. No mata-mata, ordenadas para que as duas
  /// que alimentam o mesmo jogo da fase seguinte fiquem vizinhas. Em
  /// [BracketRoundsPhaseKind.finals]: Final/Grand Final primeiro, 3º lugar
  /// por último. Em grupos: todas, na ordem dos [pools].
  final List<TournamentMatch> matches;

  /// Para cada partida de [matches], o índice (em `matches` da PRÓXIMA fase)
  /// do jogo para onde o vencedor avança, ou `null` sem ligação desenhável
  /// (grupos, 3º lugar, Final, avanço que pula fase, chave sem fiação).
  final List<int?> advanceIndex;

  /// Alguma equipe do atleta joga nesta fase.
  final bool hasAthleteMatch;

  /// Só em [BracketRoundsPhaseKind.groups].
  final List<TournamentMatchPoolGroup> pools;

  int get doneCount => matches.where((m) => m.isCompleted).length;

  int get liveCount => matches.where((m) => m.isInProgress).length;

  static const groupsKey = '__grupos__';
  static const semifinalsKey = '__semifinais__';
  static const finalsKey = '__decisao__';
}

class BracketRounds {
  const BracketRounds({
    required this.phases,
    required this.initialPhaseIndex,
    this.athleteMatchId,
    this.track,
    this.tracks = const {},
  });

  /// As fases desta sequência. Na dupla eliminação, as da chave [track]: as
  /// rodadas dela, depois as semifinais e a decisão.
  final List<BracketRoundsPhase> phases;

  /// A chave desta sequência; `null` fora da dupla eliminação.
  final BracketTrack? track;

  /// Dupla eliminação: a sequência de cada chave. A de [track] é este próprio
  /// conteúdo ([phases], [initialPhaseIndex]), que é a chave em que a tela
  /// abre: a do jogo atual do atleta; sem ele, a de onde há jogo em quadra ou,
  /// na falta, a da primeira partida em aberto. Vazio fora da dupla
  /// eliminação — e nas sequências de dentro do mapa.
  final Map<BracketTrack, BracketRounds> tracks;

  bool get hasTracks => tracks.isNotEmpty;

  /// Página em que a chave abre: a fase da partida atual do atleta; sem
  /// atleta, a primeira fase ao vivo; senão a primeira não encerrada; com
  /// tudo encerrado, a última.
  final int initialPhaseIndex;

  /// A partida que o atalho "Meu jogo" foca: a pendente do atleta (chamada >
  /// ao vivo > próxima) ou, sem pendente, a última que ele jogou. `null` sem
  /// atleta na categoria.
  final String? athleteMatchId;

  bool get isEmpty => phases.isEmpty;

  /// Índice da fase que contém [matchId] NESTA sequência, ou `null`.
  int? phaseIndexOfMatch(String matchId) {
    for (var i = 0; i < phases.length; i++) {
      if (phases[i].matches.any((m) => m.id == matchId)) return i;
    }
    return null;
  }

  /// A chave em que [matchId] deve ser mostrada: a da rodada dele ou, numa
  /// semifinal, a chave de onde a partida vem (a final da repescagem aparece
  /// ligada à repescagem). `null` quando tanto faz (grupos, Final, 3º lugar),
  /// fora da dupla eliminação ou se a partida não está na chave.
  BracketTrack? trackOfMatch(String matchId) {
    for (final sequence in tracks.values) {
      for (final phase in sequence.phases) {
        for (final m in phase.matches) {
          if (m.id == matchId) return phase.track ?? bracketTrackOf(m);
        }
      }
    }
    return null;
  }
}

/// Monta as rodadas de uma categoria.
///
/// [categoryMatches] são TODAS as partidas da categoria; a função separa
/// grupos e mata-mata com as mesmas regras de `tournament_matches_logic.dart`.
/// [includeGroups] espelha `categoryHasGroupsPhase` da oferta: `false` esconde
/// a página de grupos mesmo havendo partidas com `poolId`.
BracketRounds buildBracketRounds({
  required List<TournamentMatch> categoryMatches,
  required Set<String> athleteTeamIds,
  bool includeGroups = true,
}) {
  // Rei/Rainha da Praia usa `poolId` para o grupo do rodízio e passaria por
  // fase de grupos; não é chave.
  final duels = [
    for (final m in categoryMatches)
      if (m.isDuel && !m.isKingOfBeach) m,
  ];
  final pools = includeGroups
      ? groupMatchesByPool(poolMatchesForCategory(duels, ''))
      : const <TournamentMatchPoolGroup>[];
  final bracket = bracketMatchesForCategory(duels, '');
  final groupMatches = [for (final pool in pools) ...pool.matches];

  bool isMine(TournamentMatch m) => matchInvolvesAnyTeam(m, athleteTeamIds);

  // Só o que está nas páginas: com os grupos escondidos, "Meu jogo" não pode
  // apontar para uma partida sem página.
  final trail = buildBracketTrail(
    categoryMatches: [...groupMatches, ...bracket],
    athleteTeamIds: athleteTeamIds,
  );
  final current = trail?.current?.match;
  final lastPlayed =
      trail?.played.where((s) => s.match.isCompleted).lastOrNull ??
          trail?.played.lastOrNull;
  final athleteMatchId = current?.id ?? lastPlayed?.match.id;

  BracketRounds sequence(BracketTrack? track) {
    final drafts = _knockoutDrafts(bracket, track);
    final links = _linkMatches(drafts);
    _alignWithNextPhases(drafts, links);
    if (track != null) _putFedSemifinalFirst(drafts, links);

    final phases = <BracketRoundsPhase>[
      if (pools.isNotEmpty)
        BracketRoundsPhase(
          key: BracketRoundsPhase.groupsKey,
          label: 'Fase de grupos',
          shortLabel: 'Grupos',
          kind: BracketRoundsPhaseKind.groups,
          status: _statusOf(groupMatches, bracket),
          matches: groupMatches,
          advanceIndex: List.filled(groupMatches.length, null),
          hasAthleteMatch: groupMatches.any(isMine),
          pools: pools,
        ),
      for (var i = 0; i < drafts.length; i++)
        BracketRoundsPhase(
          key: drafts[i].key,
          label: drafts[i].label,
          shortLabel: drafts[i].shortLabel,
          kind: drafts[i].kind,
          status: _statusOf(drafts[i].matches, bracket),
          matches: drafts[i].matches,
          advanceIndex: [
            for (final m in drafts[i].matches)
              _indexIn(
                i + 1 < drafts.length ? drafts[i + 1].matches : null,
                links[m.id]?.target,
              ),
          ],
          hasAthleteMatch: drafts[i].matches.any(isMine),
          track: drafts[i].track,
        ),
    ];
    if (phases.isEmpty) {
      return const BracketRounds(phases: [], initialPhaseIndex: 0);
    }
    return BracketRounds(
      phases: phases,
      initialPhaseIndex: _initialPhaseIndex(phases, current),
      athleteMatchId: athleteMatchId,
      track: track,
    );
  }

  if (!hasBothBracketTracks(bracket)) return sequence(null);

  final tracks = {
    for (final track in BracketTrack.values) track: sequence(track)
  };
  final initial = tracks[_initialTrack(bracket, current)]!;
  return BracketRounds(
    phases: initial.phases,
    initialPhaseIndex: initial.initialPhaseIndex,
    athleteMatchId: athleteMatchId,
    track: initial.track,
    tracks: tracks,
  );
}

/// A chave em que a dupla eliminação abre.
BracketTrack _initialTrack(
  List<TournamentMatch> bracket,
  TournamentMatch? athleteCurrent,
) {
  final mine = athleteCurrent == null ? null : bracketTrackOf(athleteCurrent);
  if (mine != null) return mine;
  // Sem jogo do atleta numa das chaves: onde há jogo em quadra; na falta, a
  // partida em aberto mais antiga (`bracket` vem na ordem das rodadas).
  final focus = bracket.where((m) => m.isInProgress).firstOrNull ??
      bracket
          .where(
            (m) =>
                !m.isCompleted &&
                !m.isCanceled &&
                !isConsumedBracketBye(m, bracket),
          )
          .firstOrNull;
  return (focus == null ? null : bracketTrackOf(focus)) ?? BracketTrack.winners;
}

class _PhaseDraft {
  _PhaseDraft({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.kind,
    required this.matches,
    this.track,
  });

  final String key;
  final String label;
  final String shortLabel;
  final BracketRoundsPhaseKind kind;
  final BracketTrack? track;
  List<TournamentMatch> matches;
}

/// Para onde vai o vencedor, e por qual lado entra lá (0 = A, 1 = B, 2 = não
/// gravado).
typedef _Link = ({TournamentMatch target, int slot});

/// Fases do mata-mata na ordem da tela, com a decisão reunida na última.
///
/// Com [track], a sequência de uma chave da dupla eliminação: só as rodadas
/// dela, e as partidas que valem vaga na Final reunidas em "Semifinais".
List<_PhaseDraft> _knockoutDrafts(
  List<TournamentMatch> bracket,
  BracketTrack? track,
) {
  final title = decisiveBracketMatch(bracket);
  final labels = bracketPhaseLabels(bracket, title: title);
  final semifinalIds = track == null
      ? const <String>{}
      : doubleEliminationSemifinalIds(bracket, title);
  final semifinals = <TournamentMatch>[];
  final finals = <TournamentMatch>[];
  final thirdPlace = <TournamentMatch>[];
  final drafts = <_PhaseDraft>[];
  for (final group in groupBracketMatchesByRound(bracket)) {
    final first = group.matches.first;
    if (isBracketThirdPlaceType(first)) {
      thirdPlace.addAll(group.matches);
      continue;
    }
    if (isBracketFinalType(first) || first.id == title?.id) {
      finals.addAll(group.matches);
      continue;
    }
    final own = <TournamentMatch>[];
    for (final m in group.matches) {
      (semifinalIds.contains(m.id) ? semifinals : own).add(m);
    }
    if (own.isEmpty) continue;
    // Tipo fora das duas chaves no meio de uma dupla eliminação não é de
    // nenhuma planta; se aparecer, fica nas duas sequências em vez de sumir.
    final groupTrack = track == null ? null : bracketTrackOf(first);
    if (groupTrack != null && groupTrack != track) continue;
    final label = groupTrack == null
        ? labels[first.id] ?? group.roundLabel
        : first.round > 0
            ? 'Rodada ${first.round}'
            : groupTrack.label;
    drafts.add(
      _PhaseDraft(
        key: bracketGroupKey(first),
        label: label,
        shortLabel: groupTrack != null && first.round > 0
            ? 'R${first.round}'
            : _shortLabelOf(label),
        kind: BracketRoundsPhaseKind.knockout,
        matches: own,
        track: groupTrack,
      ),
    );
  }
  if (semifinals.isNotEmpty) {
    drafts.add(
      _PhaseDraft(
        key: BracketRoundsPhase.semifinalsKey,
        label: 'Semifinais',
        shortLabel: 'Semi',
        kind: BracketRoundsPhaseKind.knockout,
        matches: semifinals
          ..sort((a, b) => a.matchNumber.compareTo(b.matchNumber)),
      ),
    );
  }
  if (finals.isNotEmpty || thirdPlace.isNotEmpty) {
    drafts.add(
      _PhaseDraft(
        key: BracketRoundsPhase.finalsKey,
        label: finals.isEmpty ? '3º lugar' : 'Final',
        shortLabel: finals.isEmpty ? '3º lugar' : 'Final',
        kind: BracketRoundsPhaseKind.finals,
        matches: [...finals, ...thirdPlace],
      ),
    );
  }
  return drafts;
}

/// Na sequência de uma chave, a semifinal que recebe o vencedor da rodada
/// anterior vem primeiro: é a que tem conector, e a outra (alimentada pela
/// outra chave) fica embaixo, solta.
void _putFedSemifinalFirst(List<_PhaseDraft> drafts, Map<String, _Link> links) {
  final at = drafts.indexWhere(
    (d) => d.key == BracketRoundsPhase.semifinalsKey,
  );
  if (at <= 0) return;
  final fed = {
    for (final m in drafts[at - 1].matches)
      if (links[m.id] case final link?) link.target.id,
  };
  final semifinals = drafts[at].matches;
  drafts[at].matches = [
    ...semifinals.where((m) => fed.contains(m.id)),
    ...semifinals.where((m) => !fed.contains(m.id)),
  ];
}

/// Ligação vencedor → partida seguinte, por id da partida de origem.
///
/// Só entram ligações para uma fase POSTERIOR: Final → Grand Final fica na
/// mesma página, e fiação que volta é planta quebrada.
Map<String, _Link> _linkMatches(List<_PhaseDraft> drafts) {
  final phaseOf = <String, int>{};
  final byNumber = <int, TournamentMatch>{};
  for (var i = 0; i < drafts.length; i++) {
    for (final m in drafts[i].matches) {
      phaseOf[m.id] = i;
      if (m.matchNumber > 0) byNumber.putIfAbsent(m.matchNumber, () => m);
    }
  }

  final links = <String, _Link>{};
  for (var i = 0; i < drafts.length - 1; i++) {
    final matches = drafts[i].matches;
    if (matches.every((m) => m.winnerAdvanceMatchNumber == null)) {
      links.addAll(_positionalLinks(matches, drafts[i + 1].matches));
      continue;
    }
    for (final m in matches) {
      final target = byNumber[m.winnerAdvanceMatchNumber];
      if (target == null || phaseOf[target.id]! <= i) continue;
      links[m.id] = (
        target: target,
        slot: switch (m.winnerAdvanceSlot) {
          'A' => 0,
          'B' => 1,
          _ => 2,
        },
      );
    }
  }
  return links;
}

/// Pareamento posicional (i → i ~/ 2) da chave gerada antes da fiação, válido
/// só quando a fase seguinte tem exatamente metade dos jogos.
Map<String, _Link> _positionalLinks(
  List<TournamentMatch> matches,
  List<TournamentMatch> nextPhase,
) {
  // WB e LB se intercalam na lista: a fase vizinha recebe os PERDEDORES, e a
  // conta de metade bateria por coincidência.
  if (matches.any(_isDoubleEliminationTrack) ||
      nextPhase.any(_isDoubleEliminationTrack)) {
    return const {};
  }
  final next = [
    for (final m in nextPhase)
      if (!isBracketThirdPlaceType(m)) m,
  ];
  if (next.length * 2 != matches.length) return const {};
  return {
    for (var i = 0; i < matches.length; i++)
      matches[i].id: (target: next[i ~/ 2], slot: i % 2),
  };
}

bool _isDoubleEliminationTrack(TournamentMatch m) =>
    switch (TournamentMatchType.canonicalKey(m.matchType)) {
      'wb' || 'lb' => true,
      _ => false,
    };

/// Reordena as fases de trás para a frente: cada partida segue a posição do
/// jogo que ela alimenta, slot A antes do B. Quem não alimenta ninguém vai
/// para o fim, por número.
void _alignWithNextPhases(List<_PhaseDraft> drafts, Map<String, _Link> links) {
  // Posição global: na dupla eliminação o destino costuma estar duas fases
  // adiante, e o par ainda precisa ficar vizinho.
  final rank = <String, int>{};
  void rankPhase(int phase) {
    final base = phase * 1000;
    final matches = drafts[phase].matches;
    for (var i = 0; i < matches.length; i++) {
      rank[matches[i].id] = base + i;
    }
  }

  for (var i = drafts.length - 1; i >= 0; i--) {
    int compare(TournamentMatch a, TournamentMatch b) {
      final linkA = links[a.id];
      final linkB = links[b.id];
      if (linkA != null && linkB != null) {
        final byTarget = rank[linkA.target.id]!.compareTo(
          rank[linkB.target.id]!,
        );
        if (byTarget != 0) return byTarget;
        final bySlot = linkA.slot.compareTo(linkB.slot);
        if (bySlot != 0) return bySlot;
      } else if (linkA != null || linkB != null) {
        return linkA != null ? -1 : 1;
      }
      return a.matchNumber.compareTo(b.matchNumber);
    }

    // A decisão já vem na ordem dela (Final, Grand Final, 3º lugar).
    if (drafts[i].kind != BracketRoundsPhaseKind.finals) {
      drafts[i].matches = [...drafts[i].matches]..sort(compare);
    }
    rankPhase(i);
  }
}

int? _indexIn(List<TournamentMatch>? phase, TournamentMatch? target) {
  if (phase == null || target == null) return null;
  final index = phase.indexWhere((m) => m.id == target.id);
  return index < 0 ? null : index;
}

BracketRoundsPhaseStatus _statusOf(
  List<TournamentMatch> matches,
  List<TournamentMatch> bracket,
) {
  if (matches.any((m) => m.isInProgress)) return BracketRoundsPhaseStatus.live;
  final done = matches.every(
    (m) => m.isCompleted || m.isCanceled || isConsumedBracketBye(m, bracket),
  );
  return done
      ? BracketRoundsPhaseStatus.done
      : BracketRoundsPhaseStatus.upcoming;
}

int _initialPhaseIndex(
  List<BracketRoundsPhase> phases,
  TournamentMatch? athleteCurrent,
) {
  int first(bool Function(BracketRoundsPhase) test) => phases.indexWhere(test);

  final mine = first((p) => p.matches.any((m) => m.id == athleteCurrent?.id));
  if (mine >= 0) return mine;
  final live = first((p) => p.status == BracketRoundsPhaseStatus.live);
  if (live >= 0) return live;
  final open = first((p) => p.status != BracketRoundsPhaseStatus.done);
  return open >= 0 ? open : phases.length - 1;
}

/// Rótulo do trilho. O que não é fase nomeada ("3 jogos") já é curto.
String _shortLabelOf(String label) => switch (label) {
      '32 avos de final' => '32 avos',
      'Oitavas de final' => 'Oitavas',
      'Quartas de final' => 'Quartas',
      'Semifinais' => 'Semi',
      _ => label,
    };
