/// Modelos de descoberta de ligas e torneios (paridade com athlete web).
library;
import 'kob/kob_category.dart';
import 'league_ranking_models.dart';
import 'tournament_payment_mode.dart';
import 'tournament_uniform_selection.dart';

enum TournamentGenderCat { m, f, mix }

enum TournamentFormat { dupla, individual }

enum TournamentListingStatus {
  scheduled,
  open,
  bracketsReady,
  almostFull,
  live,
  completed,
  ended,
}

class DiscoveryLeague {
  const DiscoveryLeague({
    required this.id,
    required this.name,
    required this.stages,
    this.seasonLabel,
    this.city,
    this.state,
    this.organizationName,
    this.managerId,
    this.description,
    this.coverUrl,
    this.sport = '',
    this.listingStatus,
    this.seasonStartAt,
    this.seasonEndAt,
    this.categories = const [],
    this.countingStagesMode = LeaguePointsCountingMode.best4Of6,
    this.plannedStagesCount,
    this.grandFinalEnabled = false,
    this.grandFinalSpots = 16,
    this.ladderId,
    this.acceptsNewcomers = false,
  });

  final String id;
  final String name;
  final String? seasonLabel;
  final String? city;
  final String? state;
  final String? organizationName;

  /// Organizador dono da liga (`leagues/{id}.managerId`), para abrir o perfil
  /// público. Nulo em documento que não traz o campo.
  final String? managerId;
  final String? description;
  final List<DiscoveryLeagueStage> stages;
  final String? coverUrl;

  /// Esporte da liga (`leagues/{id}.sport`, mesmo vocabulário do torneio —
  /// `league_create_mapper.dart` grava o nome do `TournamentSport`). Escolhe a
  /// capa padrão quando `coverUrl` falta.
  final String sport;
  final String? listingStatus;
  final DateTime? seasonStartAt;
  final DateTime? seasonEndAt;
  final List<DiscoveryLeagueCategory> categories;
  final LeaguePointsCountingMode countingStagesMode;
  final int? plannedStagesCount;
  final bool grandFinalEnabled;
  final int grandFinalSpots;

  /// Liga em escada: o Ranking Escada que ela espelha (cada etapa é uma
  /// rodada, sem torneio). `null` = liga de circuito.
  final String? ladderId;

  /// Liga em escada que aceita quem quiser entrar pela página do ranking.
  final bool acceptsNewcomers;

  bool get isLadder => ladderId != null;

  int get totalStagesCount => plannedStagesCount ?? stages.length;
}

class DiscoveryLeagueStage {
  const DiscoveryLeagueStage({
    required this.id,
    required this.name,
    required this.order,
    required this.tournamentIds,
    this.dateLabel,
    this.state,
    this.startAt,
    this.endAt,
    this.isGrandFinal = false,
  });

  final String id;
  final String name;
  final int order;
  final String? dateLabel;
  final List<String> tournamentIds;

  /// Só na liga em escada: a rodada não tem torneio, então a situação e o
  /// período vêm gravados pelo servidor.
  final LeagueStageState? state;
  final DateTime? startAt;
  final DateTime? endAt;

  /// A Grande Final gravada como etapa: não é uma etapa comum do circuito.
  final bool isGrandFinal;
}

enum LeagueStageState { done, current, upcoming }

class DiscoveryTournament {
  const DiscoveryTournament({
    required this.id,
    required this.name,
    required this.location,
    required this.city,
    required this.dateLabel,
    required this.startDate,
    required this.categories,
    required this.format,
    required this.priceLabel,
    required this.priceValue,
    required this.spotsLeft,
    required this.spotsTotal,
    required this.status,
    required this.featured,
    required this.enrolledCount,
    required this.liveMatchesNow,
    this.endDate,
    this.offerEndsAt,
    this.leagueId,
    this.leagueStageId,
    this.imageUrl,
    String? sport,
    this.categoryOffers = const [],
    this.createdAt,
    this.registrationOpensAt,
    this.managerId,
  }) : _sport = sport;

  final String id;
  final String name;
  final String location;
  final String city;
  final String dateLabel;
  final DateTime startDate;

  /// Último dia do evento (`endAt`). Num torneio de vários dias, é ele que diz
  /// se o evento já passou — o `startDate` passa logo no segundo dia.
  final DateTime? endDate;
  final List<TournamentGenderCat> categories;
  final TournamentFormat format;
  final String priceLabel;
  final double priceValue;
  final int spotsLeft;
  final int spotsTotal;
  final TournamentListingStatus status;
  final bool featured;
  final int enrolledCount;
  final int liveMatchesNow;
  final DateTime? offerEndsAt;
  final String? leagueId;
  final String? leagueStageId;

  /// Capa do torneio (`coverUrl`, `imageUrl`, etc. no Firestore).
  final String? imageUrl;

  /// Esporte do torneio (`tournaments/{id}.sport`, nome do enum
  /// `TournamentSport`). Escolhe a capa padrão quando `imageUrl` falta.
  ///
  /// Getter (não `final String`) de propósito: hot reload após adicionar o
  /// campo deixava instâncias em memória com slot nulo e derrubava a home.
  final String? _sport;
  String get sport => _sport ?? '';

  /// Categorias para inscrição (espelha Firestore `categories[]`).
  final List<TournamentCategoryOffer> categoryOffers;

  /// Data de criação do documento (`createdAt` no Firestore).
  final DateTime? createdAt;

  /// Instante em que as inscrições abrem (`registrationOpensAt` no Firestore).
  /// Antes dele o servidor recusa inscrição mesmo com o torneio `open`.
  final DateTime? registrationOpensAt;

  /// Organizador dono do torneio (`tournaments/{id}.managerId`). O card usa para o selo de
  /// verificado, lido de `organizerPublicProfiles/{managerId}`.
  final String? managerId;
}

class TournamentCategoryOffer {
  const TournamentCategoryOffer({
    required this.id,
    required this.name,
    required this.entryFee,
    this.spotsLeft = 0,
    this.maxTeams = 0,
    this.spotsTotal = 0,
    this.level = '',
    this.minLevel = '',
    this.ageBand = '',
    this.ageRestrictionMode = '',
    this.ageMinYears,
    this.ageMaxYears,
    this.ageReference = '',
    this.genderType = '',
    this.bracketFormat = '',
    this.registrationClosed = false,
    this.isCompleted = false,
    this.prizes = const [],
    this.uniformType,
    this.uniformNameOnShirt = false,
    this.uniformNumberOnShirt = false,
    this.uniformSizeOptionsTop = const [],
    this.uniformSizeOptionsShorts = const [],
    this.waitlistEnabled = true,
    this.qualifiersPerGroup = 2,
    this.overallQualifiers = 0,
    this.extraQualifiers = 0,
    this.teamSize,
    this.genderFree = false,
    this.genderCompositionMen,
    this.genderCompositionWomen,
    this.bracketPublished = false,
    this.startsAt,
    this.kob,
  });

  /// Id da categoria no Firestore (`categories[].id`); legado usa `categoryName`.
  final String id;
  final String name;
  final double entryFee;
  final int spotsLeft;

  /// Capacidade máxima da categoria (duplas ou vagas individuais).
  final int maxTeams;

  /// Legado / agregação; alinhado a [maxTeams] quando o Firestore envia `maxTeams`.
  final int spotsTotal;
  final String level;

  /// Piso de nível da categoria (`categories[].minLevel`) — abaixo dele o
  /// atleta é barrado mesmo cabendo no teto de [level]. Vazio = sem piso.
  final String minLevel;

  /// Restrição etária (espelha `categories[].ageRestriction`/`ageBand`).
  final String ageBand;
  final String
  ageRestrictionMode; // 'none'|'min'|'max'|'range' (vazio = derivar)
  final int? ageMinYears;
  final int? ageMaxYears;
  final String ageReference; // 'tournamentStart'|'yearEnd'|'registration'

  final String genderType;
  final String bracketFormat;
  final bool registrationClosed;
  final bool isCompleted;
  final List<TournamentCategoryPrize> prizes;

  /// `none` | `top_only` | `full` (backoffice UniformType).
  final String? uniformType;
  final bool uniformNameOnShirt;
  final bool uniformNumberOnShirt;
  final List<String> uniformSizeOptionsTop;
  final List<String> uniformSizeOptionsShorts;

  /// Herdado do torneio (`waitlistEnabled` na raiz do documento).
  final bool waitlistEnabled;

  /// Duplas que avançam por grupo (`categories[].qualifiersPerGroup`).
  final int qualifiersPerGroup;

  /// Modo "melhores campanhas" do grupos + mata-mata: quantas duplas passam
  /// pela classificação GERAL entre todos os grupos. 0 = por grupo
  /// ([qualifiersPerGroup]). Quando > 0, [qualifiersPerGroup] é só um valor de
  /// compatibilidade gravado pelo servidor e NÃO representa a regra.
  final int overallQualifiers;

  /// Modo "N por grupo + os X melhores Q-ésimos" do grupos + mata-mata
  /// (`extraQualifiers`). Com X > 0, [qualifiersPerGroup] (Q) é a colocação
  /// das vagas extras: passam 1…Q−1 de todo grupo e as X melhores Q-ésimas
  /// entre os grupos. 0 = desligado. Já sai 0 do mapper quando
  /// [overallQualifiers] > 0 (as melhores campanhas vencem).
  final int extraQualifiers;

  /// Categoria de EQUIPE nomeada (trio/quarteto/quinteto): 3–5.
  /// `null` = dupla clássica. Gravado pelo portal do organizador.
  final int? teamSize;

  /// Equipe sem restrição de gênero (`genderMode: 'free'`) — o `genderType`
  /// fica `mixed` só para exibição legada.
  final bool genderFree;

  /// Composição exata da equipe mista (homens + mulheres = [teamSize]).
  final int? genderCompositionMen;
  final int? genderCompositionWomen;

  /// Chave da categoria publicada (`categoryOps[id].bracketStatus`): esconde a
  /// ação de substituição no cliente — o servidor é a autoridade do gate.
  final bool bracketPublished;

  /// Início da categoria (`categories[].startsAt`) definido pelo organizador,
  /// sempre dentro do período do torneio. `null` = sem horário próprio.
  final DateTime? startsAt;

  /// Categoria de equipe nomeada (trio+) — dupla e individual seguem o fluxo
  /// clássico.
  bool get isTeamCategory => teamSize != null && teamSize! >= 3;

  /// Categoria individual (`teamSize: 1`): inscrição só do atleta.
  bool get isIndividualCategory => teamSize == 1;

  /// Plano e fases do Rei/Rainha da Praia; `null` em qualquer outro formato.
  final KobCategoryState? kob;

  /// Categoria Rei/Rainha da Praia: inscrição individual, duplas que mudam a
  /// cada rodada e tabela por atleta.
  bool get isKingOfBeach => isKingOfBeachBracketFormat(bracketFormat);

  /// Elenco por inscrição: 1 na individual, 2 na dupla, 3–5 na equipe.
  int get rosterSize => teamSize ?? 2;

  /// "Individual" / "Dupla" / "Trio" / "Quarteto" / "Quinteto" — pill de formato.
  String get formatLabel => switch (teamSize) {
    1 => 'Individual',
    3 => 'Trio',
    4 => 'Quarteto',
    5 => 'Quinteto',
    _ => 'Dupla',
  };

  /// Unidade das vagas ("duplas"/"equipes").
  String get unitLabel => isIndividualCategory
      ? 'atletas'
      : (isTeamCategory ? 'equipes' : 'duplas');
  String get unitSingular =>
      isIndividualCategory ? 'atleta' : (isTeamCategory ? 'equipe' : 'dupla');

  /// Detalhe de gênero da equipe: "Livre" ou "2H + 2M" (misto exato).
  String? get genderDetail {
    if (!isTeamCategory) return null;
    if (genderFree) return 'Livre';
    final men = genderCompositionMen;
    final women = genderCompositionWomen;
    if (men == null || women == null || men == 0 || women == 0) return null;
    return '${men}H + ${women}M';
  }
}

class TournamentCategoryPrize {
  const TournamentCategoryPrize({
    required this.position,
    required this.value,
    this.label,
  });

  final String position;
  final double value;
  final String? label;
}

class TournamentDiscoveryLiveStats {
  const TournamentDiscoveryLiveStats({
    required this.activeTournaments,
    required this.matchesLiveNow,
    required this.openRegistrations,
  });

  final int activeTournaments;
  final int matchesLiveNow;
  final int openRegistrations;
}

enum TournamentDiscoveryCategoryFilter { all, m, f, mix }

class MyTournamentRegistration {
  const MyTournamentRegistration({
    required this.registrationId,
    required this.tournamentId,
    required this.tournamentName,
    required this.dateLabel,
    required this.statusLabel,
    required this.isPaid,
    required this.categoryId,
    this.startDate,
    this.endDate,
    this.listingStatus,
    this.locationLine,
    this.listingStatusRaw,
    this.teamId,
    this.isWaitlist = false,
    this.athleteHasReserved = false,
    this.partnerPending = false,
    this.hasPartialPayment = false,
    this.participantUids = const [],
    this.player1Id,
    this.teamSize,
    this.teamName,
    this.uniformPlayer1,
    this.uniformPlayer2,
    this.uniformByUid = const {},
    this.category,
    this.paymentMode = TournamentPaymentMode.appPixCard,
    this.tournamentIsCancelled = false,
    this.captainUid,
    this.substitutionHistory = const [],
  });

  final String registrationId;
  final String tournamentId;
  final String tournamentName;
  final String dateLabel;
  final String statusLabel;
  final bool isPaid;
  final String categoryId;
  final DateTime? startDate;
  final DateTime? endDate;
  final TournamentListingStatus? listingStatus;
  final String? locationLine;
  final String? listingStatusRaw;
  final String? teamId;
  final bool isWaitlist;
  final bool athleteHasReserved;

  /// Inscrição solo com vaga de parceiro em aberto (sem player2 confirmado).
  final bool partnerPending;

  /// Alguém da dupla já pagou uma parcela (`sharePaidUids` não vazio) —
  /// cancelamento pelo atleta fica bloqueado (exigiria estorno).
  final bool hasPartialPayment;

  /// Elenco da inscrição. Pode vir vazio em doc legado (`registerSolo` antigo
  /// grava só `player1Id`; o convidado entra por `arrayUnion` depois).
  final List<String> participantUids;
  final String? player1Id;

  /// Categoria de equipe nomeada (trio+): 3–5. `null` = dupla clássica.
  final int? teamSize;
  final String? teamName;

  /// Uniformes por slot (dupla) ou por uid (equipe trio+) — mesmo formato do
  /// doc da inscrição. `null`/vazio = atleta ainda não escolheu.
  final TournamentUniformSelection? uniformPlayer1;
  final TournamentUniformSelection? uniformPlayer2;
  final Map<String, TournamentUniformSelection> uniformByUid;

  /// Categoria resolvida no torneio (`categories[].id`, legado por nome) —
  /// `null` quando o torneio não resolve ou a categoria sumiu do doc.
  final TournamentCategoryOffer? category;
  final TournamentPaymentMode paymentMode;

  /// Torneio cancelado pelo organizador (`listingStatus` bruto).
  final bool tournamentIsCancelled;

  /// Capitão da equipe (trio+); `null` em dupla.
  final String? captainUid;

  /// Trocas de atleta já feitas nesta inscrição (`substitutionHistory`).
  final List<RegistrationSubstitutionEntry> substitutionHistory;
}

/// Registro de uma troca de atleta na inscrição, gravado pelo backend no
/// aceite do convite de substituição.
class RegistrationSubstitutionEntry {
  const RegistrationSubstitutionEntry({
    required this.outName,
    required this.inName,
    this.at,
    this.reason,
    this.reasonNote,
  });

  final String outName;
  final String inName;
  final DateTime? at;

  /// Motivo declarado (chave de `substitutionReasonLabels`) e nota livre
  /// opcional — vazio quando o convite não os informou.
  final String? reason;
  final String? reasonNote;
}
