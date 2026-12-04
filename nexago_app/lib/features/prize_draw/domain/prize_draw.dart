/// Doc público `prizeDraws/{tournamentId}` (contrato em
/// `docs/superpowers/specs/2026-12-04-sorteio-de-brindes-design.md`).
/// O `log` encadeado não é lido pelo app: o telão e o comprovante são do portal.
library;

import 'prize_draw_parsing.dart';

enum PrizeDrawStatus {
  draft('draft'),
  open('open'),
  live('live'),
  closed('closed');

  const PrizeDrawStatus(this.key);

  final String key;

  static PrizeDrawStatus fromKey(Object? raw) {
    for (final status in values) {
      if (status.key == raw) return status;
    }
    return PrizeDrawStatus.draft;
  }
}

enum PrizeEligibility {
  registered('registered'),
  all('all');

  const PrizeEligibility(this.key);

  final String key;

  /// Campo ausente cai no mais restrito: o servidor confere de qualquer jeito.
  static PrizeEligibility fromKey(Object? raw) =>
      raw == all.key ? all : registered;
}

enum PrizeRequirementType {
  follow('follow'),
  postTag('post_tag'),
  comment('comment'),
  custom('custom');

  const PrizeRequirementType(this.key);

  final String key;

  static PrizeRequirementType fromKey(Object? raw) {
    for (final type in values) {
      if (type.key == raw) return type;
    }
    return PrizeRequirementType.custom;
  }
}

enum PrizeAwardStatus {
  pending('pending'),
  delivered('delivered'),
  absent('absent'),
  unmet('unmet');

  const PrizeAwardStatus(this.key);

  final String key;

  /// `pending` e `delivered` seguram a unidade; `absent`/`unmet` a liberam.
  bool get holdsUnit => this == pending || this == delivered;

  static PrizeAwardStatus fromKey(Object? raw) {
    for (final status in values) {
      if (status.key == raw) return status;
    }
    return PrizeAwardStatus.pending;
  }
}

class PrizeDrawRules {
  const PrizeDrawRules({
    this.onePrizePerAthlete = true,
    this.requirePresence = true,
  });

  /// Padrão ligado nas duas (decisão do contrato).
  factory PrizeDrawRules.fromMap(Object? raw) {
    final map = readMap(raw);
    return PrizeDrawRules(
      onePrizePerAthlete: map['onePrizePerAthlete'] != false,
      requirePresence: map['requirePresence'] != false,
    );
  }

  final bool onePrizePerAthlete;
  final bool requirePresence;
}

class PrizeRequirement {
  const PrizeRequirement({
    required this.id,
    required this.type,
    this.handle,
    this.url,
    this.text,
  });

  static PrizeRequirement? fromMap(Map<Object?, Object?> map) {
    final id = readString(map['id']);
    if (id.isEmpty) return null;
    return PrizeRequirement(
      id: id,
      type: PrizeRequirementType.fromKey(map['type']),
      handle: readOptionalString(map['handle']),
      url: readOptionalString(map['url']),
      text: readOptionalString(map['text']),
    );
  }

  final String id;
  final PrizeRequirementType type;

  /// `@perfil`, sem URL.
  final String? handle;

  /// Link do post (requisito `comment`).
  final String? url;

  /// Obrigatório em `custom`; observação nos demais.
  final String? text;
}

class PrizeAward {
  const PrizeAward({
    required this.index,
    required this.uid,
    required this.displayName,
    required this.luckyNumber,
    required this.status,
    this.photoUrl,
    this.drawnAt,
    this.resolvedAt,
    this.unmetRequirementId,
  });

  static PrizeAward? fromMap(Map<Object?, Object?> map, int position) {
    final uid = readString(map['uid']);
    if (uid.isEmpty) return null;
    return PrizeAward(
      index: readInt(map['index'], fallback: position),
      uid: uid,
      displayName: readString(map['displayName']),
      photoUrl: readOptionalString(map['photoUrl']),
      luckyNumber: readInt(map['luckyNumber']),
      drawnAt: readDate(map['drawnAt']),
      status: PrizeAwardStatus.fromKey(map['status']),
      resolvedAt: readDate(map['resolvedAt']),
      unmetRequirementId: readOptionalString(map['unmetRequirementId']),
    );
  }

  final int index;
  final String uid;
  final String displayName;
  final String? photoUrl;
  final int luckyNumber;
  final DateTime? drawnAt;
  final PrizeAwardStatus status;
  final DateTime? resolvedAt;
  final String? unmetRequirementId;
}

class Prize {
  const Prize({
    required this.id,
    required this.name,
    required this.quantity,
    required this.eligibility,
    required this.published,
    this.sponsorName,
    this.imageUrl,
    this.requirements = const [],
    this.awards = const [],
  });

  static Prize? fromMap(Map<Object?, Object?> map) {
    final id = readString(map['id']);
    if (id.isEmpty) return null;
    final awards = readMapList(map['awards']);
    return Prize(
      id: id,
      name: readString(map['name']),
      quantity: readInt(map['quantity'], fallback: 1).clamp(1, 1 << 20),
      sponsorName: readOptionalString(map['sponsorName']),
      imageUrl: readOptionalString(map['imageUrl']),
      eligibility: PrizeEligibility.fromKey(map['eligibility']),
      published: map['status'] == 'published',
      requirements: List.unmodifiable(
        readMapList(map['requirements'])
            .map(PrizeRequirement.fromMap)
            .whereType<PrizeRequirement>(),
      ),
      awards: List.unmodifiable([
        for (var i = 0; i < awards.length; i++)
          PrizeAward.fromMap(awards[i], i),
      ].whereType<PrizeAward>()),
    );
  }

  final String id;
  final String name;
  final int quantity;
  final String? sponsorName;
  final String? imageUrl;
  final PrizeEligibility eligibility;
  final bool published;
  final List<PrizeRequirement> requirements;
  final List<PrizeAward> awards;

  bool get hasRequirements => requirements.isNotEmpty;

  /// `quantity − awards pending|delivered`.
  int get remainingUnits {
    final held = awards.where((a) => a.status.holdsUnit).length;
    return (quantity - held).clamp(0, quantity);
  }

  PrizeAward? awardAt(int index) {
    for (final award in awards) {
      if (award.index == index) return award;
    }
    return null;
  }
}

class PrizeDraw {
  const PrizeDraw({
    required this.tournamentId,
    required this.status,
    this.rules = const PrizeDrawRules(),
    this.drawAt,
    this.prizes = const [],
    this.entrantCounts = const {},
  });

  factory PrizeDraw.fromMap(String tournamentId, Map<Object?, Object?> map) {
    final counts = readMap(map['entrantCounts']);
    return PrizeDraw(
      tournamentId: tournamentId,
      status: PrizeDrawStatus.fromKey(map['status']),
      rules: PrizeDrawRules.fromMap(map['rules']),
      drawAt: readDate(map['drawAt']),
      prizes: List.unmodifiable(
        readMapList(map['prizes']).map(Prize.fromMap).whereType<Prize>(),
      ),
      entrantCounts: Map.unmodifiable({
        for (final entry in counts.entries)
          if (entry.key is String && entry.value is num)
            entry.key as String: (entry.value as num).toInt(),
      }),
    );
  }

  final String tournamentId;
  final PrizeDrawStatus status;
  final PrizeDrawRules rules;
  final DateTime? drawAt;
  final List<Prize> prizes;
  final Map<String, int> entrantCounts;

  /// Só os publicados chegam ao atleta (rascunho é do organizador).
  List<Prize> get publishedPrizes =>
      List.unmodifiable(prizes.where((p) => p.published));

  Prize? prizeById(String id) {
    for (final prize in prizes) {
      if (prize.id == id) return prize;
    }
    return null;
  }

  int entrantsOf(String prizeId) => entrantCounts[prizeId] ?? 0;
}
