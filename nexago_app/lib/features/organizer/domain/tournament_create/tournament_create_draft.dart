import 'package:flutter/foundation.dart';

/// Na ordem do catálogo (suporte `competition`) — o teste de paridade compara
/// com ela.
enum TournamentSport {
  beachVolleyball,
  indoorVolleyball,
  footvolley,
  tennis,
  beachTennis,
  padel,
}

/// Perfil de placar cru da categoria (`scoringProfile` do doc) ou `null`.
Map<String, dynamic>? scoringProfileRawOf(Object? raw) =>
    raw is Map ? Map<String, dynamic>.from(raw) : null;

/// Leitura de `sport` vinda do Firestore ou da sessão local.
///
/// [raw] só é preenchido quando o valor existe e o enum não o representa.
/// É o que volta pro doc no save: esta versão do app não pode rebaixar um
/// esporte que não conhece (spec multiesporte 2026-10-03, fase 0). Valor
/// ausente ou vazio cai no default sem [raw], porque doc legado sem o campo
/// não é "esporte desconhecido".
typedef ParsedTournamentSport = ({TournamentSport sport, String? raw});

ParsedTournamentSport parseTournamentSport(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return (sport: TournamentSport.beachVolleyball, raw: null);
  }
  for (final known in TournamentSport.values) {
    if (known.name == trimmed) return (sport: known, raw: null);
  }
  return (sport: TournamentSport.beachVolleyball, raw: trimmed);
}

enum TournamentBracketSystem {
  groupsThenKnockout,
  singleElimination,
  roundRobin,
  groupsWithRepechage,
  doubleElimination,
  /// King of the Court: a unidade é uma RODADA com 3 a 5 duplas na mesma quadra
  /// e uma tabela de pontos, não uma partida de dois lados
  /// (`docs/business-rules/king-of-court.md`).
  kingOfCourt,
}

enum TournamentBestOf { singleSet, bestOf3, bestOf5 }

enum TournamentPaymentMode { appPixCard, directWithOrganizer }

/// Formas aceitas no pagamento pelo app (`tournaments.onlinePaymentMethods`;
/// só vale com [TournamentPaymentMode.appPixCard]). Padrão: as duas.
enum TournamentOnlinePaymentMethods { pixAndCard, pixOnly, cardOnly }

extension TournamentOnlinePaymentMethodsX on TournamentOnlinePaymentMethods {
  /// Lista explícita gravada no Firestore.
  List<String> get firestoreValue => switch (this) {
    TournamentOnlinePaymentMethods.pixAndCard => const ['pix', 'card'],
    TournamentOnlinePaymentMethods.pixOnly => const ['pix'],
    TournamentOnlinePaymentMethods.cardOnly => const ['card'],
  };
}

/// Lê `onlinePaymentMethods`. Ausente, vazio ou fora do contrato = as duas
/// (todo o acervo anterior à escolha) — mesma regra das functions.
TournamentOnlinePaymentMethods parseTournamentOnlinePaymentMethods(
  Object? raw,
) {
  if (raw is! List) return TournamentOnlinePaymentMethods.pixAndCard;
  final pix = raw.contains('pix');
  final card = raw.contains('card');
  if (pix && !card) return TournamentOnlinePaymentMethods.pixOnly;
  if (card && !pix) return TournamentOnlinePaymentMethods.cardOnly;
  return TournamentOnlinePaymentMethods.pixAndCard;
}

enum TournamentVisibility { publicListing, linkOnly }

enum TournamentCategoryGender { male, female, mixed }

/// `team` é legado (nunca foi oferecido na UI); os formatos de equipe reais
/// são `trio`/`quarteto`/`quinteto` — categorias de EQUIPE nomeada, criadas
/// pelo portal do organizador. O app precisa conhecê-los para não corromper
/// o doc ao reeditar (parse desconhecido caía em `dupla` e regravava).
enum TournamentCategoryDispute { individual, dupla, trio, quarteto, quinteto, team }

/// Tamanho do elenco por disputa (dupla=2, trio=3…; `team` legado conta como 2).
int disputeTeamSize(TournamentCategoryDispute dispute) {
  switch (dispute) {
    case TournamentCategoryDispute.individual:
      return 1;
    case TournamentCategoryDispute.trio:
      return 3;
    case TournamentCategoryDispute.quarteto:
      return 4;
    case TournamentCategoryDispute.quinteto:
      return 5;
    case TournamentCategoryDispute.dupla:
    case TournamentCategoryDispute.team:
      return 2;
  }
}

/// Categoria de equipe nomeada (trio+) — dupla segue o fluxo clássico.
bool isTeamDispute(TournamentCategoryDispute dispute) =>
    disputeTeamSize(dispute) >= 3;

enum TournamentAgeBand {
  open,
  sub13,
  sub15,
  sub17,
  sub19,
  sub21,
  sub23,
  plus30,
  plus35,
  plus40,
  plus45,
  plus50,
  plus55,
  plus60,
}

/// Nível da categoria. `beginner`/`intermediate` são a escada legada de 3
/// níveis (mantidos para parse de categorias antigas e para esportes sem
/// escada própria); `iniciante1..avancado2` + `open` formam a escada de
/// 7 níveis do vôlei (ranks unificados com o perfil do atleta).
enum TournamentSkillLevel {
  beginner,
  intermediate,
  open,
  iniciante1,
  iniciante2,
  intermediario1,
  intermediario2,
  avancado1,
  avancado2,
}

/// Referência usada para calcular a idade do atleta nas restrições etárias.
enum TournamentAgeReference { tournamentStart, yearEnd, registration }

/// Prêmio de uma colocação dentro de uma categoria.
@immutable
class TournamentCategoryPrizeDraft {
  const TournamentCategoryPrizeDraft({
    required this.position,
    required this.valueCents,
    this.label,
  });

  final String position;
  final int valueCents;
  final String? label;

  TournamentCategoryPrizeDraft copyWith({
    String? position,
    int? valueCents,
    String? label,
  }) {
    return TournamentCategoryPrizeDraft(
      position: position ?? this.position,
      valueCents: valueCents ?? this.valueCents,
      label: label ?? this.label,
    );
  }
}

/// Categoria configurada no wizard (B3 / B3.1).
@immutable
class TournamentCategoryDraft {
  const TournamentCategoryDraft({
    required this.id,
    this.name = '',
    this.gender = TournamentCategoryGender.male,
    this.dispute = TournamentCategoryDispute.dupla,
    this.ageBand = TournamentAgeBand.open,
    this.skillLevel = TournamentSkillLevel.open,
    this.ageReference = TournamentAgeReference.tournamentStart,
    this.ageCustomEnabled = false,
    this.ageMinYears,
    this.ageMaxYears,
    this.spots = 16,
    this.useDefaultPrice = true,
    this.priceCents = 18000,
    this.bracketSystem = TournamentBracketSystem.groupsThenKnockout,
    this.teamsPerGroup = 4,
    this.qualifiersPerGroup = 2,
    this.overallQualifiers = 0,
    this.kocTeamsPerCourt = 4,
    this.kocQualifiersPerRound = 2,
    this.kocRoundDurationSec = 900,
    // Padrão do NexaGO: partida de set único. MD3/MD5 são escolha explícita
    // do organizador no wizard.
    this.bestOf = TournamentBestOf.singleSet,
    this.finalBestOf5 = true,
    this.knockoutBestOf3 = false,
    this.scoringProfileRaw,
    this.maxRegistrationsPerAthlete = 2,
    this.prizes = const [],
    this.genderFree = false,
    this.menCount,
    this.womenCount,
    this.minLevel = '',
    this.startsAt,
  });

  final String id;
  final String name;
  final TournamentCategoryGender gender;
  final TournamentCategoryDispute dispute;
  final TournamentAgeBand ageBand;
  final TournamentSkillLevel skillLevel;

  /// Restrição etária configurável. Quando [ageCustomEnabled] é falso, a
  /// restrição deriva de [ageBand] (Sub-N→idade máx N, +N→idade mín N, Livre→
  /// nenhuma). Quando true, usa [ageMinYears]/[ageMaxYears] (modo inferido:
  /// só mín, só máx, ou faixa). [ageReference] vale em ambos os casos.
  final TournamentAgeReference ageReference;
  final bool ageCustomEnabled;
  final int? ageMinYears;
  final int? ageMaxYears;

  final int spots;
  final bool useDefaultPrice;
  final int priceCents;
  final TournamentBracketSystem bracketSystem;
  final int teamsPerGroup;
  final int qualifiersPerGroup;

  /// Modo "melhores campanhas" do grupos + mata-mata
  /// (`categories[].overallQualifiers`): as K melhores de uma classificação
  /// geral entre todos os grupos passam; 0 = por grupo
  /// ([qualifiersPerGroup]). Gravado pelo portal web — o editor do app não o
  /// altera, só mostra e preserva no roundtrip de edição (mesmo contrato de
  /// [genderFree]/[minLevel]); sem isso, salvar o torneio pelo app devolveria
  /// a categoria ao modo por grupo em silêncio.
  final int overallQualifiers;

  /// Config do King of the Court. Só vale quando [bracketSystem] é
  /// `kingOfCourt`; nos outros formatos fica no doc sem efeito, o que mantém a
  /// escolha do organizador se ele trocar de formato e voltar.
  final int kocTeamsPerCourt;
  final int kocQualifiersPerRound;
  final int kocRoundDurationSec;

  final TournamentBestOf bestOf;
  final bool finalBestOf5;

  /// Mata-mata (quartas, semis, final…) em MD3 mesmo com a categoria em set
  /// único: a chave já nasce assim, sem depender de ajuste partida a partida.
  final bool knockoutBestOf3;

  /// Perfil de placar da categoria (spec multiesporte), cru como está no doc.
  /// O wizard ainda não o edita (2d2), mas precisa carregá-lo: o array
  /// `categories` é regravado inteiro, e um campo ausente aqui é apagado.
  final Map<String, dynamic>? scoringProfileRaw;
  final int maxRegistrationsPerAthlete;
  final List<TournamentCategoryPrizeDraft> prizes;

  /// Categoria de EQUIPE (trio+) sem restrição de gênero (`genderMode: 'free'`).
  /// O editor do app não oferece esses campos — eles existem para o roundtrip
  /// de edição preservar o que o portal gravou.
  final bool genderFree;

  /// Composição exata da equipe mista (homens + mulheres = tamanho da equipe).
  final int? menCount;
  final int? womenCount;

  /// Faixa de nível (label, ex.: "Avançado 1") gravada pelo portal web em
  /// `minLevel` — piso da categoria (`''` = sem piso, só em categoria
  /// legada). O editor do app agora expõe esse campo via os chips de preset
  /// de faixa (`categoryLevelPresets`/`activeCategoryLevelPreset` em
  /// `tournament_create_logic.dart`) — fora dos 6 presets, o valor só
  /// sobrevive pelo roundtrip de edição preservando o que outra superfície
  /// gravou (mesmo contrato de [genderFree]/[menCount]).
  final String minLevel;

  /// Data e hora em que a categoria começa a jogar (`startsAt` no doc).
  /// Opcional: `null` = sem horário próprio. Quando existe, cai dentro do
  /// período do torneio — ver `categoryStartError` em
  /// `tournament_create_logic.dart`.
  final DateTime? startsAt;

  TournamentCategoryDraft copyWith({
    String? id,
    String? name,
    TournamentCategoryGender? gender,
    TournamentCategoryDispute? dispute,
    TournamentAgeBand? ageBand,
    TournamentSkillLevel? skillLevel,
    TournamentAgeReference? ageReference,
    bool? ageCustomEnabled,
    int? ageMinYears,
    int? ageMaxYears,
    bool clearAgeMinYears = false,
    bool clearAgeMaxYears = false,
    int? spots,
    bool? useDefaultPrice,
    int? priceCents,
    TournamentBracketSystem? bracketSystem,
    int? teamsPerGroup,
    int? qualifiersPerGroup,
    int? overallQualifiers,
    int? kocTeamsPerCourt,
    int? kocQualifiersPerRound,
    int? kocRoundDurationSec,
    TournamentBestOf? bestOf,
    bool? finalBestOf5,
    bool? knockoutBestOf3,
    Map<String, dynamic>? scoringProfileRaw,
    int? maxRegistrationsPerAthlete,
    List<TournamentCategoryPrizeDraft>? prizes,
    bool? genderFree,
    int? menCount,
    int? womenCount,
    String? minLevel,
    DateTime? startsAt,
    bool clearStartsAt = false,
  }) {
    return TournamentCategoryDraft(
      id: id ?? this.id,
      name: name ?? this.name,
      gender: gender ?? this.gender,
      dispute: dispute ?? this.dispute,
      ageBand: ageBand ?? this.ageBand,
      skillLevel: skillLevel ?? this.skillLevel,
      ageReference: ageReference ?? this.ageReference,
      ageCustomEnabled: ageCustomEnabled ?? this.ageCustomEnabled,
      ageMinYears: clearAgeMinYears ? null : (ageMinYears ?? this.ageMinYears),
      ageMaxYears: clearAgeMaxYears ? null : (ageMaxYears ?? this.ageMaxYears),
      spots: spots ?? this.spots,
      useDefaultPrice: useDefaultPrice ?? this.useDefaultPrice,
      priceCents: priceCents ?? this.priceCents,
      bracketSystem: bracketSystem ?? this.bracketSystem,
      teamsPerGroup: teamsPerGroup ?? this.teamsPerGroup,
      qualifiersPerGroup: qualifiersPerGroup ?? this.qualifiersPerGroup,
      overallQualifiers: overallQualifiers ?? this.overallQualifiers,
      kocTeamsPerCourt: kocTeamsPerCourt ?? this.kocTeamsPerCourt,
      kocQualifiersPerRound:
          kocQualifiersPerRound ?? this.kocQualifiersPerRound,
      kocRoundDurationSec: kocRoundDurationSec ?? this.kocRoundDurationSec,
      bestOf: bestOf ?? this.bestOf,
      finalBestOf5: finalBestOf5 ?? this.finalBestOf5,
      knockoutBestOf3: knockoutBestOf3 ?? this.knockoutBestOf3,
      scoringProfileRaw: scoringProfileRaw ?? this.scoringProfileRaw,
      maxRegistrationsPerAthlete:
          maxRegistrationsPerAthlete ?? this.maxRegistrationsPerAthlete,
      prizes: prizes ?? this.prizes,
      genderFree: genderFree ?? this.genderFree,
      menCount: menCount ?? this.menCount,
      womenCount: womenCount ?? this.womenCount,
      minLevel: minLevel ?? this.minLevel,
      startsAt: clearStartsAt ? null : (startsAt ?? this.startsAt),
    );
  }
}

/// Estado completo do wizard de criação de torneio (7 passos).
@immutable
class TournamentCreateDraft {
  const TournamentCreateDraft({
    this.tournamentId,
    this.sport = TournamentSport.beachVolleyball,
    this.sportRaw,
    this.name = '',
    this.coverImagePath,
    this.coverImageUrl,
    this.description = '',
    this.arenaId,
    this.locationName = '',
    this.locationAddress = '',
    this.city = '',
    this.state = '',
    this.startAt,
    this.endAt,
    this.firstMatchAt,
    this.courtsCount = 4,
    this.categories = const [],
    this.defaultPriceCents = 22000,
    this.registrationOpensAt,
    this.registrationClosesAt,
    this.paymentMode = TournamentPaymentMode.appPixCard,
    this.onlinePaymentMethods = TournamentOnlinePaymentMethods.pixAndCard,
    this.organizerPixKey = '',
    this.organizerPixKeyType = '',
    this.organizerPixRecipientName = '',
    this.organizerPixCity = '',
    this.waitlistEnabled = true,
    this.inviteConfirmEnabled = false,
    this.requireFormedPair = false,
    this.cashPrizesEnabled = true,
    this.regulationPdfPath,
    this.regulationNotes = '',
    this.uniformRequired = true,
    this.uniformNumberOnShirt = true,
    this.uniformNameOnShirt = true,
    this.rankingEnabled = true,
    this.rankingTableId = 'nexago_standalone',
    this.autoTechnicalTimeout = false,
    this.visibility = TournamentVisibility.publicListing,
  });

  final String? tournamentId;
  final TournamentSport sport;

  /// Valor de `sport` que o enum não representa (ver [parseTournamentSport]).
  /// Quando presente, o seletor fica travado e é ele que vai pro Firestore.
  final String? sportRaw;

  /// O que gravar em `tournaments.sport`.
  String get sportFirestoreValue => sportRaw ?? sport.name;

  final String name;
  final String? coverImagePath;
  final String? coverImageUrl;
  final String description;
  final String? arenaId;
  final String locationName;
  final String locationAddress;
  final String city;
  final String state;
  final DateTime? startAt;
  final DateTime? endAt;
  final DateTime? firstMatchAt;
  final int courtsCount;
  final List<TournamentCategoryDraft> categories;
  final int defaultPriceCents;
  final DateTime? registrationOpensAt;
  final DateTime? registrationClosesAt;
  final TournamentPaymentMode paymentMode;

  /// Formas aceitas quando [paymentMode] é appPixCard.
  final TournamentOnlinePaymentMethods onlinePaymentMethods;

  /// Dados PIX do organizador (usados quando [paymentMode] é directWithOrganizer).
  final String organizerPixKey;
  final String organizerPixKeyType;
  final String organizerPixRecipientName;
  final String organizerPixCity;

  final bool waitlistEnabled;
  final bool inviteConfirmEnabled;

  /// Sem inscrição individual: em categoria de dupla a vaga só nasce quando o
  /// parceiro aceita o convite. Lido pela Cloud Function
  /// `registerSoloTournament`, que recusa a reserva solo.
  final bool requireFormedPair;
  final bool cashPrizesEnabled;
  final String? regulationPdfPath;
  final String regulationNotes;
  final bool uniformRequired;
  final bool uniformNumberOnShirt;
  final bool uniformNameOnShirt;
  final bool rankingEnabled;
  final String rankingTableId;

  /// Tempo técnico automático quando a soma do set chega a 21 (só vôlei de
  /// praia — ver [autoTechnicalTimeoutAvailable]). Lido pelas mesas, que abrem
  /// o minuto sozinhas.
  final bool autoTechnicalTimeout;
  final TournamentVisibility visibility;

  /// O tempo técnico automático do 21º ponto é regra do vôlei de praia: só ele
  /// oferece a opção. Espelho de `autoTechnicalTimeoutAvailable` do painel web.
  bool get autoTechnicalTimeoutAvailable =>
      sportRaw == null && sport == TournamentSport.beachVolleyball;

  int get totalSpots => categories.fold<int>(0, (sum, c) => sum + c.spots);

  int get totalPrizeCents => categories.fold<int>(
    0,
    (sum, c) => sum + c.prizes.fold<int>(0, (pSum, p) => pSum + p.valueCents),
  );

  TournamentCreateDraft copyWith({
    String? tournamentId,
    bool clearTournamentId = false,
    TournamentSport? sport,
    String? sportRaw,
    bool clearSportRaw = false,
    String? name,
    String? coverImagePath,
    bool clearCoverImagePath = false,
    String? coverImageUrl,
    bool clearCoverImageUrl = false,
    String? description,
    String? arenaId,
    bool clearArenaId = false,
    String? locationName,
    String? locationAddress,
    String? city,
    String? state,
    DateTime? startAt,
    DateTime? endAt,
    DateTime? firstMatchAt,
    int? courtsCount,
    List<TournamentCategoryDraft>? categories,
    int? defaultPriceCents,
    DateTime? registrationOpensAt,
    DateTime? registrationClosesAt,
    TournamentPaymentMode? paymentMode,
    TournamentOnlinePaymentMethods? onlinePaymentMethods,
    String? organizerPixKey,
    String? organizerPixKeyType,
    String? organizerPixRecipientName,
    String? organizerPixCity,
    bool? waitlistEnabled,
    bool? inviteConfirmEnabled,
    bool? requireFormedPair,
    bool? cashPrizesEnabled,
    String? regulationPdfPath,
    bool clearRegulationPdfPath = false,
    String? regulationNotes,
    bool? uniformRequired,
    bool? uniformNumberOnShirt,
    bool? uniformNameOnShirt,
    bool? rankingEnabled,
    String? rankingTableId,
    bool? autoTechnicalTimeout,
    TournamentVisibility? visibility,
  }) {
    return TournamentCreateDraft(
      tournamentId: clearTournamentId
          ? null
          : (tournamentId ?? this.tournamentId),
      sport: sport ?? this.sport,
      sportRaw: clearSportRaw ? null : (sportRaw ?? this.sportRaw),
      name: name ?? this.name,
      coverImagePath: clearCoverImagePath
          ? null
          : (coverImagePath ?? this.coverImagePath),
      coverImageUrl: clearCoverImageUrl
          ? null
          : (coverImageUrl ?? this.coverImageUrl),
      description: description ?? this.description,
      arenaId: clearArenaId ? null : (arenaId ?? this.arenaId),
      locationName: locationName ?? this.locationName,
      locationAddress: locationAddress ?? this.locationAddress,
      city: city ?? this.city,
      state: state ?? this.state,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      firstMatchAt: firstMatchAt ?? this.firstMatchAt,
      courtsCount: courtsCount ?? this.courtsCount,
      categories: categories ?? this.categories,
      defaultPriceCents: defaultPriceCents ?? this.defaultPriceCents,
      registrationOpensAt: registrationOpensAt ?? this.registrationOpensAt,
      registrationClosesAt: registrationClosesAt ?? this.registrationClosesAt,
      paymentMode: paymentMode ?? this.paymentMode,
      onlinePaymentMethods: onlinePaymentMethods ?? this.onlinePaymentMethods,
      organizerPixKey: organizerPixKey ?? this.organizerPixKey,
      organizerPixKeyType: organizerPixKeyType ?? this.organizerPixKeyType,
      organizerPixRecipientName:
          organizerPixRecipientName ?? this.organizerPixRecipientName,
      organizerPixCity: organizerPixCity ?? this.organizerPixCity,
      waitlistEnabled: waitlistEnabled ?? this.waitlistEnabled,
      inviteConfirmEnabled: inviteConfirmEnabled ?? this.inviteConfirmEnabled,
      requireFormedPair: requireFormedPair ?? this.requireFormedPair,
      cashPrizesEnabled: cashPrizesEnabled ?? this.cashPrizesEnabled,
      regulationPdfPath: clearRegulationPdfPath
          ? null
          : (regulationPdfPath ?? this.regulationPdfPath),
      regulationNotes: regulationNotes ?? this.regulationNotes,
      uniformRequired: uniformRequired ?? this.uniformRequired,
      uniformNumberOnShirt: uniformNumberOnShirt ?? this.uniformNumberOnShirt,
      uniformNameOnShirt: uniformNameOnShirt ?? this.uniformNameOnShirt,
      rankingEnabled: rankingEnabled ?? this.rankingEnabled,
      rankingTableId: rankingTableId ?? this.rankingTableId,
      autoTechnicalTimeout: autoTechnicalTimeout ?? this.autoTechnicalTimeout,
      visibility: visibility ?? this.visibility,
    );
  }
}

enum TournamentCreateStep {
  identity,
  location,
  categories,
  registration,
  prizes,
  rules,
  review,
}

extension TournamentCreateStepX on TournamentCreateStep {
  int get index => TournamentCreateStep.values.indexOf(this);
  int get number => index + 1;
  static int get total => TournamentCreateStep.values.length;
}
