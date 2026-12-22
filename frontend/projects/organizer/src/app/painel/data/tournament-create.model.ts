/** Porta fiel de `tournament_create_draft.dart` + `tournament_create_logic.dart` (Flutter):
 *  o rascunho do wizard de criação de torneio e suas regras de validação/rótulos. Os VALORES
 *  string dos "enums" são os `name` dos enums Dart — é o que vai pro Firestore, então não
 *  renomear. */

import { KOC_LEGACY_MAX_TEAMS_PER_ROUND, type KocPhaseSpec } from './koc-phase-plan';
import { legacyScoringProfile, scoringProfileFromRaw, sportLabel, SPORT_CATALOG, type ScoringProfile } from '@nexago/sports';

export type TournamentSport = 'beachVolleyball' | 'indoorVolleyball' | 'footvolley' | 'tennis' | 'beachTennis' | 'padel';
/** Na ordem do catálogo (suporte `competition`) — o teste de paridade compara com ela. */
export const KNOWN_TOURNAMENT_SPORTS: readonly TournamentSport[] = ['beachVolleyball', 'indoorVolleyball', 'footvolley', 'tennis', 'beachTennis', 'padel'];

/** Leitura de `sport` vinda do Firestore. `sportRaw` só é preenchido quando o
 *  valor existe e o tipo não o representa: é o que volta pro doc no save, para
 *  esta versão do portal nunca rebaixar um esporte que não conhece (spec
 *  multiesporte 2026-10-03, fase 0). Ausente/vazio cai no default sem raw. */
export interface ParsedTournamentSport {
  sport: TournamentSport;
  sportRaw: string | null;
}

export function parseTournamentSport(raw: unknown): ParsedTournamentSport {
  const value = typeof raw === 'string' ? raw.trim() : '';
  if ((KNOWN_TOURNAMENT_SPORTS as readonly string[]).includes(value)) {
    return { sport: value as TournamentSport, sportRaw: null };
  }
  return { sport: 'beachVolleyball', sportRaw: value || null };
}

/** O que gravar em `sport`. */
export function sportFirestoreValue(d: { sport: TournamentSport; sportRaw: string | null }): string {
  return d.sportRaw ?? d.sport;
}
export type TournamentBracketSystem = 'groupsThenKnockout' | 'singleElimination' | 'roundRobin' | 'groupsWithRepechage' | 'doubleElimination' | 'kingOfCourt' | 'kingOfBeach';
export type TournamentBestOf = 'singleSet' | 'bestOf3' | 'bestOf5';
export type TournamentPaymentMode = 'appPixCard' | 'directWithOrganizer';

/** Forma aceita no pagamento pelo app (`tournaments.onlinePaymentMethods`, só vale com
 *  `paymentMode === 'appPixCard'`). No cartão o atleta paga as taxas do cartão por cima; o
 *  repasse do organizador é o mesmo nas duas. */
export type OnlinePaymentMethod = 'pix' | 'card';

/** As três escolhas do organizador, na ordem dos chips. */
export const ONLINE_PAYMENT_OPTIONS: ReadonlyArray<{ label: string; methods: readonly OnlinePaymentMethod[] }> = [
  { label: 'Pix e cartão', methods: ['pix', 'card'] },
  { label: 'Só Pix', methods: ['pix'] },
  { label: 'Só cartão', methods: ['card'] },
];

/** Espelho de `tournamentOnlinePaymentMethods` (functions/src/tournament-registration-pix-helpers.ts):
 *  ausente, vazio ou fora do contrato = as duas — todo o acervo anterior à escolha. */
export function onlinePaymentMethodsOf(raw: unknown): OnlinePaymentMethod[] {
  if (!Array.isArray(raw)) return ['pix', 'card'];
  const methods = (['pix', 'card'] as const).filter((m) => raw.includes(m));
  return methods.length > 0 ? [...methods] : ['pix', 'card'];
}

/** Rótulo do chip da escolha ("Pix e cartão" / "Só Pix" / "Só cartão"). */
export function onlinePaymentLabel(methods: readonly OnlinePaymentMethod[]): string {
  const normalized = onlinePaymentMethodsOf(methods);
  if (normalized.length > 1) return 'Pix e cartão';
  return normalized[0] === 'pix' ? 'Só Pix' : 'Só cartão';
}

/** Escolha pelo rótulo do chip; rótulo desconhecido = as duas. */
export function onlinePaymentMethodsForLabel(label: string): OnlinePaymentMethod[] {
  const option = ONLINE_PAYMENT_OPTIONS.find((o) => o.label === label);
  return option ? [...option.methods] : ['pix', 'card'];
}

/** Resumo do pagamento ("Só Pix pelo app", "Pix e cartão pelo app", "pagamento direto"). */
export function paymentSummaryLabel(
  paymentMode: TournamentPaymentMode,
  methods: readonly OnlinePaymentMethod[],
  directLabel = 'pagamento direto',
): string {
  if (paymentMode !== 'appPixCard') return directLabel;
  return `${onlinePaymentLabel(methods)} pelo app`;
}
export type TournamentVisibility = 'publicListing' | 'linkOnly';
export type CategoryGender = 'male' | 'female' | 'mixed';
/** `team` é legado (nunca foi oferecido na UI); os formatos de equipe reais são trio/quarteto/quinteto. */
export type CategoryDispute = 'individual' | 'dupla' | 'trio' | 'quarteto' | 'quinteto' | 'team';
export type AgeBand =
  | 'open'
  | 'sub13'
  | 'sub15'
  | 'sub17'
  | 'sub19'
  | 'sub21'
  | 'sub23'
  | 'plus30'
  | 'plus35'
  | 'plus40'
  | 'plus45'
  | 'plus50'
  | 'plus55'
  | 'plus60';
export type SkillLevel =
  | 'beginner'
  | 'intermediate'
  | 'open'
  | 'iniciante1'
  | 'iniciante2'
  | 'intermediario1'
  | 'intermediario2'
  | 'avancado1'
  | 'avancado2';
export type AgeReference = 'tournamentStart' | 'yearEnd' | 'registration';

export interface CategoryPrizeDraft {
  position: string;
  valueCents: number;
  label?: string;
}

/** Config do Rei/Rainha da Praia (`kobConfig` no doc). Os nomes são o contrato com o servidor. */
export interface KobDraftConfig {
  groupCount: number;
  groupSize: number;
  /** Quantos avançam para a segunda fase; 0 = sem segunda fase (só com um grupo). */
  qualifiers: number;
  pointsPerWin: number;
}

export const DEFAULT_KOB_CONFIG: Readonly<KobDraftConfig> = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };

export interface TournamentCategoryDraft {
  id: string;
  name: string;
  gender: CategoryGender;
  dispute: CategoryDispute;
  /** Equipe (trio+) sem restrição de gênero — o `gender` fica `mixed` só para exibição legada. */
  genderFree: boolean;
  /** Composição exata (equipe mista): homens + mulheres = tamanho da equipe. */
  menCount: number;
  womenCount: number;
  ageBand: AgeBand;
  skillLevel: SkillLevel;
  /** Nível mínimo da faixa (preset "Elite" etc.) — `null` = sem piso, categorias sem faixa. */
  minSkillLevel: SkillLevel | null;
  ageReference: AgeReference;
  ageCustomEnabled: boolean;
  ageMinYears: number | null;
  ageMaxYears: number | null;
  spots: number;
  useDefaultPrice: boolean;
  priceCents: number;
  bracketSystem: TournamentBracketSystem;
  teamsPerGroup: number;
  qualifiersPerGroup: number;
  /** Modo "melhores campanhas" do grupos + mata-mata: quantas duplas da
   *  classificação geral (todos os grupos juntos) avançam. 0 = por grupo, e aí
   *  vale `qualifiersPerGroup`. */
  overallQualifiers: number;
  /** Modo "N por grupo + os melhores X-ésimos": quantas `qualifiersPerGroup`-ésimas
   *  colocadas (as de melhor campanha) também avançam. Com valor > 0,
   *  `qualifiersPerGroup` é Q, a colocação das vagas extras (passam direto Q − 1
   *  por grupo): "2 por grupo + 4 melhores 3ºs" = Q 3, X 4. 0 = desligado;
   *  "melhores campanhas" vence. */
  extraQualifiers: number;
  /** Config do King of the Court (`teamsPerCourt`/`qualifiersPerRound`/
   *  `roundDurationSec` no doc). Gravada sempre, e não só quando o formato é
   *  KOTC, para o roundtrip de edição não perder a escolha de quem troca de
   *  formato e volta — `resolveKocConfig` no backend lê esses nomes. */
  kocTeamsPerCourt: number;
  /** Rodadas que cada chave joga na classificatória. Acima de 1, cada rodada
   *  classifica UMA dupla e a vencedora sai — a chave encolhe (4 → 3). Some da
   *  TELA (Task 8): quem decide agora é a tela de gerar chave, que conhece as
   *  inscritas de verdade — o campo sobrevive só pra ler rascunho/torneio
   *  antigo, e é o que o servidor usa quando a categoria não tem plano. */
  kocRoundsPerBracket: number;
  /** Idem: some da tela pelo mesmo motivo. */
  kocQualifiersPerRound: number;
  kocRoundDurationSec: number;
  /** Teto de duplas por bateria — é isto, e não mais `kocTeamsPerCourt`, que o
   *  wizard mostra ("Máximo por bateria"): o piso/teto explícito que alimenta
   *  `kocProposePhasePlan` na estimativa por vagas e vira `kocMaxTeamsPerRound`
   *  na categoria. */
  kocMaxTeamsPerRound: number;
  /** Plano de fases da categoria, quando existe. O wizard não o EDITA — quem
   *  edita é a tela de gerar chave, que conhece as inscritas — mas precisa
   *  carregá-lo: a gravação reescreve o array `categories` inteiro a partir do
   *  draft, então um campo ausente aqui é um campo apagado do doc. E o plano
   *  vive no doc justamente porque o Sorteio ao Vivo o lê antes de a chave
   *  existir; perdê-lo faz o sorteio seguinte cair nas regras antigas. */
  kocPhases: KocPhaseSpec[] | null;
  /** Config do Rei/Rainha da Praia. Sempre presente no rascunho, mas só vai para o doc quando o
   *  formato é `kingOfBeach`. */
  kob: KobDraftConfig;
  bestOf: TournamentBestOf;
  finalBestOf5: boolean;
  /** Mata-mata (quartas, semis, final…) em MD3 mesmo com a categoria em set único: a chave já nasce assim. */
  knockoutBestOf3: boolean;
  maxRegistrationsPerAthlete: number;
  prizes: CategoryPrizeDraft[];
  /** Data e hora em que a categoria começa a jogar (`startsAt` no doc). Opcional: `null` =
   *  sem horário próprio (categoria antiga ou o organizador não definiu). Quando existe, cai
   *  dentro do período do torneio — ver `categoryStartError`. */
  startsAt: Date | null;
  /** Perfil de placar da categoria (spec multiesporte), cru como está no doc. O wizard ainda
   *  não o edita (2d2), mas precisa carregá-lo: o array `categories` é regravado inteiro, e um
   *  campo ausente aqui é um campo apagado. Ausente/`null` = sem perfil explícito. */
  scoringProfile?: Record<string, unknown> | null;
  /** Etapa de qualify da categoria (`null` = sem qualify). Gravada como uma segunda entrada em
   *  `categories[]` mais o vínculo `qualify[<categoryId>]` do doc — ver o mapper. */
  qualify: CategoryQualifyDraft | null;
}

/** Qualify de uma categoria: uma chave eliminatória à parte que manda `spots` duplas para a
 *  principal. `spots` da principal (o da categoria) são só as vagas diretas. */
export interface CategoryQualifyDraft {
  /** Id da categoria de qualify (gerado na criação, estável na edição). */
  categoryId: string;
  /** Vagas na principal via qualify (N). */
  spots: number;
  /** Limite de inscritos no qualify. */
  capacity: number;
  priceCents: number;
  startsAt: Date | null;
  /** Só leitura: o servidor grava e mantém; o portal nunca o envia. */
  promotedCount: number;
  /** Chave do qualify publicada: `spots` e `capacity` travados. */
  locked: boolean;
}

export interface TournamentCreateDraft {
  tournamentId: string | null;
  sport: TournamentSport;
  /** Valor de `sport` que o tipo não representa (ver `parseTournamentSport`). */
  sportRaw: string | null;
  name: string;
  coverImageUrl: string | null;
  description: string;
  arenaId: string | null;
  locationName: string;
  locationAddress: string;
  city: string;
  state: string;
  startAt: Date | null;
  endAt: Date | null;
  firstMatchAt: Date | null;
  courtsCount: number;
  categories: TournamentCategoryDraft[];
  defaultPriceCents: number;
  registrationOpensAt: Date | null;
  registrationClosesAt: Date | null;
  paymentMode: TournamentPaymentMode;
  /** Formas aceitas no pagamento pelo app — gravada explícita (`['pix']`, `['card']` ou as duas). */
  onlinePaymentMethods: OnlinePaymentMethod[];
  organizerPixKey: string;
  organizerPixKeyType: string;
  organizerPixRecipientName: string;
  organizerPixCity: string;
  waitlistEnabled: boolean;
  /** Vaga sem pagamento é liberada depois do prazo de garantia. */
  registrationHoldEnabled: boolean;
  /** Minutos de garantia da vaga depois que o elenco fecha. */
  registrationHoldMinutes: number;
  inviteConfirmEnabled: boolean;
  /** Sem inscrição individual: em categoria de dupla a vaga só nasce quando o parceiro aceita o
   *  convite. Lido pela Cloud Function `registerSoloTournament`, que recusa a reserva solo. */
  requireFormedPair: boolean;
  cashPrizesEnabled: boolean;
  regulationNotes: string;
  uniformRequired: boolean;
  uniformNumberOnShirt: boolean;
  uniformNameOnShirt: boolean;
  rankingEnabled: boolean;
  rankingTableId: string;
  /** Tempo técnico automático quando a soma do set chega a 21 (só vôlei de praia — ver
   *  `autoTechnicalTimeoutAvailable`). Lido pelas mesas, que abrem o minuto sozinhas. */
  autoTechnicalTimeout: boolean;
  visibility: TournamentVisibility;
  /** O atleta vê a lista de equipes inscritas (tela no app, aba no portal). Desligar esconde a
   *  lista nas duas superfícies, não a contagem de inscritos. */
  enrolledTeamsVisible: boolean;
  /** Ids das categorias de qualify que o doc tinha quando o rascunho foi carregado. Na edição,
   *  as que não estão mais no rascunho têm o vínculo apagado (`deleteField()`). */
  loadedQualifyCategoryIds: string[];
  /** Dos carregados, os que já não podem sair: chave publicada ou com classificados promovidos.
   *  Tirá-los deixaria a principal com `maxTeams` abaixo das equipes que ela já tem e as
   *  inscrições do qualify apontando para uma categoria que não existe mais. */
  protectedQualifyCategoryIds: string[];
}

export function emptyCategoryDraft(id: string): TournamentCategoryDraft {
  return {
    id,
    name: '',
    gender: 'male',
    dispute: 'dupla',
    genderFree: false,
    menCount: 2,
    womenCount: 1,
    ageBand: 'open',
    skillLevel: 'open',
    // Preset "Livre" (iniciante1–open) — categoria nova nasce com chip ativo e piso EXPLÍCITO,
    // nunca em `null` (marca reservada pra faixa legada — ver `CATEGORY_LEVEL_PRESETS`).
    minSkillLevel: 'iniciante1',
    ageReference: 'tournamentStart',
    ageCustomEnabled: false,
    ageMinYears: null,
    ageMaxYears: null,
    spots: 16,
    useDefaultPrice: true,
    priceCents: 18000,
    bracketSystem: 'groupsThenKnockout',
    teamsPerGroup: 4,
    qualifiersPerGroup: 2,
    overallQualifiers: 0,
    extraQualifiers: 0,
    kocTeamsPerCourt: KOC_DEFAULT_TEAMS_PER_COURT,
    kocQualifiersPerRound: KOC_DEFAULT_QUALIFIERS_PER_ROUND,
    kocRoundsPerBracket: 1,
    kocRoundDurationSec: KOC_DEFAULT_ROUND_DURATION_SEC,
    kocMaxTeamsPerRound: KOC_LEGACY_MAX_TEAMS_PER_ROUND,
    kocPhases: null,
    kob: { ...DEFAULT_KOB_CONFIG },
    // Padrão do NexaGO: partida de set único (MD3/MD5 são escolha explícita).
    bestOf: 'singleSet',
    finalBestOf5: false,
    knockoutBestOf3: false,
    maxRegistrationsPerAthlete: 2,
    prizes: [],
    startsAt: null,
    qualify: null,
  };
}

export function emptyTournamentDraft(): TournamentCreateDraft {
  return {
    tournamentId: null,
    sport: 'beachVolleyball',
    sportRaw: null,
    name: '',
    coverImageUrl: null,
    description: '',
    arenaId: null,
    locationName: '',
    locationAddress: '',
    city: '',
    state: '',
    startAt: null,
    endAt: null,
    firstMatchAt: null,
    courtsCount: 4,
    categories: [],
    defaultPriceCents: 22000,
    registrationOpensAt: null,
    registrationClosesAt: null,
    paymentMode: 'appPixCard',
    onlinePaymentMethods: ['pix', 'card'],
    organizerPixKey: '',
    organizerPixKeyType: '',
    organizerPixRecipientName: '',
    organizerPixCity: '',
    waitlistEnabled: true,
    registrationHoldEnabled: true,
    registrationHoldMinutes: 30,
    inviteConfirmEnabled: false,
    requireFormedPair: false,
    cashPrizesEnabled: true,
    regulationNotes: '',
    uniformRequired: true,
    uniformNumberOnShirt: true,
    uniformNameOnShirt: true,
    rankingEnabled: true,
    rankingTableId: 'nexago_standalone',
    autoTechnicalTimeout: false,
    visibility: 'publicListing',
    enrolledTeamsVisible: true,
    loadedQualifyCategoryIds: [],
    protectedQualifyCategoryIds: [],
  };
}

// ── Rótulos (mesmos textos do app) ────────────────────────────────────────────

/** Rótulos do catálogo canônico (`sports/catalog.json`) para os esportes do wizard. */
export const SPORT_LABEL = Object.fromEntries(
  KNOWN_TOURNAMENT_SPORTS.map((s) => [s, sportLabel(s) ?? s]),
) as Record<TournamentSport, string>;

export const BRACKET_SYSTEM_LABEL: Record<TournamentBracketSystem, string> = {
  groupsThenKnockout: 'Fase de grupos + mata-mata',
  singleElimination: 'Mata-mata (chave simples)',
  roundRobin: 'Todos contra todos',
  groupsWithRepechage: 'Grupos + repescagem',
  doubleElimination: 'Dupla eliminatória',
  kingOfCourt: 'King of the Court',
  kingOfBeach: 'Rei/Rainha da Praia',
};

export const BRACKET_SYSTEM_SHORT_LABEL: Record<TournamentBracketSystem, string> = {
  groupsThenKnockout: 'Grupos + SE',
  singleElimination: 'Chave simples',
  roundRobin: 'Pontos corridos',
  groupsWithRepechage: 'Grupos + repescagem',
  doubleElimination: 'Dupla eliminatória',
  kingOfCourt: 'King of the Court',
  kingOfBeach: 'Rei/Rainha da Praia',
};

export const BRACKET_SYSTEM_DESCRIPTION: Record<TournamentBracketSystem, string> = {
  groupsThenKnockout: 'Grupos classificatórios e depois eliminatória. O mais comum em torneios de praia.',
  singleElimination: 'Eliminação direta do início ao fim.',
  roundRobin: 'Pontos corridos: todos se enfrentam.',
  groupsWithRepechage: 'Quem perde cedo ganha uma segunda chance.',
  doubleElimination: 'Dupla eliminatória, sem fase de grupos.',
  kingOfCourt: 'Rodadas de 3 a 5 duplas na mesma quadra. Só quem está no trono pontua.',
  kingOfBeach: 'Inscrição individual. As duplas mudam a cada rodada e a classificação é por atleta.',
};

/** Formatos que só existem no vôlei de praia por enquanto (o spec multiesporte deixa os de outros
 *  esportes fora de escopo). */
const BEACH_VOLLEYBALL_ONLY_SYSTEMS: readonly TournamentBracketSystem[] = ['kingOfCourt', 'kingOfBeach'];

/** Formatos que o wizard oferece, na ordem da tela. */
export function bracketSystemsForSport(sport: TournamentSport): TournamentBracketSystem[] {
  const all: TournamentBracketSystem[] = ['groupsThenKnockout', 'singleElimination', 'doubleElimination', 'kingOfBeach', 'kingOfCourt', 'roundRobin', 'groupsWithRepechage'];
  return sport === 'beachVolleyball' ? all : all.filter((s) => !BEACH_VOLLEYBALL_ONLY_SYSTEMS.includes(s));
}

/** Formatos com geração de chave implementada (mesma lista do app). */
export const SUPPORTED_BRACKET_SYSTEMS: readonly TournamentBracketSystem[] = ['groupsThenKnockout', 'singleElimination', 'doubleElimination', 'kingOfCourt', 'kingOfBeach'];

/** Formatos da chave principal que aceitam qualify. */
export const QUALIFY_ELIGIBLE_SYSTEMS: readonly TournamentBracketSystem[] = ['groupsThenKnockout', 'singleElimination', 'doubleElimination'];

/**
 * Tamanhos suportados pelas plantas estáticas de dupla eliminação
 * (`functions/src/bracket-definitions`). É CÓPIA: a fonte da verdade é
 * `SUPPORTED_DE_TEAM_COUNTS` lá, e esta lista existe só para o painel não
 * chamar a CF sabendo que ela vai recusar (`de_unsupported_team_count`).
 * Contígua de 4 a 32 desde 15/09/2026, quando 28 a 31 entraram por derivação
 * da de 32 — antes disso havia buraco. Se um tamanho sair do conjunto de novo,
 * é aqui que o painel precisa acompanhar, senão ele libera na tela o que a CF
 * recusa na publicação.
 */
export const DE_TEAM_COUNTS: readonly number[] = [
  4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
  25, 26, 27, 28, 29, 30, 31, 32,
];

/** Primeiro problema do qualify da categoria, ou `null` (sem qualify também é `null`). */
export function qualifyDraftError(category: TournamentCategoryDraft): string | null {
  const qualify = category.qualify;
  if (!qualify) return null;
  if (!QUALIFY_ELIGIBLE_SYSTEMS.includes(category.bracketSystem)) return 'Qualify não está disponível para este formato.';
  if (qualify.spots < 1) return 'Informe ao menos 1 vaga via qualify.';
  if (qualify.capacity <= qualify.spots) return 'O limite do qualify precisa ser maior que as vagas em disputa.';
  if (category.bracketSystem === 'doubleElimination' && !DE_TEAM_COUNTS.includes(category.spots + qualify.spots)) {
    return 'Dupla eliminatória aceita de 4 a 32 equipes na chave principal.';
  }
  return null;
}

/** Qualify protegido (chave publicada ou com promovidos) que o rascunho tirou — desligado ou
 *  com a categoria apagada. Bloqueia publicar e salvar. */
export function qualifyRemovalError(draft: TournamentCreateDraft): string | null {
  const current = new Set(draft.categories.map((c) => c.qualify?.categoryId).filter((id): id is string => !!id));
  const removed = draft.protectedQualifyCategoryIds.some((id) => !current.has(id));
  return removed ? 'O qualify já tem inscritos.' : null;
}

export const BEST_OF_LABEL: Record<TournamentBestOf, string> = {
  singleSet: 'Set único',
  bestOf3: 'MD3',
  bestOf5: 'MD5',
};

/** Prazos oferecidos no wizard. Valor gravado é sempre em MINUTOS. */
export const REGISTRATION_HOLD_OPTIONS: ReadonlyArray<{ minutes: number; label: string }> = [
  { minutes: 15, label: '15 minutos' },
  { minutes: 30, label: '30 minutos' },
  { minutes: 60, label: '1 hora' },
  { minutes: 120, label: '2 horas' },
  { minutes: 1440, label: '24 horas' },
];

export function registrationHoldLabel(minutes: number): string {
  return REGISTRATION_HOLD_OPTIONS.find((o) => o.minutes === minutes)?.label ?? `${minutes} minutos`;
}

export const GENDER_LABEL: Record<CategoryGender, string> = { male: 'Masculino', female: 'Feminino', mixed: 'Misto' };
export const GENDER_SHORT: Record<CategoryGender, string> = { male: 'Masc', female: 'Fem', mixed: 'Misto' };

// ── Disputa / equipes (trio · quarteto · quinteto) ────────────────────────────

export const DISPUTE_LABEL: Record<CategoryDispute, string> = {
  individual: 'Individual',
  dupla: 'Dupla',
  trio: 'Trio',
  quarteto: 'Quarteto',
  quinteto: 'Quinteto',
  team: 'Equipe',
};

export const DISPUTE_TEAM_SIZE: Record<CategoryDispute, number> = {
  individual: 1,
  dupla: 2,
  trio: 3,
  quarteto: 4,
  quinteto: 5,
  team: 2,
};

/** Formatos oferecidos no builder (individual/`team` legado ficam de fora). */
export const DISPUTE_OPTIONS: readonly CategoryDispute[] = ['dupla', 'trio', 'quarteto', 'quinteto'];

const DISPUTE_BY_SIZE: Record<number, CategoryDispute> = {
  1: 'individual',
  2: 'dupla',
  3: 'trio',
  4: 'quarteto',
  5: 'quinteto',
};

/** Tipos de disputa que o wizard oferece para o esporte (`allowedTeamSizes` do catálogo;
 *  esporte sem a lista cai nas opções históricas). Individual só onde o esporte aceita. */
export function disputeOptionsForSport(sport: TournamentSport): CategoryDispute[] {
  const sizes = SPORT_CATALOG.find((e) => e.code === sport)?.allowedTeamSizes;
  if (!sizes?.length) return [...DISPUTE_OPTIONS];
  return sizes.map((n) => DISPUTE_BY_SIZE[n]).filter((d): d is CategoryDispute => d != null);
}

/** Troca de esporte: categoria com tipo que o novo esporte não aceita vira dupla (ou o 1º
 *  tipo aceito); "Livre" só existe em equipe. Tipo aceito fica como está, e categoria travada
 *  (`lockedIds` — já publicada, com inscrições no tipo dela) nunca muda. Rei/Rainha da Praia é
 *  sempre individual, mesmo no vôlei de praia, que não oferece individual nos outros formatos. */
export function withSportDisputes(
  categories: readonly TournamentCategoryDraft[],
  sport: TournamentSport,
  lockedIds: ReadonlySet<string> = new Set(),
): TournamentCategoryDraft[] {
  const allowed = disputeOptionsForSport(sport);
  return categories.map((c) => {
    if (lockedIds.has(c.id) || c.bracketSystem === 'kingOfBeach' || allowed.includes(c.dispute)) return c;
    const dispute = allowed.includes('dupla') ? 'dupla' : allowed[0]!;
    return normalizeCategoryComposition({ ...c, dispute, genderFree: isTeamDispute(dispute) ? c.genderFree : false });
  });
}

/** Passo das vagas no stepper: dupla anda de 2 em 2 (histórico); individual e equipe, de 1 em 1. */
export function disputeSpotsStep(dispute: CategoryDispute): number {
  return dispute === 'dupla' || dispute === 'team' ? 2 : 1;
}

/** Categoria de equipe nomeada (trio+) — dupla segue o fluxo clássico. */
export function isTeamDispute(dispute: CategoryDispute): boolean {
  return DISPUTE_TEAM_SIZE[dispute] >= 3;
}

export function categoryTeamSize(category: TournamentCategoryDraft): number {
  return DISPUTE_TEAM_SIZE[category.dispute] ?? 2;
}

/** Unidade das vagas ("16 duplas" / "8 equipes"). */
export function categoryUnitLabel(category: TournamentCategoryDraft): string {
  if (category.dispute === 'individual') return 'atletas';
  return isTeamDispute(category.dispute) ? 'equipes' : 'duplas';
}

export function categoryUnitSingular(category: TournamentCategoryDraft): string {
  if (category.dispute === 'individual') return 'atleta';
  return isTeamDispute(category.dispute) ? 'equipe' : 'dupla';
}

/** Composição exata gravada no doc, ou `null` (dupla ou equipe livre). */
export function categoryGenderComposition(category: TournamentCategoryDraft): { men: number; women: number } | null {
  if (!isTeamDispute(category.dispute) || category.genderFree) return null;
  const size = categoryTeamSize(category);
  if (category.gender === 'male') return { men: size, women: 0 };
  if (category.gender === 'female') return { men: 0, women: size };
  return { men: category.menCount, women: category.womenCount };
}

/** "2H + 2M" — rótulo curto da composição mista. */
export function genderCompositionShort(category: TournamentCategoryDraft): string | null {
  const comp = categoryGenderComposition(category);
  if (!comp || comp.men === 0 || comp.women === 0) return null;
  return `${comp.men}H + ${comp.women}M`;
}

/** Rebalanceia a composição ao trocar disputa/gênero: soma sempre = tamanho, misto com ≥1 de cada. */
export function normalizeCategoryComposition(category: TournamentCategoryDraft): TournamentCategoryDraft {
  if (!isTeamDispute(category.dispute)) return category;
  const size = categoryTeamSize(category);
  if (category.gender === 'male' && !category.genderFree) return { ...category, menCount: size, womenCount: 0 };
  if (category.gender === 'female' && !category.genderFree) return { ...category, menCount: 0, womenCount: size };
  const men = Math.min(Math.max(category.menCount, 1), size - 1);
  return { ...category, menCount: men, womenCount: size - men };
}

/** Misto exato precisa de ≥1 homem e ≥1 mulher somando o tamanho da equipe. */
export function categoryCompositionValid(category: TournamentCategoryDraft): boolean {
  if (!isTeamDispute(category.dispute) || category.genderFree || category.gender !== 'mixed') return true;
  return (
    category.menCount >= 1 &&
    category.womenCount >= 1 &&
    category.menCount + category.womenCount === categoryTeamSize(category)
  );
}

export const AGE_BAND_LABEL: Record<AgeBand, string> = {
  open: 'Livre',
  sub13: 'Sub-13',
  sub15: 'Sub-15',
  sub17: 'Sub-17',
  sub19: 'Sub-19',
  sub21: 'Sub-21',
  sub23: 'Sub-23',
  plus30: '+30',
  plus35: '+35',
  plus40: '+40',
  plus45: '+45',
  plus50: '+50',
  plus55: '+55',
  plus60: '+60',
};

export const SKILL_LEVEL_LABEL: Record<SkillLevel, string> = {
  beginner: 'Iniciante',
  intermediate: 'Intermediário',
  open: 'Open',
  iniciante1: 'Iniciante 1',
  iniciante2: 'Iniciante 2',
  intermediario1: 'Intermediário 1',
  intermediario2: 'Intermediário 2',
  avancado1: 'Avançado 1',
  avancado2: 'Avançado 2',
};

/** Escada única de 7 níveis (ordem crescente) para categorias novas de TODOS os
 *  esportes — também é a linha "Até o nível" do editor (spec 2026-09-30).
 *  Os membros legados de `SkillLevel` (`beginner`/`intermediate`) seguem no
 *  tipo só pra reabrir categorias antigas — o editor não os oferece mais. */
export const SKILL_LEVEL_LADDER: readonly SkillLevel[] = [
  'iniciante1', 'iniciante2', 'intermediario1', 'intermediario2', 'avancado1', 'avancado2', 'open',
];

export function skillLevelOptionsForSport(sport: TournamentSport): SkillLevel[] {
  return [...SKILL_LEVEL_LADDER];
}

export interface CategoryLevelPreset {
  label: string;
  min: SkillLevel;
  max: SkillLevel;
}

/** Faixas prontas de nível (spec emendada 18/08). "Open" é a faixa-ponte
 *  4–6 que fecha chave com topo pequeno; "Elite" é só o degrau Open (topo).
 *  "Livre" grava piso EXPLÍCITO iniciante1 — `minLevel` ausente no doc é
 *  marca de categoria LEGADA (regra antiga só-teto), nunca um preset. */
export const CATEGORY_LEVEL_PRESETS: readonly CategoryLevelPreset[] = [
  { label: 'Iniciante', min: 'iniciante1', max: 'iniciante2' },
  { label: 'Intermediário', min: 'intermediario1', max: 'intermediario2' },
  { label: 'Avançado', min: 'avancado1', max: 'avancado2' },
  { label: 'Open', min: 'avancado1', max: 'open' },
  { label: 'Elite', min: 'open', max: 'open' },
  { label: 'Livre', min: 'iniciante1', max: 'open' },
];

/** Chip que abre a escolha de teto "até um nível" (spec 2026-09-30). */
export const LEVEL_UP_TO_CHIP_LABEL = 'Até um nível';

/** Teto X de uma faixa "até X": piso Iniciante 1 e teto na escada de 7, fora dos
 *  presets. 0–1 e 0–6 devolvem `null` — são os presets Iniciante e Livre, mesma
 *  regra. O backend deriva o peso da mesma faixa (`presetFromRange` → "ate"). */
export function categoryUpToLevel(
  category: Pick<TournamentCategoryDraft, 'minSkillLevel' | 'skillLevel'>,
): SkillLevel | null {
  if (category.minSkillLevel !== 'iniciante1') return null;
  if (!SKILL_LEVEL_LADDER.includes(category.skillLevel)) return null;
  const isPreset = CATEGORY_LEVEL_PRESETS.some(
    (p) => p.min === category.minSkillLevel && p.max === category.skillLevel,
  );
  return isPreset ? null : category.skillLevel;
}

/** Dica sob a linha "Até o nível" — mesmo texto do app (`categoryLevelUpToHint`). */
export function upToLevelHint(level: SkillLevel): string {
  if (level === 'iniciante1') return 'Só atletas Iniciante 1. Quem está acima não se inscreve.';
  if (level === 'open') return 'Libera todos os níveis (mesma regra do Livre).';
  const base = `Libera de Iniciante 1 até ${SKILL_LEVEL_LABEL[level]}. Quem está acima não se inscreve.`;
  return level === 'iniciante2' ? `${base} Mesma regra do preset Iniciante.` : base;
}

// ── King of the Court ─────────────────────────────────────────────────────────
// Porta de `king_of_court_plan.dart`, que por sua vez espelha
// `functions/src/koc-bracket-builders.ts` — a FONTE DA VERDADE é o backend.
//
// A estimativa por VAGAS que o wizard mostra (antes de publicar, quando as
// inscritas de verdade ainda não existem) é `kocProposePhasePlan` +
// `kocPlanTotals`, de `./koc-phase-plan` — o mesmo algoritmo de plano de fases
// que a tela de gerar chave usa com o elenco real. As funções que faziam essa
// conta pela regra antiga (`kocSchedule`, `kocRoundsPerPhase` e as auxiliares
// de rodadas-por-chave) saíram daqui na Task 8, junto com o par de steppers do
// wizard que só elas alimentavam — sem consumidor, ficaram só como código morto
// atrás de `koc-rounds-per-bracket.spec.ts` (removido junto).

export const KOC_MIN_TEAMS_PER_ROUND = 3;
export const KOC_DEFAULT_TEAMS_PER_COURT = 4;
export const KOC_DEFAULT_QUALIFIERS_PER_ROUND = 2;
export const KOC_DEFAULT_ROUND_DURATION_SEC = 900;
export const KOC_MIN_ROUND_DURATION_SEC = 300;
export const KOC_MAX_ROUND_DURATION_SEC = 2400;
/** Abaixo disso a rodada fica rasa para uma classificatória (~12 rallies por dupla). */
export const KOC_SHALLOW_ROUND_DURATION_SEC = 600;

// ── Rei/Rainha da Praia ───────────────────────────────────────────────────────

/** Limites do servidor, tanto para o tamanho do grupo quanto para os classificados. */
export const KOB_MIN_GROUP_SIZE = 4;
export const KOB_MAX_GROUP_SIZE = 8;

/** Título da categoria. O formato não existe em categoria mista (ver `kobCategoryError`). */
export function kobTitle(gender: CategoryGender): string {
  return gender === 'female' ? 'Rainha da Praia' : 'Rei da Praia';
}

function isKobGroupSize(value: number): boolean {
  return Number.isInteger(value) && value >= KOB_MIN_GROUP_SIZE && value <= KOB_MAX_GROUP_SIZE;
}

/** Primeiro problema da config, ou `null`. */
export function kobConfigError(config: KobDraftConfig): string | null {
  const { groupCount, groupSize, qualifiers, pointsPerWin } = config;
  if (!Number.isInteger(groupCount) || groupCount < 1) return 'Informe ao menos 1 grupo.';
  if (!isKobGroupSize(groupSize)) return `Cada grupo precisa ter de ${KOB_MIN_GROUP_SIZE} a ${KOB_MAX_GROUP_SIZE} atletas.`;
  if (!Number.isInteger(pointsPerWin) || pointsPerWin < 1) return 'A vitória precisa valer ao menos 1 ponto.';
  if (qualifiers === 0) {
    return groupCount === 1 ? null : 'Só dá para ficar sem segunda fase com um grupo.';
  }
  if (!isKobGroupSize(qualifiers)) return `A segunda fase precisa ter de ${KOB_MIN_GROUP_SIZE} a ${KOB_MAX_GROUP_SIZE} classificados.`;
  if (qualifiers >= groupCount * groupSize) return 'O número de classificados precisa ser menor que o total de vagas.';
  return null;
}

/** Primeiro problema de uma categoria de Rei/Rainha da Praia, ou `null` (outro formato também). */
function kobCategoryError(category: TournamentCategoryDraft): string | null {
  if (category.bracketSystem !== 'kingOfBeach') return null;
  if (category.gender === 'mixed') return 'Rei/Rainha da Praia precisa ser uma categoria masculina ou feminina.';
  if (category.dispute !== 'individual') return 'Rei/Rainha da Praia precisa ter inscrição individual.';
  return kobConfigError(category.kob);
}

/** Troca o formato da categoria. Rei/Rainha da Praia só existe com inscrição individual. */
export function withBracketSystem(category: TournamentCategoryDraft, system: TournamentBracketSystem): TournamentCategoryDraft {
  if (system !== 'kingOfBeach') return { ...category, bracketSystem: system };
  return { ...category, bracketSystem: system, dispute: 'individual', genderFree: false };
}

export const BRACKET_FORMAT_FIRESTORE: Record<TournamentBracketSystem, string> = {
  groupsThenKnockout: 'groups_knockout',
  singleElimination: 'single_elimination',
  roundRobin: 'round_robin',
  groupsWithRepechage: 'groups_repechage',
  doubleElimination: 'double_elimination',
  kingOfCourt: 'king_of_court',
  kingOfBeach: 'king_of_beach',
};

export function bracketSystemFromRaw(raw: string): TournamentBracketSystem | null {
  const trimmed = raw.trim();
  if (!trimmed) return null;
  const byName: Record<string, TournamentBracketSystem> = {
    groupsThenKnockout: 'groupsThenKnockout',
    singleElimination: 'singleElimination',
    roundRobin: 'roundRobin',
    groupsWithRepechage: 'groupsWithRepechage',
    doubleElimination: 'doubleElimination',
    kingOfCourt: 'kingOfCourt',
    kingOfBeach: 'kingOfBeach',
    groups_knockout: 'groupsThenKnockout',
    groups_then_knockout: 'groupsThenKnockout',
    single_elimination: 'singleElimination',
    round_robin: 'roundRobin',
    groups_repechage: 'groupsWithRepechage',
    groups_with_repechage: 'groupsWithRepechage',
    double_elimination: 'doubleElimination',
    king_of_court: 'kingOfCourt',
    kotc: 'kingOfCourt',
    king_of_beach: 'kingOfBeach',
  };
  const exact = byName[trimmed] ?? byName[trimmed.toLowerCase()];
  if (exact) return exact;
  const n = trimmed.toLowerCase();
  if (n.includes('pool') && (n.includes('se') || n.includes('mata') || n.includes('elim'))) return 'groupsThenKnockout';
  if (n.includes('grupos') && n.includes('mata')) return 'groupsThenKnockout';
  if (n.includes('dupla') && n.includes('elim')) return 'doubleElimination';
  return null;
}

export function suggestCategoryName(category: TournamentCategoryDraft): string {
  if (category.bracketSystem === 'kingOfBeach') return kobTitle(category.gender);
  const parts: string[] = [];
  if (isTeamDispute(category.dispute)) {
    parts.push(DISPUTE_LABEL[category.dispute]);
    parts.push(category.genderFree ? 'Livre' : GENDER_LABEL[category.gender]);
  } else {
    parts.push(GENDER_LABEL[category.gender]);
  }
  if (category.ageBand !== 'open') parts.push(AGE_BAND_LABEL[category.ageBand]);
  const upTo = categoryUpToLevel(category);
  if (upTo) {
    // Faixa "até X": sem o "até" o nome ficaria igual ao de uma categoria só daquele nível.
    parts.push(`até ${SKILL_LEVEL_LABEL[upTo]}`);
  } else if (category.minSkillLevel != null && category.minSkillLevel === category.skillLevel) {
    // Faixa de um único degrau (preset "Elite": min = max) — rótulo simples, sem "mín.".
    parts.push(SKILL_LEVEL_LABEL[category.skillLevel]);
  } else {
    if (category.skillLevel !== 'open') parts.push(SKILL_LEVEL_LABEL[category.skillLevel]);
    // Piso rank 0 (iniciante1) é o preset "Livre" — piso padrão, sem ruído no nome.
    if (category.minSkillLevel && category.minSkillLevel !== 'iniciante1') {
      parts.push(`mín. ${SKILL_LEVEL_LABEL[category.minSkillLevel]}`);
    }
  }
  return parts.join(' ').trim();
}

export function categoryTags(category: TournamentCategoryDraft): string[] {
  const genderTag = isTeamDispute(category.dispute) && category.genderFree
    ? 'Livre'
    : (genderCompositionShort(category) ?? GENDER_SHORT[category.gender]);
  const tags = [genderTag, DISPUTE_LABEL[category.dispute]];
  if (category.ageBand !== 'open') tags.push(AGE_BAND_LABEL[category.ageBand]);
  const upTo = categoryUpToLevel(category);
  if (upTo) {
    // Faixa "até X": sem o "até" a tag ficaria igual à de uma categoria só daquele nível.
    tags.push(`até ${SKILL_LEVEL_LABEL[upTo]}`);
  } else if (category.minSkillLevel != null && category.minSkillLevel === category.skillLevel) {
    // Faixa de um único degrau (preset "Elite": min = max) — rótulo simples, sem "mín.".
    tags.push(SKILL_LEVEL_LABEL[category.skillLevel]);
  } else {
    if (category.skillLevel !== 'open') tags.push(SKILL_LEVEL_LABEL[category.skillLevel]);
    // Piso rank 0 (iniciante1) é o preset "Livre" — piso padrão, sem ruído na tag.
    if (category.minSkillLevel && category.minSkillLevel !== 'iniciante1') {
      tags.push(`mín. ${SKILL_LEVEL_LABEL[category.minSkillLevel]}`);
    }
  }
  return tags;
}

export function totalSpots(draft: TournamentCreateDraft): number {
  return draft.categories.reduce((sum, c) => sum + c.spots + (c.qualify?.capacity ?? 0), 0);
}

export function totalPrizeCents(draft: TournamentCreateDraft): number {
  return draft.categories.reduce((sum, c) => sum + c.prizes.reduce((p, x) => p + x.valueCents, 0), 0);
}

/** 50% / 31,25% / resto — mesma distribuição default do app. */
export function defaultCategoryPrizes(totalCents: number): CategoryPrizeDraft[] {
  if (totalCents <= 0) return [];
  const first = Math.round(totalCents * 0.5);
  const second = Math.round(totalCents * 0.3125);
  const third = totalCents - first - second;
  return [
    { position: '1', valueCents: first, label: 'Campeão' },
    { position: '2', valueCents: second, label: 'Vice-campeão' },
    { position: '3', valueCents: third, label: 'Terceiro lugar' },
  ];
}

// ── Validação por passo (espelha `canContinueFromStep`) ───────────────────────

export function organizerPixComplete(draft: TournamentCreateDraft): boolean {
  if (draft.paymentMode !== 'directWithOrganizer') return true;
  return draft.organizerPixKey.trim().length > 0 && draft.organizerPixRecipientName.trim().length > 0;
}

export function registrationWindowError(draft: TournamentCreateDraft): string | null {
  const opens = draft.registrationOpensAt;
  const closes = draft.registrationClosesAt;
  if (!opens || !closes) return null;
  if (closes < opens) return 'O fechamento das inscrições não pode ser antes da abertura.';
  const start = draft.startAt;
  if (!start) return null;
  // `startAt` é só data (meia-noite): comparar com ele recusava fechar em qualquer hora do próprio
  // dia. O limite é o 1º jogo quando ele cai no dia do início; senão, o fim desse dia.
  const first = draft.firstMatchAt;
  if (first && sameCalendarDay(first, start)) {
    if (closes > first) return `As inscrições não podem fechar depois do 1º jogo (${hhmm(first)}).`;
    return null;
  }
  const endOfStartDay = new Date(start.getFullYear(), start.getMonth(), start.getDate(), 23, 59, 59, 999);
  if (closes > endOfStartDay) return 'As inscrições não podem fechar depois do início do torneio.';
  return null;
}

/** Janela em que o início de uma categoria pode cair: do começo do dia de `startAt` ao fim do
 *  dia de `endAt` (os dois são só data, gravados à meia-noite). `null` enquanto o período do
 *  torneio não está completo. */
export function categoryStartWindow(draft: TournamentCreateDraft): { min: Date; max: Date } | null {
  const start = draft.startAt;
  const end = draft.endAt;
  if (!start || !end) return null;
  return {
    min: new Date(start.getFullYear(), start.getMonth(), start.getDate(), 0, 0, 0, 0),
    max: new Date(end.getFullYear(), end.getMonth(), end.getDate(), 23, 59, 59, 999),
  };
}

/** Início da categoria fora do período do torneio. Sem início definido não há erro (campo
 *  opcional); sem período completo também não — o passo "Local e data" já cobra isso. */
export function categoryStartError(category: TournamentCategoryDraft, draft: TournamentCreateDraft): string | null {
  const startsAt = category.startsAt;
  if (!startsAt) return null;
  const window = categoryStartWindow(draft);
  if (!window) return null;
  if (startsAt < window.min || startsAt > window.max) {
    return `O início da categoria precisa estar entre ${dayMonth(window.min)} e ${dayMonth(window.max)}, dentro do período do torneio.`;
  }
  return null;
}

/** Início do qualify fora do período do torneio (mesma janela da categoria). */
export function qualifyStartError(qualify: CategoryQualifyDraft | null, draft: TournamentCreateDraft): string | null {
  const startsAt = qualify?.startsAt;
  if (!startsAt) return null;
  const window = categoryStartWindow(draft);
  if (!window) return null;
  if (startsAt < window.min || startsAt > window.max) {
    return `O início do qualify precisa estar entre ${dayMonth(window.min)} e ${dayMonth(window.max)}, dentro do período do torneio.`;
  }
  return null;
}

function dayMonth(d: Date): string {
  return `${String(d.getDate()).padStart(2, '0')}/${String(d.getMonth() + 1).padStart(2, '0')}`;
}

function sameCalendarDay(a: Date, b: Date): boolean {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

function hhmm(d: Date): string {
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

export type TournamentCreateStep = 'identity' | 'location' | 'categories' | 'registration' | 'rules' | 'review';

export const TOURNAMENT_CREATE_STEPS: readonly TournamentCreateStep[] = ['identity', 'location', 'categories', 'registration', 'rules', 'review'];

export function canContinueFromStep(draft: TournamentCreateDraft, step: TournamentCreateStep): boolean {
  switch (step) {
    case 'identity':
      return draft.name.trim().length > 0;
    case 'location':
      return (
        draft.locationName.trim().length > 0 &&
        draft.city.trim().length > 0 &&
        draft.startAt != null &&
        draft.endAt != null &&
        draft.endAt >= draft.startAt &&
        draft.courtsCount > 0
      );
    case 'categories':
      return (
        draft.categories.length > 0 &&
        draft.categories.every(categoryCompositionValid) &&
        draft.categories.every((c) => categoryStartError(c, draft) == null && qualifyStartError(c.qualify, draft) == null)
      );
    case 'registration':
      return draft.registrationOpensAt != null && draft.registrationClosesAt != null && registrationWindowError(draft) == null && organizerPixComplete(draft);
    case 'rules':
      return !draft.cashPrizesEnabled || draft.categories.every((c) => c.prizes.length > 0);
    case 'review':
      return isValidForPublish(draft);
  }
}

export function publishBlockReasonForUnsupportedBrackets(draft: TournamentCreateDraft): string {
  const removalError = qualifyRemovalError(draft);
  if (removalError) return removalError;
  for (const category of draft.categories) {
    const label = category.name.trim() || 'sem nome';
    if (!SUPPORTED_BRACKET_SYSTEMS.includes(category.bracketSystem)) {
      return `A categoria "${label}" usa ${BRACKET_SYSTEM_LABEL[category.bracketSystem]}, ainda não suportado.`;
    }
    if (category.bracketSystem === 'kingOfCourt' && draft.sport !== 'beachVolleyball') {
      return `A categoria "${label}" usa King of the Court, que por enquanto é só para vôlei de praia.`;
    }
    if (category.bracketSystem === 'kingOfBeach' && draft.sport !== 'beachVolleyball') {
      return `A categoria "${label}" usa Rei/Rainha da Praia, que por enquanto é só para vôlei de praia.`;
    }
    const kobError = kobCategoryError(category);
    if (kobError) return `Categoria "${label}": ${kobError}`;
    const qualifyError = qualifyDraftError(category);
    if (qualifyError) return `Categoria "${label}": ${qualifyError}`;
  }
  return '';
}

export function isValidForPublish(draft: TournamentCreateDraft): boolean {
  for (const step of TOURNAMENT_CREATE_STEPS) {
    if (step === 'review') continue;
    if (!canContinueFromStep(draft, step)) return false;
  }
  return publishBlockReasonForUnsupportedBrackets(draft) === '';
}

// ── Quadras (espelha `MatchOpsLogic.defaultCourtsFromCount`) ──────────────────

export interface TournamentCourt {
  id: string;
  name: string;
  order: number;
}

export function defaultCourtsFromCount(count: number): TournamentCourt[] {
  const n = Math.max(count, 1);
  return Array.from({ length: n }, (_, i) => ({ id: `Q${i + 1}`, name: `Quadra ${i + 1}`, order: i + 1 }));
}

// ── Placar da categoria (spec multiesporte, fase 2d2a) ────────────────────────

/** `bestOf` numérico do perfil — o mesmo mapeamento do servidor (`matchBestOfFromCategory`):
 *  set único = 1; MD3 e MD5 = 3 (MD5 ainda não é operável na mesa). */
export function profileBestOf(bestOf: TournamentBestOf): 1 | 3 {
  return bestOf === 'singleSet' ? 1 : 3;
}

/** Esporte que decide o placar da categoria: o do tipo, ou `null` quando o torneio está num
 *  esporte que esta versão não conhece (`sportRaw`) — aí não se sugere nem se mostra placar, e o
 *  servidor usa o padrão do esporte real. */
export function scoringSportOf(d: { sport: TournamentSport; sportRaw?: string | null }): TournamentSport | null {
  return d.sportRaw ? null : d.sport;
}

/** O tempo técnico automático do 21º ponto é regra do vôlei de praia: só ele oferece a opção. */
export function autoTechnicalTimeoutAvailable(d: { sport: TournamentSport; sportRaw?: string | null }): boolean {
  return scoringSportOf(d) === 'beachVolleyball';
}

/** Perfil sugerido para uma categoria NOVA do esporte: o padrão do catálogo (21/15 vôlei de
 *  praia, 25/15 quadra, 18/15 futevôlei, games de beach tennis) com o `bestOf` da categoria. */
export function suggestedScoringProfile(sport: TournamentSport, bestOf: TournamentBestOf): Record<string, unknown> {
  const base = SPORT_CATALOG.find((e) => e.code === sport)?.scoringProfile ?? legacyScoringProfile(3);
  return { ...base, bestOf: profileBestOf(bestOf) };
}

/** O placar que a categoria vai carimbar: o perfil explícito ou, sem ele, o que o servidor usa —
 *  regra histórica nos esportes de pontos, padrão do catálogo em games. */
export function categoryScoringView(category: TournamentCategoryDraft, sport: TournamentSport): ScoringProfile {
  const explicit = scoringProfileFromRaw(category.scoringProfile);
  if (explicit) return { ...explicit, bestOf: profileBestOf(category.bestOf) };
  const catalog = scoringProfileFromRaw(SPORT_CATALOG.find((e) => e.code === sport)?.scoringProfile);
  const base = catalog?.kind === 'sets_games' ? catalog : legacyScoringProfile(3);
  return { ...base, bestOf: profileBestOf(category.bestOf) };
}

export interface CategoryScoringPatch {
  setTarget?: number;
  decidingSetTarget?: number;
  noAd?: boolean;
  decidingSet?: 'full' | 'super_tiebreak';
}

/** Edição do placar: parte do que a categoria carimba hoje e grava o perfil explícito. Campo de
 *  outro tipo é ignorado (pontos não tem `noAd`; games não tem alvo de set). */
export function patchCategoryScoring(
  category: TournamentCategoryDraft,
  sport: TournamentSport,
  patch: CategoryScoringPatch,
): TournamentCategoryDraft {
  const current = categoryScoringView(category, sport);
  const next =
    current.kind === 'sets_points'
      ? {
          ...current,
          ...(patch.setTarget != null ? { setTarget: patch.setTarget } : {}),
          ...(patch.decidingSetTarget != null ? { decidingSetTarget: patch.decidingSetTarget } : {}),
        }
      : {
          ...current,
          ...(patch.noAd != null ? { noAd: patch.noAd } : {}),
          ...(patch.decidingSet != null ? { decidingSet: patch.decidingSet } : {}),
        };
  return { ...category, scoringProfile: { ...next } as Record<string, unknown> };
}

/** Troca de esporte: categoria cujo perfil explícito é de OUTRO tipo (pontos × games) ganha a
 *  sugestão do novo esporte; do mesmo tipo, o placar editado fica (clicar de novo no esporte ou
 *  trocar praia ↔ quadra não apaga nada); sem perfil continua sem. Perfil igual à sugestão de
 *  `previousSport` não foi editado — vira a sugestão do novo esporte (beach tennis → tênis não
 *  pode levar no-ad e super tie-break calado). */
export function withSportScoring(
  categories: readonly TournamentCategoryDraft[],
  sport: TournamentSport,
  previousSport?: TournamentSport,
): TournamentCategoryDraft[] {
  return categories.map((c) => {
    if (!c.scoringProfile) return c;
    const suggested = suggestedScoringProfile(sport, c.bestOf);
    const untouched = previousSport != null && sameFlatRecord(c.scoringProfile, suggestedScoringProfile(previousSport, c.bestOf));
    return c.scoringProfile['kind'] === suggested['kind'] && !untouched ? c : { ...c, scoringProfile: suggested };
  });
}

/** Perfil de placar é plano (só primitivos): igualdade campo a campo. */
function sameFlatRecord(a: Record<string, unknown>, b: Record<string, unknown>): boolean {
  const keys = Object.keys(a);
  return keys.length === Object.keys(b).length && keys.every((k) => a[k] === b[k]);
}

