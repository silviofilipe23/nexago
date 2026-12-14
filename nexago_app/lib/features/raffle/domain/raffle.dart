/// Doc público `raffles/{raffleId}` do sorteio nexaGO para atletas (contrato
/// em `docs/superpowers/specs/2026-12-08-sorteio-nexago-atletas-design.md`).
/// O `log` encadeado não é lido pelo app; do `drawProof` só o total de
/// concorrentes.
library;

import 'raffle_parsing.dart';

/// Modalidade de participação: com inscrição (`joinRaffle`), "todo mundo"
/// (vale para a base ativa com o app instalado, sem inscrição) ou "atletas
/// escolhidos" (a equipe escolhe no backoffice; cada escolhido já tem a sua
/// entrada, com número da sorte, e ninguém se inscreve).
enum RaffleEntryMode {
  signup('signup'),
  everyone('everyone'),
  selected('selected');

  const RaffleEntryMode(this.key);

  final String key;

  /// Ausente ou desconhecido = `signup` (o comportamento de sempre).
  static RaffleEntryMode fromKey(Object? raw) {
    for (final mode in values) {
      if (mode.key == raw) return mode;
    }
    return RaffleEntryMode.signup;
  }
}

enum RaffleStatus {
  draft('draft'),
  open('open'),
  closed('closed'),
  drawn('drawn'),
  cancelled('cancelled');

  const RaffleStatus(this.key);

  final String key;

  static RaffleStatus fromKey(Object? raw) {
    for (final status in values) {
      if (status.key == raw) return status;
    }
    return RaffleStatus.draft;
  }
}

enum RaffleRequirementKind {
  profileComplete('profile_complete', automatic: true),
  phoneVerified('phone_verified', automatic: true),
  sport('sport', automatic: true),
  location('location', automatic: true),
  minTournaments('min_tournaments', automatic: true),
  minBookings('min_bookings', automatic: true),
  accountBefore('account_before', automatic: true),
  gender('gender', automatic: true),
  follow('follow'),
  postTag('post_tag'),
  comment('comment'),
  custom('custom');

  const RaffleRequirementKind(this.key, {this.automatic = false});

  final String key;

  /// Conferido pelo nexaGO (na entrada e no sorteio). Os demais o atleta
  /// declara.
  final bool automatic;

  /// Pede o @ do Instagram na entrada (`missing_instagram`).
  bool get needsInstagram =>
      this == follow || this == postTag || this == comment;

  /// Tipo desconhecido vira `custom`: o atleta declara (o servidor decide).
  static RaffleRequirementKind fromKey(Object? raw) {
    for (final kind in values) {
      if (kind.key == raw) return kind;
    }
    return RaffleRequirementKind.custom;
  }
}

class RaffleRequirement {
  const RaffleRequirement({
    required this.id,
    required this.kind,
    this.sports = const [],
    this.state,
    this.city,
    this.min,
    this.before,
    this.handle,
    this.url,
    this.text,
    this.gender,
  });

  static RaffleRequirement? fromMap(Map<Object?, Object?> map) {
    final id = readString(map['id']);
    if (id.isEmpty) return null;
    return RaffleRequirement(
      id: id,
      kind: RaffleRequirementKind.fromKey(map['kind']),
      sports: readStringList(map['sports']),
      state: readOptionalString(map['state']),
      city: readOptionalString(map['city']),
      min: readOptionalInt(map['min']),
      before: readDate(map['before']),
      handle: readOptionalString(map['handle']),
      url: readOptionalString(map['url']),
      text: readOptionalString(map['text']),
      gender: switch (map['gender']) {
        'M' => 'M',
        'F' => 'F',
        _ => null,
      },
    );
  }

  final String id;
  final RaffleRequirementKind kind;

  /// `sport`: códigos do catálogo (`beachTennis`…).
  final List<String> sports;

  /// `location`: UF e cidade (opcional).
  final String? state;
  final String? city;

  /// `min_tournaments` / `min_bookings`.
  final int? min;

  /// `account_before`: conta criada até.
  final DateTime? before;

  /// `follow` / `post_tag`: "@perfil".
  final String? handle;

  /// `comment`: link do post.
  final String? url;

  /// `custom`: o pedido; observação nos demais.
  final String? text;

  /// `gender`: "M" ou "F", conferido no `gender` do cadastro.
  final String? gender;

  bool get isAutomatic => kind.automatic;
}

class RafflePrize {
  const RafflePrize({
    required this.id,
    required this.name,
    required this.quantity,
    this.sponsorName,
    this.imageUrl,
  });

  static RafflePrize? fromMap(Map<Object?, Object?> map) {
    final id = readString(map['id']);
    if (id.isEmpty) return null;
    return RafflePrize(
      id: id,
      name: readString(map['name']),
      quantity: readInt(map['quantity'], fallback: 1).clamp(1, 1 << 20),
      sponsorName: readOptionalString(map['sponsorName']),
      imageUrl: readOptionalString(map['imageUrl']),
    );
  }

  final String id;
  final String name;
  final int quantity;
  final String? sponsorName;
  final String? imageUrl;
}

class RaffleReferral {
  const RaffleReferral({
    this.enabled = false,
    this.ticketsPerReferral = 1,
    this.maxBonusTickets = 0,
  });

  factory RaffleReferral.fromMap(Object? raw) {
    final map = readMap(raw);
    return RaffleReferral(
      enabled: map['enabled'] == true,
      ticketsPerReferral: readInt(map['ticketsPerReferral'], fallback: 1),
      maxBonusTickets: readInt(map['maxBonusTickets']),
    );
  }

  final bool enabled;
  final int ticketsPerReferral;
  final int maxBonusTickets;
}

enum RaffleWinnerStatus {
  pending('pending'),
  delivered('delivered'),
  disqualified('disqualified');

  const RaffleWinnerStatus(this.key);

  final String key;

  static RaffleWinnerStatus fromKey(Object? raw) {
    for (final status in values) {
      if (status.key == raw) return status;
    }
    return RaffleWinnerStatus.pending;
  }
}

class RaffleWinner {
  const RaffleWinner({
    required this.slot,
    required this.prizeId,
    required this.uid,
    required this.publicName,
    required this.luckyNumber,
    required this.status,
    this.photoUrl,
    this.tickets = 1,
    this.fromAlternate = false,
  });

  static RaffleWinner? fromMap(Map<Object?, Object?> map, int position) {
    final uid = readString(map['uid']);
    final prizeId = readString(map['prizeId']);
    if (uid.isEmpty || prizeId.isEmpty) return null;
    return RaffleWinner(
      slot: readInt(map['slot'], fallback: position),
      prizeId: prizeId,
      uid: uid,
      publicName: readString(map['publicName']),
      photoUrl: readOptionalString(map['photoUrl']),
      luckyNumber: readOptionalInt(map['luckyNumber']),
      tickets: readInt(map['tickets'], fallback: 1),
      status: RaffleWinnerStatus.fromKey(map['status']),
      fromAlternate: map['fromAlternate'] == true,
    );
  }

  final int slot;
  final String prizeId;
  final String uid;
  final String publicName;
  final String? photoUrl;

  /// `null` no modo "todo mundo" (não há número da sorte).
  final int? luckyNumber;
  final int tickets;
  final RaffleWinnerStatus status;
  final bool fromAlternate;

  /// Desclassificado não aparece como ganhador (o suplente entra no lugar).
  bool get stands => status != RaffleWinnerStatus.disqualified;
}

class Raffle {
  const Raffle({
    required this.id,
    required this.title,
    required this.status,
    this.entryMode = RaffleEntryMode.signup,
    this.description = '',
    this.coverUrl,
    this.closesAt,
    this.drawAt,
    this.drawnAt,
    this.prizes = const [],
    this.requirements = const [],
    this.referral = const RaffleReferral(),
    this.entrantCount = 0,
    this.ticketCount = 0,
    this.winners = const [],
    this.drawEntrantCount,
    this.cancelReason,
  });

  factory Raffle.fromMap(String id, Map<Object?, Object?> map) {
    final winners = readMapList(map['winners']);
    return Raffle(
      id: id,
      title: readString(map['title']),
      description: readString(map['description']),
      coverUrl: readOptionalString(map['coverUrl']),
      status: RaffleStatus.fromKey(map['status']),
      entryMode: RaffleEntryMode.fromKey(map['entryMode']),
      closesAt: readDate(map['closesAt']),
      drawAt: readDate(map['drawAt']),
      drawnAt: readDate(map['drawnAt']),
      prizes: List.unmodifiable(
        readMapList(
          map['prizes'],
        ).map(RafflePrize.fromMap).whereType<RafflePrize>(),
      ),
      requirements: List.unmodifiable(
        readMapList(
          map['requirements'],
        ).map(RaffleRequirement.fromMap).whereType<RaffleRequirement>(),
      ),
      referral: RaffleReferral.fromMap(map['referral']),
      entrantCount: readInt(map['entrantCount']),
      ticketCount: readInt(map['ticketCount']),
      winners: List.unmodifiable(
        [
          for (var i = 0; i < winners.length; i++)
            RaffleWinner.fromMap(winners[i], i),
        ].whereType<RaffleWinner>(),
      ),
      drawEntrantCount: readOptionalInt(
        readMap(map['drawProof'])['entrantCount'],
      ),
      cancelReason: readOptionalString(map['cancelReason']),
    );
  }

  final String id;
  final String title;
  final String description;
  final String? coverUrl;
  final RaffleStatus status;
  final RaffleEntryMode entryMode;
  final DateTime? closesAt;
  final DateTime? drawAt;
  final DateTime? drawnAt;
  final List<RafflePrize> prizes;
  final List<RaffleRequirement> requirements;
  final RaffleReferral referral;
  final int entrantCount;
  final int ticketCount;
  final List<RaffleWinner> winners;

  /// `drawProof.entrantCount`: quantos concorreram (`null` antes do sorteio).
  /// No modo "todo mundo" é o único total, já que `entrantCount` fica 0.
  final int? drawEntrantCount;
  final String? cancelReason;

  /// Vale para todos, sem inscrição.
  bool get isEveryone => entryMode == RaffleEntryMode.everyone;

  /// Só os atletas que a equipe escolheu, sem inscrição.
  bool get isSelected => entryMode == RaffleEntryMode.selected;

  /// Só `signup` tem inscrição (o "Participar").
  bool get hasSignup => entryMode == RaffleEntryMode.signup;

  /// Total de unidades sorteadas (`soma(quantity)`).
  int get prizeUnits => prizes.fold(0, (sum, p) => sum + p.quantity);

  RafflePrize? prizeById(String id) {
    for (final prize in prizes) {
      if (prize.id == id) return prize;
    }
    return null;
  }

  List<RaffleRequirement> get automaticRequirements =>
      List.unmodifiable(requirements.where((r) => r.isAutomatic));

  List<RaffleRequirement> get declaredRequirements =>
      List.unmodifiable(requirements.where((r) => !r.isAutomatic));

  /// Algum declarado pede o @ do Instagram.
  bool get needsInstagram => requirements.any((r) => r.kind.needsInstagram);
}
