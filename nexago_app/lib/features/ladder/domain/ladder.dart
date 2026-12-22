import '../../../core/sports/scoring_profile.dart';
import '../../../core/sports/scoring_rules.dart';
import 'ladder_parsing.dart';

/// Ranking Escada (spec `2026-12-17-ranking-escada-design.md`): a temporada,
/// a ficha do atleta e a rodada. Docs em `ladders/{id}` e subcoleções,
/// escritos só pelas Cloud Functions; o app só lê.
enum LadderStatus { draft, running, closed, cancelled }

LadderStatus _ladderStatus(Object? raw) => switch (raw) {
      'running' => LadderStatus.running,
      'closed' => LadderStatus.closed,
      'cancelled' => LadderStatus.cancelled,
      _ => LadderStatus.draft,
    };

class LadderDivision {
  const LadderDivision({
    required this.id,
    required this.label,
    required this.categories,
  });

  final String id;
  final String label;

  /// Da mais forte para a mais fraca.
  final List<String> categories;

  static LadderDivision fromMap(Map<Object?, Object?> map) => LadderDivision(
        id: readString(map['id']),
        label: readString(map['label']),
        categories: readStringList(map['categories']),
      );
}

class Ladder {
  const Ladder({
    required this.id,
    required this.name,
    required this.sport,
    required this.status,
    required this.divisions,
    required this.roundDurationDays,
    required this.firstRoundStartsOn,
    required this.currentRound,
    this.seasonYear,
    this.finalRound,
    this.scoringProfile,
    this.acceptsNewcomers = false,
    this.city,
    this.organizationName,
    this.description,
  });

  final String id;
  final String name;
  final String sport;
  final LadderStatus status;
  final int? seasonYear;
  final List<LadderDivision> divisions;
  final int roundDurationDays;

  /// `AAAA-MM-DD`, sempre uma segunda-feira.
  final String firstRoundStartsOn;

  /// 0 enquanto a 1ª rodada não foi publicada.
  final int currentRound;
  final int? finalRound;

  /// Perfil do esporte com set único, gravado na criação. `null` = doc antigo
  /// ou corrompido: o app não deixa lançar placar.
  final ScoringProfile? scoringProfile;

  /// Quem tem conta pode entrar sozinho (vai para o fim da lista).
  final bool acceptsNewcomers;
  final String? city;
  final String? organizationName;
  final String? description;

  bool get isRunning => status == LadderStatus.running;

  LadderDivision? divisionById(String id) {
    for (final d in divisions) {
      if (d.id == id) return d;
    }
    return null;
  }

  static Ladder fromMap(String id, Map<Object?, Object?> map) => Ladder(
        id: id,
        name: readOptionalString(map['name']) ?? 'Ranking Escada',
        sport: readString(map['sport']),
        status: _ladderStatus(map['status']),
        seasonYear: readOptionalInt(map['seasonYear']),
        divisions: List.unmodifiable(
          readMapList(map['divisions'])
              .map(LadderDivision.fromMap)
              .where((d) => d.id.isNotEmpty),
        ),
        roundDurationDays: readInt(map['roundDurationDays'], fallback: 21),
        firstRoundStartsOn: readString(map['firstRoundStartsOn']),
        currentRound: readInt(map['currentRound']),
        finalRound: readOptionalInt(map['finalRound']),
        scoringProfile: ScoringRules.profileFromRaw(map['scoringProfile']),
        acceptsNewcomers: map['acceptsNewcomers'] == true,
        city: readOptionalString(map['city']),
        organizationName: readOptionalString(map['organizationName']),
        description: readOptionalString(map['description']),
      );
}

enum LadderEntryStatus { invited, active, excluded, withdrawn }

LadderEntryStatus _entryStatus(Object? raw) => switch (raw) {
      'invited' => LadderEntryStatus.invited,
      'excluded' => LadderEntryStatus.excluded,
      'withdrawn' => LadderEntryStatus.withdrawn,
      _ => LadderEntryStatus.active,
    };

enum LadderRoundOutcome { played, walkover, notPlayed, idle }

/// Uma rodada fechada na ficha do atleta (gravada no fechamento).
class LadderHistoryItem {
  const LadderHistoryItem({
    required this.round,
    required this.outcome,
    this.group,
    this.place,
    this.delta,
    this.position,
    this.walkover = false,
  });

  final int round;
  final int? group;
  final int? place;

  /// Deslocamento em grupos; negativo sobe.
  final int? delta;

  /// Posição na lista depois do fechamento.
  final int? position;
  final bool walkover;
  final LadderRoundOutcome outcome;

  static LadderHistoryItem fromMap(Map<Object?, Object?> map) =>
      LadderHistoryItem(
        round: readInt(map['round']),
        group: readOptionalInt(map['group']),
        place: readOptionalInt(map['place']),
        delta: readOptionalInt(map['delta']),
        position: readOptionalInt(map['position']),
        walkover: map['walkover'] == true,
        outcome: switch (map['outcome']) {
          'walkover' => LadderRoundOutcome.walkover,
          'not_played' => LadderRoundOutcome.notPlayed,
          'idle' => LadderRoundOutcome.idle,
          _ => LadderRoundOutcome.played,
        },
      );
}

/// A ficha do atleta (`ladderEntries/{uid}`; convite sem conta: `inv_…`).
class LadderEntry {
  const LadderEntry({
    required this.id,
    required this.divisionId,
    required this.category,
    required this.status,
    required this.name,
    this.uid,
    this.photoUrl,
    this.position,
    this.consecutiveWalkovers = 0,
    this.history = const [],
  });

  final String id;
  final String? uid;
  final String divisionId;
  final String category;
  final LadderEntryStatus status;
  final String name;
  final String? photoUrl;

  /// 1..N; `null` para convidado e para novato que ainda não entrou numa
  /// rodada (entra no fim da lista no próximo fechamento).
  final int? position;
  final int consecutiveWalkovers;

  /// Rodadas fechadas, da mais antiga para a mais recente.
  final List<LadderHistoryItem> history;

  LadderHistoryItem? get lastRound => history.isEmpty ? null : history.last;

  static LadderEntry fromMap(String id, Map<Object?, Object?> map) {
    final history = readMapList(map['history'])
        .map(LadderHistoryItem.fromMap)
        .where((h) => h.round > 0)
        .toList()
      ..sort((a, b) => a.round.compareTo(b.round));
    return LadderEntry(
      id: id,
      uid: readOptionalString(map['uid']),
      divisionId: readString(map['divisionId']),
      category: readString(map['category']),
      status: _entryStatus(map['status']),
      name: readOptionalString(map['name']) ?? 'Atleta',
      photoUrl: readOptionalString(map['photoUrl']),
      position: readOptionalInt(map['position']),
      consecutiveWalkovers: readInt(map['consecutiveWalkovers']),
      history: List.unmodifiable(history),
    );
  }
}

enum LadderRoundStatus { open, closing, closed }

class LadderRound {
  const LadderRound({
    required this.round,
    required this.startDate,
    required this.status,
    this.startsAt,
    this.endsAt,
    this.closesAt,
  });

  final int round;

  /// Segunda-feira de início, `AAAA-MM-DD` (no fuso do ranking).
  final String startDate;
  final LadderRoundStatus status;
  final DateTime? startsAt;

  /// Fim do último dia (00:00 da segunda seguinte).
  final DateTime? endsAt;

  /// Fechamento automático (12:00 da segunda seguinte).
  final DateTime? closesAt;

  static LadderRound fromMap(String id, Map<Object?, Object?> map) =>
      LadderRound(
        round: readInt(map['round'], fallback: int.tryParse(id) ?? 0),
        startDate: readString(map['startDate']),
        status: switch (map['status']) {
          'closing' => LadderRoundStatus.closing,
          'closed' => LadderRoundStatus.closed,
          _ => LadderRoundStatus.open,
        },
        startsAt: readDate(map['startsAt']),
        endsAt: readDate(map['endsAt']),
        closesAt: readDate(map['closesAt']),
      );
}
