import '../../../core/sports/scoring_rules.dart';
import 'ladder_parsing.dart';

/// Grupo da rodada (`ladderGroups/{round}_{divisionId}_{index}`): os atletas
/// na ordem da lista (p1 primeiro), os jogos do rodízio, o agendamento e o
/// placar. Escrito só pelas Cloud Functions.
enum LadderResultStatus { none, reported, confirmed, contested }

enum LadderWalkoverReason { noProposal, noAnswer, refusedFixedDate, organizer }

enum LadderFixedBy { consensus, first, server, organizer }

enum LadderAnswer { yes, no }

enum LadderGroupOutcome { played, walkover, notPlayed }

class LadderGroupAthlete {
  const LadderGroupAthlete({
    required this.uid,
    required this.name,
    this.photoUrl,
    this.category = '',
  });

  final String uid;
  final String name;
  final String? photoUrl;
  final String category;
}

/// Um jogo do rodízio: dupla A contra dupla B (no grupo de 5, um folga).
class LadderGame {
  const LadderGame({
    required this.sideA,
    required this.sideB,
    this.sitsOut,
    this.sets = const [],
    this.interrupted = false,
  });

  final List<String> sideA;
  final List<String> sideB;
  final String? sitsOut;

  /// Set único; vazio enquanto o placar não foi lançado.
  final List<ScoreSetValue> sets;

  /// Acabou o horário da quadra: vale o placar parcial.
  final bool interrupted;

  bool get hasScore => sets.isNotEmpty;

  bool involves(String uid) => sideA.contains(uid) || sideB.contains(uid);
}

class LadderProposal {
  const LadderProposal({
    required this.id,
    required this.by,
    required this.place,
    required this.answers,
    this.startsAt,
  });

  final String id;

  /// Quem propôs (aceita a própria proposta).
  final String by;
  final DateTime? startsAt;
  final String place;
  final Map<String, LadderAnswer> answers;

  /// Resposta efetiva: o autor aceita a própria; `null` = não respondeu.
  LadderAnswer? answerOf(String uid) =>
      uid == by ? LadderAnswer.yes : answers[uid];
}

class LadderFixedDate {
  const LadderFixedDate({required this.proposalId, required this.by});

  final String proposalId;
  final LadderFixedBy by;
}

/// Colocação gravada no fechamento.
class LadderStanding {
  const LadderStanding({
    required this.uid,
    required this.place,
    required this.delta,
    this.walkover = false,
  });

  final String uid;
  final int place;

  /// Deslocamento em grupos; negativo sobe.
  final int delta;
  final bool walkover;
}

class LadderGroup {
  const LadderGroup({
    required this.id,
    required this.round,
    required this.divisionId,
    required this.index,
    required this.athleteIds,
    required this.athletes,
    required this.responsibleId,
    this.games = const [],
    this.proposals = const [],
    this.fixed,
    this.walkovers = const {},
    this.resultStatus = LadderResultStatus.none,
    this.reportedBy,
    this.reportedAt,
    this.contestedBy,
    this.contestReason = '',
    this.tiebreak = const [],
    this.manualOrder,
    this.isClosed = false,
    this.outcome,
    this.standings = const [],
    this.closedWithDispute = false,
  });

  final String id;
  final int round;
  final String divisionId;

  /// Grupo 1, 2, 3…
  final int index;

  /// Na ordem da lista no início da rodada (p1 primeiro).
  final List<String> athleteIds;
  final List<LadderGroupAthlete> athletes;

  /// O último do grupo: quem propõe a data.
  final String responsibleId;
  final List<LadderGame> games;
  final List<LadderProposal> proposals;
  final LadderFixedDate? fixed;
  final Map<String, LadderWalkoverReason> walkovers;
  final LadderResultStatus resultStatus;
  final String? reportedBy;
  final DateTime? reportedAt;
  final String? contestedBy;
  final String contestReason;

  /// Desempate combinado pelos empatados (quem ficou na frente primeiro).
  final List<String> tiebreak;

  /// Ordem imposta pelo organizador; `null` = vale o cálculo.
  final List<String>? manualOrder;
  final bool isClosed;
  final LadderGroupOutcome? outcome;
  final List<LadderStanding> standings;
  final bool closedWithDispute;

  bool includes(String uid) => athleteIds.contains(uid);

  bool get hasWalkover => walkovers.isNotEmpty;

  LadderGroupAthlete athlete(String uid) {
    for (final a in athletes) {
      if (a.uid == uid) return a;
    }
    return LadderGroupAthlete(uid: uid, name: 'Atleta');
  }

  String nameOf(String uid) => athlete(uid).name;

  /// Primeiro nome, para as frases curtas ("Ana propôs…").
  String firstNameOf(String uid) {
    final name = nameOf(uid).trim();
    final space = name.indexOf(' ');
    return space < 0 ? name : name.substring(0, space);
  }

  LadderProposal? proposalById(String id) {
    for (final p in proposals) {
      if (p.id == id) return p;
    }
    return null;
  }

  static LadderGroup fromMap(String id, Map<Object?, Object?> map) {
    final athleteIds = readStringList(map['athleteIds']);
    final fixedRaw = readMap(map['fixed']);
    final fixedId = readString(fixedRaw['proposalId']);
    final manual = map['manualOrder'];
    return LadderGroup(
      id: id,
      round: readInt(map['round']),
      divisionId: readString(map['divisionId']),
      index: readInt(map['index']),
      athleteIds: athleteIds,
      athletes: _athletes(map['athletes'], athleteIds),
      responsibleId: readOptionalString(map['responsibleId']) ??
          (athleteIds.isEmpty ? '' : athleteIds.last),
      games: List.unmodifiable(readMapList(map['games']).map(_game)),
      proposals:
          List.unmodifiable(readMapList(map['proposals']).map(_proposal)),
      fixed: fixedId.isEmpty
          ? null
          : LadderFixedDate(
              proposalId: fixedId,
              by: switch (fixedRaw['by']) {
                'first' => LadderFixedBy.first,
                'server' => LadderFixedBy.server,
                'organizer' => LadderFixedBy.organizer,
                _ => LadderFixedBy.consensus,
              },
            ),
      walkovers: _walkovers(map['walkovers']),
      resultStatus: switch (map['resultStatus']) {
        'reported' => LadderResultStatus.reported,
        'confirmed' => LadderResultStatus.confirmed,
        'contested' => LadderResultStatus.contested,
        _ => LadderResultStatus.none,
      },
      reportedBy: readOptionalString(map['reportedBy']),
      reportedAt: readDate(map['reportedAt']),
      contestedBy: readOptionalString(map['contestedBy']),
      contestReason: readString(map['contestReason']),
      tiebreak: readStringList(map['tiebreak']),
      manualOrder: manual is List ? readStringList(manual) : null,
      isClosed: map['status'] == 'closed',
      outcome: switch (map['outcome']) {
        'played' => LadderGroupOutcome.played,
        'walkover' => LadderGroupOutcome.walkover,
        'not_played' => LadderGroupOutcome.notPlayed,
        _ => null,
      },
      standings: List.unmodifiable(
        readMapList(map['standings']).map(
          (s) => LadderStanding(
            uid: readString(s['uid']),
            place: readInt(s['place']),
            delta: readInt(s['delta']),
            walkover: s['walkover'] == true,
          ),
        ),
      ),
      closedWithDispute: map['closedWithDispute'] == true,
    );
  }
}

List<LadderGroupAthlete> _athletes(Object? raw, List<String> ids) {
  final byUid = {
    for (final a in readMapList(raw)) readString(a['uid']): a,
  };
  return List.unmodifiable(ids.map((uid) {
    final a = byUid[uid] ?? const {};
    return LadderGroupAthlete(
      uid: uid,
      name: readOptionalString(a['name']) ?? 'Atleta',
      photoUrl: readOptionalString(a['photoUrl']),
      category: readString(a['category']),
    );
  }));
}

List<ScoreSetValue> _sets(Object? raw) => List.unmodifiable(
      readMapList(raw).map((s) {
        final tb = readMap(s['tb']);
        return ScoreSetValue(
          readInt(s['a']),
          readInt(s['b']),
          tb: tb.isEmpty
              ? null
              : ScoreSetValue(readInt(tb['a']), readInt(tb['b'])),
        );
      }),
    );

LadderGame _game(Map<Object?, Object?> g) => LadderGame(
      sideA: readStringList(g['sideA']),
      sideB: readStringList(g['sideB']),
      sitsOut: readOptionalString(g['sitsOut']),
      sets: _sets(g['sets']),
      interrupted: g['interrupted'] == true,
    );

LadderProposal _proposal(Map<Object?, Object?> p) {
  final answers = <String, LadderAnswer>{};
  readMap(p['answers']).forEach((key, value) {
    if (key is! String) return;
    if (value == 'yes') answers[key] = LadderAnswer.yes;
    if (value == 'no') answers[key] = LadderAnswer.no;
  });
  return LadderProposal(
    id: readString(p['id']),
    by: readString(p['by']),
    startsAt: readDate(p['startsAt']),
    place: readString(p['place']),
    answers: Map.unmodifiable(answers),
  );
}

/// W.O. gravados como lista `[{uid, reason}]` (ver backend).
Map<String, LadderWalkoverReason> _walkovers(Object? raw) {
  final out = <String, LadderWalkoverReason>{};
  for (final w in readMapList(raw)) {
    final uid = readString(w['uid']);
    if (uid.isEmpty) continue;
    out[uid] = switch (w['reason']) {
      'no_proposal' => LadderWalkoverReason.noProposal,
      'no_answer' => LadderWalkoverReason.noAnswer,
      'refused_fixed_date' => LadderWalkoverReason.refusedFixedDate,
      _ => LadderWalkoverReason.organizer,
    };
  }
  return Map.unmodifiable(out);
}
