import '../tournament_match.dart';
import 'kob_category.dart';
import 'kob_standings.dart';

/// As três fases do Rei/Rainha da Praia como o ATLETA as vê: tabelas
/// individuais com a linha de corte, os jogos de cada rodada e a final.
///
/// Só leitura. Quem decide de verdade quem passa é o servidor
/// (`functions/src/king-of-beach-stages.ts`); enquanto a fase seguinte não foi
/// montada, o corte aqui é a projeção da tabela atual. Depois de montada, vale
/// o elenco que o organizador confirmou.

const kobSecondStageGroupId = '2';
const _finalistCount = 2;

class KobTableRowView {
  const KobTableRowView({
    required this.row,
    required this.place,
    required this.qualifying,
    required this.isMine,
  });

  final KobRow row;

  /// Colocação no grupo, a partir de 1.
  final int place;

  /// Dentro do corte agora; sempre falso enquanto o grupo não tem jogo
  /// encerrado.
  final bool qualifying;
  final bool isMine;

  String get teamId => row.teamId;
}

class KobTableView {
  const KobTableView({
    required this.groupId,
    required this.rows,
    required this.cutAfter,
    required this.complete,
  });

  final String groupId;
  final List<KobTableRowView> rows;

  /// A linha de corte vem depois desta colocação; `null` = sem linha.
  final int? cutAfter;
  final bool complete;
}

/// Uma rodada de um grupo: os jogos e quem folga.
class KobRoundView {
  const KobRoundView({
    required this.groupId,
    required this.round,
    required this.matches,
    required this.sitsOut,
    required this.mySitsOut,
  });

  final String groupId;
  final int round;
  final List<TournamentMatch> matches;
  final List<String> sitsOut;

  /// O atleta folga nesta rodada.
  final bool mySitsOut;
}

class KobStageView {
  const KobStageView({
    required this.tables,
    required this.rounds,
    required this.total,
    required this.done,
    required this.complete,
    required this.built,
  });

  /// Vazio enquanto a fase são só vagas.
  final List<KobTableView> tables;
  final List<KobRoundView> rounds;
  final int total;
  final int done;
  final bool complete;

  /// A fase já tem atletas (deixou de ser só vagas).
  final bool built;
}

class KobFinalView {
  const KobFinalView({
    required this.match,
    this.finalists = const [],
    this.partners = const [],
  });

  final TournamentMatch match;

  /// [do lado A, do lado B]; vazio enquanto a final é vaga.
  final List<String> finalists;

  /// O parceiro escolhido por cada finalista, na mesma ordem.
  final List<String> partners;

  bool get built => finalists.length == _finalistCount;
}

/// Quem leva o título é a finalista do lado vencedor, nunca a parceira.
class KobPodiumView {
  const KobPodiumView({
    required this.champion,
    required this.championPartner,
    required this.runnerUp,
    this.third,
  });

  final String champion;
  final String championPartner;
  final String runnerUp;
  final String? third;
}

enum KobPhaseKey { stage1, stage2, finalMatch }

class KobPhasesView {
  const KobPhasesView({
    required this.config,
    required this.stage1,
    required this.stage2,
    required this.finalView,
    required this.podium,
    required this.current,
  });

  final KobConfig config;
  final KobStageView stage1;

  /// `null` quando o plano não tem segunda fase.
  final KobStageView? stage2;

  /// `null` enquanto a partida da final não existe.
  final KobFinalView? finalView;
  final KobPodiumView? podium;

  /// A fase que está valendo agora: é por ela que a tela abre.
  final KobPhaseKey current;

  bool get hasMatches => stage1.total > 0;
}

/// Só jogo concluído e com elenco entra na tabela. W.O. sem sets vale a
/// vitória, sem pontos.
KobGame? kobGameFromMatch(TournamentMatch match) {
  final info = match.kob;
  if (info == null || info.isVacant || !match.isCompleted) return null;
  var pointsA = 0;
  var pointsB = 0;
  for (final set in match.sets) {
    pointsA += set.a;
    pointsB += set.b;
  }
  return KobGame(
    sideA: info.sideA,
    sideB: info.sideB,
    winner: match.winnerSide,
    pointsA: pointsA,
    pointsB: pointsB,
  );
}

List<TournamentMatch> _stageMatches(List<TournamentMatch> matches, int stage) {
  return [
    for (final m in matches)
      if (m.kob != null && !m.kob!.isFinal && m.kob!.stage == stage) m,
  ]..sort((a, b) => a.matchNumber.compareTo(b.matchNumber));
}

/// Elenco de um conjunto de jogos, na ordem em que cada atleta aparece. Só é
/// usado quando o torneio não trouxe a semeadura: a ordem de aparição no
/// rodízio é estável e próxima dela.
List<String> _rosterFromGames(List<TournamentMatch> games) {
  final seen = <String>{};
  return [
    for (final m in games)
      for (final id in [...m.kob!.sideA, ...m.kob!.sideB, ...m.kob!.sitsOut])
        if (seen.add(id)) id,
  ];
}

/// Grupos da classificatória lidos dos jogos, para quando `categoryOps` ainda
/// não chegou (ou veio sem os grupos).
List<KobGroupRoster> kobGroupsFromMatches(List<TournamentMatch> matches) {
  final games = _stageMatches(matches, 1);
  final ids = {for (final m in games) m.kob!.groupId}.toList()..sort();
  return [
    for (final id in ids)
      KobGroupRoster(
        id: id,
        teamIds: _rosterFromGames(
          games.where((m) => m.kob!.groupId == id).toList(),
        ),
      ),
  ];
}

/// Dentro de cada empate total, quem o organizador confirmou vem primeiro: a
/// semeadura sozinha poderia deixar um classificado abaixo da linha.
List<String> _orderWithConfirmed(
  List<String> order,
  List<KobRow> rows,
  List<String> confirmed,
) {
  final rowsInOrder = [
    for (final id in order) rows.firstWhere((row) => row.teamId == id),
  ];
  final result = [...order];
  for (final cluster in kobTiedClusters(rowsInOrder)) {
    final slots = [
      for (var i = 0; i < order.length; i++)
        if (cluster.contains(order[i])) i,
    ];
    final reordered = [
      ...cluster.where(confirmed.contains),
      ...cluster.where((id) => !confirmed.contains(id)),
    ];
    for (var i = 0; i < slots.length; i++) {
      result[slots[i]] = reordered[i];
    }
  }
  return result;
}

List<KobRoundView> _roundsOf(
  List<TournamentMatch> matches,
  Set<String> myTeamIds,
) {
  final keys = <(String, int)>[];
  final byKey = <(String, int), List<TournamentMatch>>{};
  for (final m in matches) {
    final key = (m.kob!.groupId, m.round);
    if (!byKey.containsKey(key)) keys.add(key);
    (byKey[key] ??= []).add(m);
  }
  keys.sort((a, b) {
    final group = a.$1.compareTo(b.$1);
    return group != 0 ? group : a.$2.compareTo(b.$2);
  });
  return [
    for (final key in keys)
      () {
        final games = byKey[key]!;
        final sitsOut = {for (final m in games) ...m.kob!.sitsOut}.toList();
        return KobRoundView(
          groupId: key.$1,
          round: key.$2,
          matches: games,
          sitsOut: sitsOut,
          mySitsOut: sitsOut.any(myTeamIds.contains),
        );
      }(),
  ];
}

typedef _StageResult = ({KobStageView view, List<String> qualified});

_StageResult _resolveStage({
  required List<TournamentMatch> matches,
  required List<KobGroupRoster> groups,
  required int count,
  required int pointsPerWin,
  required List<String>? snapshot,
  required Set<String> myTeamIds,
}) {
  final built = matches.any((m) => !m.kob!.isVacant);
  final results = [
    for (final group in groups)
      () {
        final groupMatches = [
          for (final m in matches)
            if (m.kob!.groupId == group.id) m,
        ];
        final games =
            groupMatches.map(kobGameFromMatch).whereType<KobGame>().toList();
        final rows = tallyKobGroup(group.teamIds, games, pointsPerWin);
        final decided = games.where((g) => g.winner != null).length;
        return (
          table: KobGroupTable(
            groupId: group.id,
            order: rankKobGroup(rows, group.teamIds),
            rows: rows,
          ),
          decided: decided,
          complete: groupMatches.isNotEmpty && decided == groupMatches.length,
        );
      }(),
  ];
  final complete = results.isNotEmpty && results.every((r) => r.complete);
  final cut = kobQualifiers([for (final r in results) r.table], count);
  final qualified = snapshot ?? cut.qualified;
  final directPerGroup = groups.isEmpty ? 0 : count ~/ groups.length;

  final tables = [
    for (final result in results)
      () {
        final table = result.table;
        final order = snapshot == null
            ? table.order
            : _orderWithConfirmed(table.order, table.rows, snapshot);
        final rows = [
          for (var i = 0; i < order.length; i++)
            KobTableRowView(
              row: table.rows.firstWhere((row) => row.teamId == order[i]),
              place: i + 1,
              qualifying: result.decided > 0 && qualified.contains(order[i]),
              isMine: myTeamIds.contains(order[i]),
            ),
        ];
        final passing = result.decided > 0
            ? rows.where((row) => row.qualifying).length
            : directPerGroup;
        // A linha só é desenhada quando separa de fato: todos de cima passam.
        final isClean = result.decided == 0 ||
            rows.take(passing).every((row) => row.qualifying);
        return KobTableView(
          groupId: table.groupId,
          rows: rows,
          cutAfter:
              passing > 0 && passing < rows.length && isClean ? passing : null,
          complete: result.complete,
        );
      }(),
  ];

  return (
    view: KobStageView(
      tables: built ? tables : const [],
      rounds: _roundsOf(matches, myTeamIds),
      total: matches.length,
      done: matches.where((m) => !m.kob!.isVacant && m.isCompleted).length,
      complete: complete,
      built: built,
    ),
    qualified: qualified,
  );
}

KobFinalView? _finalViewOf(TournamentMatch? match) {
  final info = match?.kob;
  if (match == null || info == null) return null;
  final hasLineup =
      !info.isVacant && info.finalistA.isNotEmpty && info.finalistB.isNotEmpty;
  if (!hasLineup) return KobFinalView(match: match);
  String partnerOf(List<String> side, String finalist) =>
      side.firstWhere((id) => id != finalist, orElse: () => '');
  return KobFinalView(
    match: match,
    finalists: [info.finalistA, info.finalistB],
    partners: [
      partnerOf(info.sideA, info.finalistA),
      partnerOf(info.sideB, info.finalistB),
    ],
  );
}

/// Pódio do Rei/Rainha da Praia: campeão(ã) é a finalista do lado vencedor,
/// vice a outra finalista. O 3º lugar é o que o servidor gravou ao montar a
/// final; sem esse retrato vale a mesma regra do servidor, o melhor de
/// [decisiveOrder] (a classificação da fase que levou à final) que não é
/// finalista. `null` enquanto a final não tem vencedor.
KobPodiumView? kobPodiumOf(
  List<TournamentMatch> categoryMatches, {
  String? third,
  List<String> decisiveOrder = const [],
}) {
  final view = _finalViewOf(_finalMatchOf(categoryMatches));
  if (view == null || !view.built || !view.match.isCompleted) return null;
  final winnerSide = view.match.winnerSide;
  if (winnerSide == null) return null;
  final won = winnerSide == 'A' ? 0 : 1;
  final recorded = third?.trim() ?? '';
  final derived =
      decisiveOrder.where((id) => !view.finalists.contains(id)).firstOrNull;
  return KobPodiumView(
    champion: view.finalists[won],
    championPartner: view.partners[won],
    runnerUp: view.finalists[1 - won],
    third: recorded.isNotEmpty ? recorded : derived,
  );
}

/// A final da categoria. Uma só por categoria; a primeira vale se houver mais.
TournamentMatch? _finalMatchOf(Iterable<TournamentMatch> matches) =>
    matches.where((m) => m.kob?.isFinal ?? false).firstOrNull;

/// Elenco com que a segunda fase foi montada. As partidas mandam: elas chegam
/// ao vivo, o documento do torneio pode estar um passo atrás.
List<String>? _secondStageRoster(
  List<TournamentMatch> games,
  List<String>? snapshot,
) {
  if (games.isEmpty || games.any((m) => m.kob!.isVacant)) return null;
  final playing = _rosterFromGames(games);
  if (snapshot == null) return playing;
  // O retrato guarda a ordem de classificação, que é a semeadura da fase.
  final inSnapshot = snapshot.where(playing.contains).toList();
  return inSnapshot.length == playing.length ? inSnapshot : playing;
}

KobPhasesView buildKobPhasesView({
  required KobCategoryState state,
  required List<TournamentMatch> categoryMatches,
  Set<String> myTeamIds = const {},
}) {
  final matches = [
    for (final m in categoryMatches)
      if (m.kob != null) m,
  ];
  final config = state.config;
  final finalView = _finalViewOf(_finalMatchOf(matches));
  final finalists =
      finalView != null && finalView.built ? finalView.finalists : null;

  final games1 = _stageMatches(matches, 1);
  final games2 = _stageMatches(matches, 2);
  final stage2Roster = config.hasSecondStage
      ? _secondStageRoster(games2, state.stage2Qualified)
      : null;
  final groups =
      state.groups.isNotEmpty ? state.groups : kobGroupsFromMatches(matches);

  final first = _resolveStage(
    matches: games1,
    groups: groups,
    count: config.hasSecondStage ? config.qualifiers : _finalistCount,
    pointsPerWin: config.pointsPerWin,
    snapshot: config.hasSecondStage ? stage2Roster : finalists,
    myTeamIds: myTeamIds,
  );
  final second = config.hasSecondStage
      ? _resolveStage(
          matches: games2,
          groups: stage2Roster == null
              ? const []
              : [
                  KobGroupRoster(
                    id: kobSecondStageGroupId,
                    teamIds: stage2Roster,
                  ),
                ],
          count: _finalistCount,
          pointsPerWin: config.pointsPerWin,
          snapshot: finalists,
          myTeamIds: myTeamIds,
        )
      : null;

  final current = finalView != null && finalView.built
      ? KobPhaseKey.finalMatch
      : (second != null && second.view.built
          ? KobPhaseKey.stage2
          : KobPhaseKey.stage1);

  return KobPhasesView(
    config: config,
    stage1: first.view,
    stage2: second?.view,
    finalView: finalView,
    podium: kobPodiumOf(
      matches,
      third: state.finalSnapshot?.third,
      decisiveOrder: [
        for (final row in (second ?? first).view.tables.firstOrNull?.rows ??
            const <KobTableRowView>[])
          row.teamId,
      ],
    ),
    current: current,
  );
}
