import '../../prize_draw/domain/prize_draw_parsing.dart';

/// Fase da votação de uma categoria (`votingStandings.phase`).
enum VotingPhase {
  waiting,
  open,
  finalStretch,
  closed,
  announced,
  cancelled;

  /// `final_stretch` ↔ [finalStretch]; desconhecido ou ausente → [waiting].
  static VotingPhase parse(Object? raw) => switch (raw) {
        'open' => open,
        'final_stretch' => finalStretch,
        'closed' => closed,
        'announced' => announced,
        'cancelled' => cancelled,
        _ => waiting,
      };
}

/// Config por categoria em `tournamentVoting/{tid}.categories`.
class VotingCategoryConfig {
  const VotingCategoryConfig({
    required this.enabled,
    this.prizeText = '',
    this.customAwardName,
  });

  factory VotingCategoryConfig.fromMap(Map<Object?, Object?> map) =>
      VotingCategoryConfig(
        enabled: map['enabled'] == true,
        prizeText: readString(map['prizeText']),
        customAwardName: readOptionalString(map['customAwardName']),
      );

  final bool enabled;
  final String prizeText;
  final String? customAwardName;
}

/// `tournamentVoting/{tid}`.
class VotingConfig {
  const VotingConfig({
    required this.enabled,
    this.awardName = '',
    this.categories = const {},
  });

  factory VotingConfig.fromMap(Map<Object?, Object?> map) {
    final raw = readMap(map['categories']);
    return VotingConfig(
      enabled: map['enabled'] == true,
      awardName: readString(map['awardName']),
      categories: {
        for (final e in raw.entries)
          if (e.key is String && e.value is Map<Object?, Object?>)
            e.key! as String: VotingCategoryConfig.fromMap(
              e.value! as Map<Object?, Object?>,
            ),
      },
    );
  }

  final bool enabled;
  final String awardName;
  final Map<String, VotingCategoryConfig> categories;
}

class VotingCandidate {
  const VotingCandidate({
    required this.uid,
    required this.name,
    this.teamId = '',
    this.photoUrl,
    this.teamLabel = '',
  });

  factory VotingCandidate.fromMap(Map<Object?, Object?> map) => VotingCandidate(
        uid: readString(map['uid']),
        teamId: readString(map['teamId']),
        name: readString(map['name']),
        photoUrl: readOptionalString(map['photoUrl']),
        teamLabel: readString(map['teamLabel']),
      );

  final String uid;
  final String teamId;
  final String name;
  final String? photoUrl;
  final String teamLabel;
}

/// Linha de líder (`open`) ou vencedor (`announced`).
class VotingLeader {
  const VotingLeader({
    required this.uid,
    required this.name,
    required this.pct,
    this.photoUrl,
    this.teamLabel = '',
  });

  factory VotingLeader.fromMap(Map<Object?, Object?> map) => VotingLeader(
        uid: readString(map['uid']),
        name: readString(map['name']),
        photoUrl: readOptionalString(map['photoUrl']),
        teamLabel: readString(map['teamLabel']),
        pct: readInt(map['pct']),
      );

  final String uid;
  final String name;
  final String? photoUrl;
  final String teamLabel;
  final int pct;
}

/// Linha de "Como ficou"; `uid` vazio = linha agregada "Outros N".
class VotingFinalRow {
  const VotingFinalRow({
    required this.uid,
    required this.name,
    required this.pct,
  });

  factory VotingFinalRow.fromMap(Map<Object?, Object?> map) => VotingFinalRow(
        uid: readString(map['uid']),
        name: readString(map['name']),
        pct: readInt(map['pct']),
      );

  final String uid;
  final String name;
  final int pct;

  bool get isAggregate => uid.isEmpty;
}

/// `tournamentVoting/{tid}/votingStandings/{categoryId}` (público). Os campos
/// variam por fase: o que falta vira vazio/`null`, nunca exceção.
class VotingStandings {
  const VotingStandings({
    required this.tournamentId,
    required this.categoryId,
    required this.phase,
    this.awardLabel = '',
    this.prizeText = '',
    this.candidateCount = 0,
    this.candidates = const [],
    this.voterCount,
    this.leaders = const [],
    this.othersCount,
    this.othersPct,
    this.winners = const [],
    this.sharedPrize = false,
    this.finalRows = const [],
    this.athleteVoters,
    this.athleteTotal,
    this.publicVoters,
    this.openedAt,
    this.closedAt,
    this.announcedAt,
  });

  factory VotingStandings.fromMap(Map<Object?, Object?> map) => VotingStandings(
        tournamentId: readString(map['tournamentId']),
        categoryId: readString(map['categoryId']),
        phase: VotingPhase.parse(map['phase']),
        awardLabel: readString(map['awardLabel']),
        prizeText: readString(map['prizeText']),
        candidateCount: readInt(map['candidateCount']),
        candidates: List.unmodifiable(
          readMapList(map['candidates']).map(VotingCandidate.fromMap),
        ),
        voterCount: readOptionalInt(map['voterCount']),
        leaders: List.unmodifiable(
          readMapList(map['leaders']).map(VotingLeader.fromMap),
        ),
        othersCount: readOptionalInt(map['othersCount']),
        othersPct: readOptionalInt(map['othersPct']),
        winners: List.unmodifiable(
          readMapList(map['winners']).map(VotingLeader.fromMap),
        ),
        sharedPrize: map['sharedPrize'] == true,
        finalRows: List.unmodifiable(
          readMapList(map['finalRows']).map(VotingFinalRow.fromMap),
        ),
        athleteVoters: readOptionalInt(map['athleteVoters']),
        athleteTotal: readOptionalInt(map['athleteTotal']),
        publicVoters: readOptionalInt(map['publicVoters']),
        openedAt: readDate(map['openedAt']),
        closedAt: readDate(map['closedAt']),
        announcedAt: readDate(map['announcedAt']),
      );

  final String tournamentId;
  final String categoryId;
  final VotingPhase phase;
  final String awardLabel;
  final String prizeText;
  final int candidateCount;
  final List<VotingCandidate> candidates;

  /// Só em `open`.
  final int? voterCount;
  final List<VotingLeader> leaders;
  final int? othersCount;
  final int? othersPct;

  /// Só em `announced`.
  final List<VotingLeader> winners;
  final bool sharedPrize;
  final List<VotingFinalRow> finalRows;
  final int? athleteVoters;
  final int? athleteTotal;
  final int? publicVoters;
  final DateTime? openedAt;
  final DateTime? closedAt;
  final DateTime? announcedAt;
}

/// Meu voto: `votingBallots/{categoryId}_{uid}` (só o dono lê).
/// [pendingPhone] = ainda não conta, falta confirmar o celular.
class VotingBallot {
  const VotingBallot({
    required this.candidateUid,
    required this.weight,
    this.pendingPhone = false,
  });

  /// `null` quando o doc não traz candidato.
  static VotingBallot? fromMap(Map<Object?, Object?> map) {
    final candidateUid = readString(map['candidateUid']);
    if (candidateUid.isEmpty) return null;
    return VotingBallot(
      candidateUid: candidateUid,
      weight: readInt(map['weight']) == 3 ? 3 : 1,
      pendingPhone: map['pendingPhone'] == true,
    );
  }

  final String candidateUid;
  final int weight;
  final bool pendingPhone;
}

/// `votingAwards/{tid}_{categoryId}_{uid}` (público; selo no perfil).
class VotingAward {
  const VotingAward({
    required this.id,
    required this.uid,
    required this.tournamentId,
    required this.tournamentName,
    required this.categoryId,
    required this.categoryName,
    required this.awardLabel,
    this.prizeText = '',
    this.sharedPrize = false,
    this.sportCode = '',
    this.year,
    this.announcedAt,
  });

  factory VotingAward.fromMap(String id, Map<Object?, Object?> map) =>
      VotingAward(
        id: id,
        uid: readString(map['uid']),
        tournamentId: readString(map['tournamentId']),
        tournamentName: readString(map['tournamentName']),
        categoryId: readString(map['categoryId']),
        categoryName: readString(map['categoryName']),
        awardLabel: readString(map['awardLabel']),
        prizeText: readString(map['prizeText']),
        sharedPrize: map['sharedPrize'] == true,
        sportCode: readString(map['sportCode']),
        year: readOptionalInt(map['year']),
        announcedAt: readDate(map['announcedAt']),
      );

  final String id;
  final String uid;
  final String tournamentId;
  final String tournamentName;
  final String categoryId;
  final String categoryName;
  final String awardLabel;
  final String prizeText;
  final bool sharedPrize;
  final String sportCode;
  final int? year;
  final DateTime? announcedAt;
}

enum CastVoteStatus { counted, pendingPhone }

/// Retorno de `castTournamentVote`.
class CastVoteResult {
  const CastVoteResult({required this.status, required this.weight});

  factory CastVoteResult.fromMap(Object? raw) {
    final map = readMap(raw);
    return CastVoteResult(
      status: map['status'] == 'pending_phone'
          ? CastVoteStatus.pendingPhone
          : CastVoteStatus.counted,
      weight: readInt(map['weight']) == 3 ? 3 : 1,
    );
  }

  final CastVoteStatus status;
  final int weight;
}
