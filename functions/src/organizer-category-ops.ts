import {onCall, HttpsError} from "firebase-functions/v2/https";
import {
  getFirestore,
  FieldValue,
  Timestamp,
  type Firestore,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {deliverNotificationToUser} from "./notification-delivery";
import {MatchStatus, isMatchCompleted, isMatchInProgress} from "./match-status";
import {categoryScoringProfile} from "./match-scoring";
import type {ScoringProfile} from "./sports/scoring";
import {
  buildDoubleEliminationMatches,
  buildGroupsKnockoutMatches,
  buildRoundRobinMatches,
  buildSingleEliminationMatches,
  extraQualifiersIssue,
  overallCompatQualifiersPerGroup,
  overallQualifiersIssue,
  type MatchDraft,
} from "./category-bracket-builders";
import {
  KOC_DEFAULT_ROUND_DURATION_SEC,
  KOC_MIN_TEAMS_PER_ROUND,
  KOC_DEFAULT_TEAMS_PER_COURT,
  KOC_LEGACY_MAX_TEAMS_PER_ROUND,
  KocBracketError,
  buildKingOfCourtRounds,
  kocClampMaxPerRound,
  kocQualifierDescription,
  kocResolvePlan,
  type KocConfig,
  type KocPhaseSpec,
  type KocRoundDraft,
} from "./koc-bracket-builders";
import {
  KOB_BRACKET_FORMAT,
  KOB_MIN_GROUP,
  KobBracketError,
  buildKobCategoryDocs,
  type KobCategoryDocs,
} from "./king-of-beach-builder";
import {isValidKobConfig} from "./king-of-beach-category-guard";
import {kobStageFieldsFrom, type KobConfig} from "./king-of-beach-config";
import {loadKobAthleteNames} from "./king-of-beach-names";
import {
  BRACKET_DEFINITIONS,
  SUPPORTED_DE_TEAM_COUNTS,
  describeTeamCounts,
} from "./bracket-definitions/bracket-definitions";
import {assertCanManageTournament} from "./tournament-acl";
import {
  ORGANIZER_DIRECT_PAYMENT_METHOD,
  organizerDirectConfirmPaidAmount,
} from "./organizer-category-ops-payments";
import {
  PAYMENT_REVERT_BLOCK_MESSAGE,
  PAYMENT_SNAPSHOT_FIELD,
  buildPaymentRevertNotificationBody,
  buildPaymentRevertPlan,
  shouldRestoreHoldAfterRevert,
  paymentRevertBlock,
  paymentSnapshotOf,
  shouldCapturePaymentSnapshot,
} from "./organizer-payment-revert";
import {
  findCategory,
  loadTournamentData,
  resolveCategoryEntryFee,
  resolveCategoryLabel,
  resolveCategoryMatchKeys,
} from "./tournament-registration-guards";
import {expireSpotPassesForCategory} from "./tournament-spot-pass";
import {
  QUALIFY_BRACKET_FORMAT,
  isQualifyCategory,
  qualifyLinkOfQualifier,
  qualifyLinkRegenerationPatch,
} from "./qualify-link";
import {
  PROMOTED_PAYMENT_REVERT_MESSAGE,
  QUALIFY_PROMOTED_REASON,
  isPromotedRegistration,
  promotedRemovalTournamentPatch,
} from "./qualify-registration-rules";
import {qualifyGenerationBlock} from "./qualify-guards";
import {buildQualifyKnockoutMatches} from "./qualify-bracket-builder";
import {syncQualifyPromotion} from "./qualify-promotion";
import {
  canCancelTournament,
  countPaidRegistrations,
  paidTeamIdsForCancellation,
} from "./tournament-cancellation";
import {
  registrationAthleteUids,
  sharePaidUidsFromRegistration,
} from "./tournament-registration-pix-helpers";
import {registrationTeamSize} from "./tournament-team-category";
import {markTeamRegistrationPaid} from "./tournament-team-roster";
import {asaasArenaSecrets} from "./asaas-client";
import {
  PIX_CANCELLED_ORGANIZER_CONFIRMED,
  cancelOpenPixChargesOrThrow,
  cancelOpenPixPendingCharges,
} from "./tournament-registration-pix-cancel";
import {
  SHARE_REVERT_BLOCK_MESSAGE,
  bulkConfirmBlockedByPartialShare,
  planOrganizerShareConfirmation,
  shareRevertBlock,
} from "./organizer-payment-share";
import {
  buildRemovalNotificationBody,
  parseRemovalDescription,
} from "./organizer-removal-description";
import {
  buildRegistrationCancellationAudit,
  teamDeletionBlockReason,
} from "./tournament-registration-cancellation";
import {teamAppearsInAnyMatch} from "./tournament-team-matches";
import {organizerContactFromUser} from "./tournament-contacts";
import {notifyBracketPublishedAthletes} from "./organizer-category-ops-bracket-notify";
import {openCategoryVoting} from "./tournament-voting-ops";
import {artifactsInscriptionsPath, artifactsMatchesPath, artifactsTeamsPath, getFirebaseProjectId} from "./firebase-paths";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {refreshRegistrationHold} from "./tournament-registration-hold-ops";
import {REGISTRATION_HOLD_REVERT_GRACE_MINUTES} from
  "./tournament-registration-hold";
import {registrationHoldClearedFields} from
  "./tournament-registration-hold-ops";
import {tournamentSportToLevelSportCode} from "./category-level-eligibility";
import {tournamentRegistrationPaymentPath} from "./organizer-create-registration-core";
import {
  fieldStrengthDocId,
  fieldStrengthPath,
  fieldStrengthStampPayload,
  measureCategoryFieldStrength,
  paidTeamsWithParticipants,
  shouldStampFieldStrength,
} from "./category-field-strength-store";





function normalizePhoneForWhatsApp(phone: string): string {
  const digits = phone.replace(/\D/g, "");
  if (digits.startsWith("55")) return digits;
  if (digits.length >= 10) return `55${digits}`;
  return digits;
}

/**
 * Documento da partida gerada pela chave (sem os timestamps, que são do
 * servidor). Extraído para ficar testável: `bestOf` só chega na mesa, no telão
 * e no app porque é gravado AQUI, na criação.
 */
export function bracketMatchDoc(
  draft: MatchDraft,
  meta: {
    tournamentId: string;
    categoryId: string;
    bestOf: number;
    scoringProfile: ScoringProfile;
    /** Categoria com "mata-mata em MD3": só as partidas fora da fase de grupos sobem para 3 sets. */
    knockoutBestOf3?: boolean;
    /** Partida do qualify: o resto do sistema a distingue da chave principal por este campo. */
    qualify?: boolean;
  },
): Record<string, unknown> {
  const knockoutMd3 = meta.knockoutBestOf3 === true && !draft.isGroupMatch && meta.bestOf < 3;
  const bestOf = knockoutMd3 ? 3 : meta.bestOf;
  const scoringProfile = knockoutMd3 ? {...meta.scoringProfile, bestOf: 3} as ScoringProfile : meta.scoringProfile;
  return {
    tournamentId: meta.tournamentId,
    categoryId: meta.categoryId,
    round: draft.round,
    matchType: draft.matchType,
    poolId: draft.poolId,
    teamAId: draft.teamAId,
    teamBId: draft.teamBId,
    status: MatchStatus.scheduled,
    bestOf,
    scoringProfile,
    resultA: "",
    resultB: "",
    isGroupMatch: draft.isGroupMatch,
    matchNumber: draft.matchNumber,
    ...(meta.qualify ? {qualify: true} : {}),
    ...(draft.winnerAdvance ? {winnerAdvance: draft.winnerAdvance} : {}),
    ...(draft.loserAdvance ? {loserAdvance: draft.loserAdvance} : {}),
    ...(draft.teamAQualifier ? {teamAQualifier: draft.teamAQualifier} : {}),
    ...(draft.teamBQualifier ? {teamBQualifier: draft.teamBQualifier} : {}),
    ...(draft.teamADescription ? {teamADescription: draft.teamADescription} : {}),
    ...(draft.teamBDescription ? {teamBDescription: draft.teamBDescription} : {}),
  };
}

/**
 * Plano vindo do Firestore ou do payload, saneado.
 *
 * Devolve `undefined` no menor sinal de sujeira: sem plano o gerador cai nas
 * regras antigas, que funcionam. Com plano meio lido, ele geraria uma chave que
 * ninguém pediu.
 */
export function parseKocPhases(raw: unknown): KocPhaseSpec[] | undefined {
  if (!Array.isArray(raw) || raw.length === 0) return undefined;
  const out: KocPhaseSpec[] = [];
  for (const item of raw) {
    if (item == null || typeof item !== "object") return undefined;
    const row = item as Record<string, unknown>;
    const sizes = Array.isArray(row.bracketSizes) ?
      row.bracketSizes.map((n) => Math.floor(Number(n))) :
      null;
    if (!sizes || sizes.length === 0 || sizes.some((n) => !Number.isFinite(n) || n < 1)) {
      return undefined;
    }
    const rounds = Math.floor(Number(row.roundsPerBracket));
    const qualifiers = Math.floor(Number(row.qualifiersPerRound));
    const duration = Math.round(Number(row.durationSec));
    if (!Number.isFinite(rounds) || rounds < 1) return undefined;
    if (!Number.isFinite(qualifiers) || qualifiers < 0) return undefined;
    if (!Number.isFinite(duration) || duration <= 0) return undefined;
    out.push({
      bracketSizes: sizes,
      roundsPerBracket: rounds,
      qualifiersPerRound: qualifiers,
      durationSec: duration,
    });
  }
  return out;
}

/** Os três números da forma VELHA, como a rodada os carimba. */
export interface KocLegacyRoundFields {
  teamsPerCourt: number;
  roundsPerBracket: number;
  qualifiersPerRound: number;
}

/**
 * Traduz UMA fase do plano para os três números que o mundo antigo lê.
 *
 * O app da loja, o overlay e o painel de LED leem
 * `teamsPerCourt`/`roundsPerBracket`/`qualifiersPerRound` e não conhecem
 * `phases`. Sem esta tradução eles mostrariam a config da CATEGORIA, que a
 * partir da fase 2 já não é a que está na quadra.
 *
 * `spec` ausente (rodada de um plano mais curto que o doc, ou doc antigo) volta
 * para a config da categoria: é o melhor palpite que existe, e era o
 * comportamento de antes do plano.
 *
 * Extraída de `kocRoundDoc` — era um trecho inline no meio da montagem do doc,
 * sem teste próprio, e carrega a regra mais fácil de perder da tradução: na
 * FINAL, `qualifiersPerRound` do plano é 0 de propósito (ninguém classifica, a
 * tabela é o pódio), mas gravar 0 aqui APAGA a tabela no app que já está na
 * loja. O número honesto ali é o elenco inteiro da rodada.
 */
export function kocLegacyRoundFields(
  draft: Pick<KocRoundDraft, "size">,
  spec: KocPhaseSpec | undefined,
  config: KocConfig,
): KocLegacyRoundFields {
  if (!spec) {
    return {
      teamsPerCourt: config.teamsPerCourt,
      roundsPerBracket: config.roundsPerBracket ?? 1,
      qualifiersPerRound: config.qualifiersPerRound,
    };
  }
  return {
    // A chave mais cheia da fase: é o que "duplas por quadra" significa para
    // quem lê a forma velha.
    teamsPerCourt: Math.max(...spec.bracketSizes),
    roundsPerBracket: spec.roundsPerBracket,
    qualifiersPerRound: spec.qualifiersPerRound > 0 ? spec.qualifiersPerRound : draft.size,
  };
}

/**
 * Documento da RODADA King of the Court.
 *
 * Mora na mesma coleção `matches` das partidas de duelo — é o que lhe dá agenda,
 * quadra e status de graça — mas com `teamAId`/`teamBId` VAZIOS de propósito: a
 * rodada tem elenco (`kocTeamIds`), não dois lados. Quem lê os dois lados sai
 * antes por `isDuelMatch` (fase 0).
 *
 * Sem `bestOf`: a rodada não tem sets, tem cronômetro.
 */
export function kocRoundDoc(
  draft: KocRoundDraft,
  meta: {
    tournamentId: string;
    categoryId: string;
    config: KocConfig;
    plan: KocPhaseSpec[];
  },
): Record<string, unknown> {
  const qualifiers = draft.qualifiers.map((slot) => ({
    fromMatchNumber: slot.fromMatchNumber,
    fromRoundLabel: slot.fromRoundLabel,
    place: slot.place,
    description: kocQualifierDescription(slot),
  }));
  // Números DESTA fase na forma velha — ver `kocLegacyRoundFields`.
  const legacy = kocLegacyRoundFields(draft, meta.plan[draft.phase - 1], meta.config);
  return {
    tournamentId: meta.tournamentId,
    categoryId: meta.categoryId,
    round: draft.phase,
    kocPhase: draft.phase,
    matchType: draft.matchType,
    poolId: draft.poolId,
    teamAId: "",
    teamBId: "",
    status: MatchStatus.scheduled,
    resultA: "",
    resultB: "",
    isGroupMatch: false,
    matchNumber: draft.matchNumber,
    kocRoundLabel: draft.roundLabel,
    kocBatteryLabel: draft.batteryLabel,
    kocTeamIds: draft.teamIds,
    kocSize: draft.size,
    // Snapshot: o relógio da rodada lê DAQUI, nunca da categoria. Mexer na
    // duração padrão depois não pode alterar rodada já gerada nem em jogo.
    kocConfig: {
      roundEndMode: "time",
      durationSec: draft.durationSec,
      // Forma nova: o plano inteiro, congelado. Mexer no plano da categoria
      // depois não altera chave já publicada.
      phases: meta.plan,
      maxTeamsPerRound: meta.config.maxTeamsPerRound ?? KOC_LEGACY_MAX_TEAMS_PER_ROUND,
      // Forma velha, para quem ainda não conhece `phases`.
      teamsPerCourt: legacy.teamsPerCourt,
      roundsPerBracket: legacy.roundsPerBracket,
      qualifiersPerRound: legacy.qualifiersPerRound,
      // A config da CATEGORIA como estava na geração — de onde o plano saiu.
      // Não confundir com os três campos acima, que são os desta FASE e mudam
      // de rodada para rodada: 6 duplas em quadras de 4 congelam
      // `teamsPerCourt: 3` sem ninguém ter mexido em nada.
      //
      // É o que faltava para o portal detectar que o organizador mexeu na
      // config depois de publicar. Com o plano sozinho ele só conseguia
      // comparar quando a categoria TAMBÉM guardava um — e quem gera pelo app
      // ou pelo publish do sorteio nunca grava plano na categoria, então
      // aquela comparação ficava calada justamente nos dois caminhos mais
      // comuns. Re-derivar a regra do backend aqui no cliente seria o
      // espelhamento que já nos custou um bug.
      source: {
        teamsPerCourt: meta.config.teamsPerCourt,
        roundsPerBracket: meta.config.roundsPerBracket ?? 1,
        qualifiersPerRound: meta.config.qualifiersPerRound,
        hasPlan: (meta.config.phases?.length ?? 0) > 0,
      },
      crownScores: false,
    },
    ...(qualifiers.length > 0 ? {kocQualifiers: qualifiers} : {}),
  };
}

/**
 * Config KOTC da categoria: o que o organizador escolheu no wizard, saneado.
 *
 * Valor inválido NÃO derruba a publicação — cai no padrão do formato. A trava
 * real é o gerador, que recusa o que não fecha (campo pequeno demais, fase que
 * não reduz).
 */
export function resolveKocConfig(
  bracketConfig: Record<string, unknown> | undefined,
  categoryMeta: Record<string, unknown> | undefined,
): KocConfig {
  const pick = (key: string): unknown =>
    bracketConfig?.[key] ?? categoryMeta?.[key];
  const int = (value: unknown, fallback: number): number => {
    const n = Number(value);
    return Number.isFinite(n) && n > 0 ? Math.round(n) : fallback;
  };

  const phaseDurations: Record<string, number> = {};
  const rawPhases = pick("phaseDurationsSec");
  if (rawPhases != null && typeof rawPhases === "object") {
    for (const [phase, value] of Object.entries(rawPhases as Record<string, unknown>)) {
      const n = Number(value);
      if (Number.isFinite(n) && n > 0) phaseDurations[phase] = Math.round(n);
    }
  }

  // O doc da categoria tolera as duas grafias: o portal grava com o prefixo
  // `koc` (`kocPhases`/`kocMaxTeamsPerRound`) porque `phases`/`maxTeamsPerRound`
  // sem prefixo são genéricos demais num doc que também modela ligas com
  // etapas. `bracketConfig` (payload da própria geração) continua só na
  // forma sem prefixo — é o que a tela de geração manda — e continua
  // ganhando de qualquer grafia gravada na categoria.
  const phases = parseKocPhases(
    bracketConfig?.["phases"] ?? categoryMeta?.["kocPhases"] ?? categoryMeta?.["phases"],
  );
  const maxTeamsPerRound = kocClampMaxPerRound(
    bracketConfig?.["maxTeamsPerRound"] ??
      categoryMeta?.["kocMaxTeamsPerRound"] ??
      categoryMeta?.["maxTeamsPerRound"],
  );

  return {
    teamsPerCourt: int(pick("teamsPerCourt"), KOC_DEFAULT_TEAMS_PER_COURT),
    roundsPerBracket: int(pick("roundsPerBracket"), 1),
    qualifiersPerRound: int(pick("qualifiersPerRound"), 2),
    roundDurationSec: int(pick("roundDurationSec"), KOC_DEFAULT_ROUND_DURATION_SEC),
    maxTeamsPerRound,
    ...(phases ? {phases} : {}),
    ...(Object.keys(phaseDurations).length > 0 ?
      {phaseDurationsSec: phaseDurations} :
      {}),
  };
}

/** Tudo o que a geração de uma categoria KOTC produz, na ordem em que produz. */
export interface KocCategoryDocs {
  /** Config EFETIVA da geração — o que a mesa, o app e o telão vão ler. */
  config: KocConfig;
  /** Plano resolvido UMA vez: o gerador e o doc da rodada congelam este mesmo. */
  plan: KocPhaseSpec[];
  drafts: KocRoundDraft[];
  /** Docs de `matches`, prontos para o batch. */
  docs: Array<Record<string, unknown>>;
}

/**
 * A coreografia inteira da geração KOTC: config → plano → rodadas → docs.
 *
 * Extraída da callable para que o TESTE chame a produção em vez de espelhá-la.
 * Espelho não protege nada aqui: as duas regressões desta branch (o plano indo
 * por `config.phases` em vez de `opts.plan`; o sorteio validando com
 * `qualifiersPerGroup`) moram justamente na MONTAGEM da config e na ORDEM das
 * chamadas — nenhuma função pura testada sozinha as alcança, e um teste que
 * reescreve a sequência passa exatamente igual com a produção quebrada.
 *
 * Puro de propósito: nada de Firestore, nada de `HttpsError`. O erro do gerador
 * sai como `KocBracketError`; traduzir para `failed-precondition` é trabalho da
 * casca da callable, que é quem sabe que está numa requisição.
 */
export function buildKocCategoryDocs(input: {
  teamIds: string[];
  bracketConfig: Record<string, unknown> | undefined;
  categoryMeta: Record<string, unknown> | undefined;
  /**
   * Na KOTC o "grupo" do preview é o SORTEIO AO VIVO: cada grupo é uma chave da
   * fase 1, com o elenco que já saiu na frente do público. Vazio ⇒ a semeadura
   * em serpentina decide (fluxo da tela de gerar chave).
   */
  groupsPreview: ReadonlyArray<{id: string; teamIds: string[]}>;
  tournamentId: string;
  categoryId: string;
}): KocCategoryDocs {
  const config = resolveKocConfig(input.bracketConfig, input.categoryMeta);
  // Resolve UMA vez: o gerador e o doc da rodada têm que congelar o mesmo
  // plano. Resolver duas vezes deixaria a chave e o snapshot divergirem quando
  // a config mudasse no meio.
  const plan = kocResolvePlan(input.teamIds.length, config);
  // O plano entra por `opts.plan`, não por `{...config, phases: plan}`: plano
  // derivado internamente (config legada, sem `phases`) não pode passar de novo
  // por `assertPlan` dentro de `buildKingOfCourtRounds` — a checagem de
  // round-trip existe para plano vindo de FORA, e aplicá-la ao que acabou de
  // sair do `kocLegacyPlan` recusava config legada que sempre funcionou
  // (`teamsPerCourt: 3` com 19 duplas).
  const drafts = buildKingOfCourtRounds(input.teamIds, config, {
    ...(input.groupsPreview.length > 0 ?
      {phaseOneRosters: input.groupsPreview.map((g) => g.teamIds)} :
      {}),
    plan,
  });
  const docs = drafts.map((draft) =>
    kocRoundDoc(draft, {
      tournamentId: input.tournamentId,
      categoryId: input.categoryId,
      config,
      plan,
    }),
  );
  return {config, plan, drafts, docs};
}

/** Um mata-mata precisa de pelo menos uma partida — dois classificados. */
const MIN_KNOCKOUT_QUALIFIERS = 2;

/** Formatos que a geração de chave sabe montar. Exportado porque é a própria
 *  fiação: o teste lê o MESMO conjunto que a callable consulta. */
export const SUPPORTED_BRACKET_FORMATS: ReadonlySet<string> = new Set([
  "groups_knockout",
  "single_elimination",
  "double_elimination",
  "king_of_court",
  "round_robin",
  KOB_BRACKET_FORMAT,
  QUALIFY_BRACKET_FORMAT,
]);

const DEFAULT_BRACKET_FORMAT = "groups_knockout";

/**
 * Formato da geração, conferido contra a categoria. Rei/Rainha da Praia só se
 * gera em categoria criada como tal, e ela só aceita esse formato: o app antigo
 * não o conhece e manda o padrão, o que montaria uma chave de duplas com
 * inscrições individuais. Entre os outros formatos, o pedido manda.
 *
 * O mesmo app pode ter acabado de trocar o `bracketFormat` da categoria, antes
 * de o gatilho de reparo rodar: a chave publicada (`categoryOps`) e um
 * `kobConfig` válido também dizem que ela é de Rei.
 */
export function resolveGenerationFormat(
  requestFormat: string,
  categoryMeta: Record<string, unknown> | undefined,
  categoryOps?: Record<string, unknown>,
): string {
  const isKobCategory =
    categoryMeta?.bracketFormat === KOB_BRACKET_FORMAT ||
    categoryOps?.bracketFormatOverride === KOB_BRACKET_FORMAT ||
    isValidKobConfig(categoryMeta?.kobConfig);
  if (isKobCategory === (requestFormat === KOB_BRACKET_FORMAT)) return requestFormat;
  throw new HttpsError(
    "failed-precondition",
    isKobCategory ?
      "Esta categoria é Rei/Rainha da Praia e só aceita as partidas desse formato. " +
        "Gere pelo portal do organizador." :
      "Rei/Rainha da Praia só pode ser gerado em uma categoria criada nesse formato.",
    {reason: "kob_format_mismatch"},
  );
}

/** Piso de duplas por formato. KOTC tem um piso MAIOR, checado logo depois com
 *  mensagem própria; aqui ele fica no piso geral pra não duplicar o texto. */
export function minimumTeamsForFormat(format: string): number {
  if (format === KOB_BRACKET_FORMAT) return KOB_MIN_GROUP;
  // Com 2 duplas "todos contra todos" é um jogo só, e a final repetiria o mesmo
  // confronto — não é tabela, é uma final disfarçada.
  return format === "round_robin" ? 3 : 2;
}

/**
 * Grupos EFETIVOS da geração. Fonte dos jogos de grupo, da classificação e do
 * que fica gravado em `groupsPreview` na categoria.
 *
 * No "todos contra todos" não existe sorteio de grupos: a tabela é uma só, com
 * todo o elenco. Uma prévia que o cliente mande é ignorada de propósito — se
 * fosse respeitada, um `groupsPreview` velho (de quando a categoria era grupos
 * + mata-mata) partiria a tabela em dois e as vagas da final apontariam pro
 * grupo errado.
 */
export function resolveBracketGroups(
  format: string,
  teamIds: string[],
  groupsPreview: Array<{id: string; teamIds: string[]}>,
): Array<{id: string; teamIds: string[]}> {
  if (format === "round_robin") return [{id: "A", teamIds}];
  if (groupsPreview.length > 0) return groupsPreview;
  return [
    {id: "A", teamIds: teamIds.slice(0, Math.ceil(teamIds.length / 2))},
    {id: "B", teamIds: teamIds.slice(Math.ceil(teamIds.length / 2))},
  ];
}

/** Dispatch dos builders de duelo por formato (KOTC não passa por aqui: a
 *  rodada não tem dois lados e mora em `buildKocCategoryDocs`). */
export function buildBracketMatchDrafts(input: {
  format: string;
  teamIds: string[];
  groups: Array<{id: string; teamIds: string[]}>;
  qualifiersPerGroup: number;
  /** Modo "melhores campanhas" do grupos + mata-mata; 0/ausente = por grupo. */
  overallQualifiers?: number;
  /** Modo "N por grupo + os melhores X-ésimos"; 0/ausente = desligado. */
  extraQualifiers?: number;
}): MatchDraft[] {
  const {format, teamIds, groups, qualifiersPerGroup} = input;
  if (format === "round_robin") return buildRoundRobinMatches(teamIds);
  if (format === "double_elimination") return buildDoubleEliminationMatches(teamIds);
  if (format === "single_elimination") return buildSingleEliminationMatches(teamIds);
  return buildGroupsKnockoutMatches(
    teamIds,
    groups,
    qualifiersPerGroup,
    input.overallQualifiers ?? 0,
    input.extraQualifiers ?? 0,
  );
}

/**
 * Quantas "melhores campanhas" passam ao mata-mata nesta geração; 0 = a
 * classificação é por grupo (`qualifiersPerGroup`).
 *
 * Quando o cliente manda `bracketConfig`, só ele decide: a tela de Gerar chave
 * e o app antigo mandam `{qualifiersPerGroup}` sem o campo, e isso tem de
 * continuar significando "por grupo" mesmo que a categoria esteja salva no modo
 * novo. Sem `bracketConfig`, vale o que a categoria guarda.
 */
export function resolveOverallQualifiers(
  format: string,
  bracketConfig: Record<string, unknown> | null | undefined,
  categoryMeta: Record<string, unknown> | null | undefined,
): number {
  if (format !== "groups_knockout") return 0;
  if (!bracketConfig) {
    // Valor guardado na categoria: lido com a mesma tolerância dos portais
    // (qualquer coisa que não seja um total positivo é "por grupo").
    const stored = categoryMeta?.overallQualifiers;
    return typeof stored === "number" && stored > 0 ? stored : 0;
  }
  // Valor mandado pelo cliente: um total malformado não pode virar "por grupo"
  // em silêncio — a chave publicada sairia num formato que ninguém escolheu.
  const sent = bracketConfig.overallQualifiers;
  if (sent === undefined || sent === null || sent === 0) return 0;
  if (typeof sent !== "number" || !Number.isInteger(sent) || sent < 0) {
    throw new HttpsError("invalid-argument", "O total de melhores campanhas é inválido.", {
      reason: "invalid_overall_qualifiers",
    });
  }
  return sent;
}

/**
 * Quantas vagas extras ("os melhores X-ésimos") passam ao mata-mata nesta
 * geração; 0 = desligado. Mesma regra de origem de `resolveOverallQualifiers`:
 * com `bracketConfig`, só ele decide (o cliente que não conhece o campo segue
 * no modo por grupo); sem ele, vale o que a categoria guarda. O modo "melhores
 * campanhas" vence: com `overallQualifiers` > 0 este campo não vale.
 */
export function resolveExtraQualifiers(
  format: string,
  bracketConfig: Record<string, unknown> | null | undefined,
  categoryMeta: Record<string, unknown> | null | undefined,
): number {
  if (format !== "groups_knockout") return 0;
  if (resolveOverallQualifiers(format, bracketConfig, categoryMeta) > 0) return 0;
  if (!bracketConfig) {
    const stored = categoryMeta?.extraQualifiers;
    return typeof stored === "number" && Number.isInteger(stored) && stored > 0 ? stored : 0;
  }
  const sent = bracketConfig.extraQualifiers;
  if (sent === undefined || sent === null || sent === 0) return 0;
  if (typeof sent !== "number" || !Number.isInteger(sent) || sent < 0) {
    throw new HttpsError("invalid-argument", "O número de vagas extras é inválido.", {
      reason: "invalid_extra_qualifiers",
    });
  }
  return sent;
}

/** Recusa "N por grupo + os melhores X-ésimos" que não fecha a chave. Usada na
 *  geração e na criação do sorteio, para o erro aparecer antes do telão. */
export function assertExtraQualifiers(
  qualifiersPerGroup: number,
  extraQualifiers: number,
  groups: ReadonlyArray<{teamIds: readonly string[]}>,
): void {
  const issue = extraQualifiersIssue(qualifiersPerGroup, extraQualifiers, groups);
  if (!issue) return;
  const direct = qualifiersPerGroup - 1;
  const message =
    issue === "extra_qualifiers_unbalanced" ?
      `${groups.length} grupos × ${direct} + ${extraQualifiers} melhores ` +
        `${qualifiersPerGroup}º colocados = ${groups.length * direct + extraQualifiers} ` +
        "classificados. O total precisa ser 4, 8, 16 ou 32 para o mata-mata fechar sem folgas." :
      issue === "extra_qualifiers_group_too_small" ?
        `Os grupos não têm duplas suficientes para ${direct} por grupo + ` +
          `${extraQualifiers} melhores ${qualifiersPerGroup}º colocados.` :
        "As vagas extras precisam ser de 1 até o número de grupos menos 1, " +
          "com ao menos 1 classificado direto por grupo.";
  throw new HttpsError("failed-precondition", message, {
    reason: issue,
    qualifiersPerGroup,
    extraQualifiers,
    groupCount: groups.length,
  });
}

/** Recusa um total de "melhores campanhas" que não fecha a chave ou não cabe
 *  no número de duplas confirmadas. Usada na geração e na criação do sorteio. */
export function assertOverallQualifiers(overallQualifiers: number, teamCount: number): void {
  const issue = overallQualifiersIssue(overallQualifiers, teamCount);
  if (!issue) return;
  const message = issue === "overall_qualifiers_exceed_teams" ?
    `Há ${teamCount} duplas confirmadas — não dá para classificar as ` +
      `${overallQualifiers} melhores campanhas. Diminua o total de classificados.` :
    "O total de melhores campanhas precisa ser 2, 4, 8, 16 ou 32 para o " +
      "mata-mata fechar sem folgas.";
  throw new HttpsError("failed-precondition", message, {
    reason: issue,
    overallQualifiers,
    teamCount,
  });
}

/** Partidas do Rei/Rainha da Praia, com o erro do construtor já traduzido para a tela. */
async function generateKobCategory(
  db: Firestore,
  projectId: string,
  input: Omit<Parameters<typeof buildKobCategoryDocs>[0], "names">,
): Promise<KobCategoryDocs> {
  const names = await loadKobAthleteNames(db, projectId, input.teamIds);
  try {
    return buildKobCategoryDocs({...input, names});
  } catch (e) {
    if (e instanceof KobBracketError) {
      throw new HttpsError("failed-precondition", e.message, {reason: e.reason, ...e.details});
    }
    throw e;
  }
}

/** Campos do plano que só existem quando escolhidos: regerar sem eles não pode herdar os antigos. */
const KOB_OPTIONAL_CONFIG = ["stages", "firstScoring", "finalScoring"] as const satisfies ReadonlyArray<keyof KobConfig>;

/**
 * O que o Rei/Rainha da Praia grava em `categoryOps[cat]` no lugar dos campos
 * dos outros formatos. `bracketConfig` é só o plano EFETIVO, nunca o pedido. Os
 * apagados existem porque a gravação é com `merge`: sem eles, regerar herdaria as
 * fases, a final e o campeão da chave anterior.
 */
function kobCategoryOpsFields(kob: KobCategoryDocs): Record<string, unknown> {
  return {
    bracketConfig: {
      ...Object.fromEntries(KOB_OPTIONAL_CONFIG.map((key) => [key, FieldValue.delete()])),
      ...kob.config,
      qualifiersPerGroup: FieldValue.delete(),
      overallQualifiers: FieldValue.delete(),
      extraQualifiers: FieldValue.delete(),
    },
    groupsPreview: kob.groups,
    ...Object.fromEntries(kobStageFieldsFrom(2).map((field) => [field, FieldValue.delete()])),
    kobFinal: FieldValue.delete(),
    championTeamId: FieldValue.delete(),
    completedAt: FieldValue.delete(),
  };
}

/**
 * Equipes confirmadas da categoria. "Confirmado" no NexaGO = pago, fora da fila
 * e com dupla completa: a reserva sem parceiro (`partnerPending`) não entra.
 */
export function confirmedTeamIds(
  inscriptions: ReadonlyArray<{data: () => Record<string, unknown>}>,
): Set<string> {
  const ids = inscriptions
    .map((doc) => doc.data())
    .filter((data) => data.isPaid === true && data.waitlist !== true && data.partnerPending !== true)
    .map((data) => (data.teamId as string | undefined)?.trim() ?? "");
  return new Set(ids.filter(Boolean));
}

/** Payload da geração de chave, igual ao que a callable recebe. */
export interface GenerateBracketInput {
  tournamentId?: string;
  categoryId?: string;
  format?: string;
  seeds?: string[];
  groupsPreview?: Array<{id: string; teamIds: string[]}>;
  bracketConfig?: Record<string, unknown>;
  force?: boolean;
}

/**
 * Geração de chave, sem a casca da callable.
 *
 * Extraída pra que o Sorteio ao Vivo publique a chave pelo MESMO caminho que a
 * tela de Gerar chave — byes, plantas, `bestOf` e crossover continuam com uma
 * implementação só. A callable abaixo virou uma casca de duas linhas.
 */
export async function runGenerateCategoryBracket(
  uid: string,
  data: GenerateBracketInput,
): Promise<{matchCount: number; format: string}> {
  const request = {data};

  const tournamentId = (request.data?.tournamentId as string)?.trim();
  const categoryId = (request.data?.categoryId as string)?.trim();
  const requestedFormat = (request.data?.format as string)?.trim() || DEFAULT_BRACKET_FORMAT;
  if (!tournamentId || !categoryId) {
    throw new HttpsError("invalid-argument", "tournamentId e categoryId obrigatórios");
  }

  if (!SUPPORTED_BRACKET_FORMATS.has(requestedFormat)) {
    throw new HttpsError(
      "failed-precondition",
      `Formato "${requestedFormat}" ainda não é suportado para geração de chave.`,
    );
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  await assertCanManageTournament(db, uid, tournamentId);

  const seeds = (request.data?.seeds as string[] | undefined) ?? [];
  const groupsPreview =
    (request.data?.groupsPreview as Array<{id: string; teamIds: string[]}> | undefined) ??
    [];
  const bracketConfig = request.data?.bracketConfig as Record<string, unknown> | undefined;

  const tournamentSnap = await db.doc(`tournaments/${tournamentId}`).get();
  const tournamentData = tournamentSnap.data() ?? {};
  // `categoryId` aqui é o `categories[].id` (o portal manda `cat.id`), então a
  // busca tem de ser a regra única do projeto — casar só por `categoryName`
  // devolvia sempre `undefined`.
  const categoryMeta = findCategory(tournamentData, categoryId);
  const format = resolveGenerationFormat(
    requestedFormat,
    categoryMeta as Record<string, unknown> | undefined,
    (tournamentData.categoryOps as Record<string, Record<string, unknown>> | undefined)?.[categoryId],
  );
  const isKingOfCourt = format === "king_of_court";
  const isKingOfBeach = format === KOB_BRACKET_FORMAT;
  const qualifiersPerGroup =
    (bracketConfig?.qualifiersPerGroup as number | undefined) ??
    (categoryMeta?.qualifiersPerGroup as number | undefined) ??
    2;
  const overallQualifiers = resolveOverallQualifiers(format, bracketConfig, categoryMeta);
  const extraQualifiers = resolveExtraQualifiers(format, bracketConfig, categoryMeta);
  // Formato de placar escolhido na categoria. Gravar na partida é o que faz a
  // escolha do organizador chegar na mesa/telão/app — antes o campo nunca era
  // escrito na criação e TODA partida caía no fallback histórico (MD3).
  // Perfil de placar carimbado em cada partida (spec multiesporte, fase 2a):
  // para os esportes atuais é a regra histórica, com o mesmo `bestOf` de antes.
  const scoringProfile = categoryScoringProfile(categoryMeta, tournamentData.sport);
  const bestOf = scoringProfile.bestOf;

  const inscriptionsSnap = await db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId)
    .get();

  const paidTeamIds = confirmedTeamIds(inscriptionsSnap.docs);

  const teamIds: string[] = [];
  if (seeds.length > 0) {
    for (const seed of seeds) {
      const id = seed.trim();
      if (id && paidTeamIds.has(id)) teamIds.push(id);
    }
    // Duplas pagas fora da lista de seeds (ex.: pagamento confirmado depois do
    // carregamento da tela, ou ordem de cabeças salva antes de novas inscrições)
    // entram no FIM da ordem — antes eram simplesmente descartadas da chave.
    const seeded = new Set(teamIds);
    for (const id of paidTeamIds) {
      if (!seeded.has(id)) teamIds.push(id);
    }
  } else {
    teamIds.push(...paidTeamIds);
  }

  // Antes de qualquer leitura de partidas: a recusa não pode apagar nada.
  const qualifyBlock = qualifyGenerationBlock({
    tournament: tournamentData,
    categoryId,
    format,
    paidTeamCount: teamIds.length,
  });
  if (qualifyBlock) {
    throw new HttpsError("failed-precondition", qualifyBlock.message, {reason: qualifyBlock.reason});
  }
  const isQualify = format === QUALIFY_BRACKET_FORMAT;
  const qualifyLink = isQualify ? qualifyLinkOfQualifier(tournamentData, categoryId) : null;

  const minTeams = minimumTeamsForFormat(format);
  // Mensagem própria: aqui quem se inscreve é o atleta, não a equipe.
  if (isKingOfBeach && teamIds.length < minTeams) {
    throw new HttpsError(
      "failed-precondition",
      `Rei/Rainha da Praia precisa de ao menos ${minTeams} atletas com inscrição ` +
        `paga (há ${teamIds.length}).`,
      {reason: "kob_field_too_small", teamCount: teamIds.length},
    );
  }
  if (teamIds.length < minTeams) {
    throw new HttpsError(
      "failed-precondition",
      `É necessário ao menos ${minTeams} equipes pagas para publicar a chave.`,
    );
  }

  // King of the Court tem piso próprio: com 2 duplas não há fila nem trono.
  // Mensagem própria para o organizador não ler "2 equipes" e achar que basta.
  if (isKingOfCourt && teamIds.length < KOC_MIN_TEAMS_PER_ROUND) {
    throw new HttpsError(
      "failed-precondition",
      `King of the Court precisa de ao menos ${KOC_MIN_TEAMS_PER_ROUND} duplas ` +
        `pagas para publicar as rodadas (há ${teamIds.length}).`,
      {reason: "koc_field_too_small", teamCount: teamIds.length},
    );
  }

  // Dupla eliminação usa plantas de chave validadas, e o conjunto TEM buracos
  // (4–27 e 32, sem 28–31). Fora delas não há chave garantida, então bloqueia
  // em vez de publicar uma chave quebrada (o gerador algorítmico não resolve
  // byes fora de potências de 2).
  if (format === "double_elimination" && !BRACKET_DEFINITIONS[teamIds.length]) {
    const supported = SUPPORTED_DE_TEAM_COUNTS;
    const min = supported[0];
    const max = supported[supported.length - 1];
    throw new HttpsError(
      "failed-precondition",
      `Dupla eliminação está disponível para ${describeTeamCounts(supported)} ` +
        `duplas (há ${teamIds.length}). Use grupos + mata-mata ou eliminatória ` +
        "simples para esta quantidade.",
      {reason: "de_unsupported_team_count", teamCount: teamIds.length, min, max},
    );
  }

  const existingMatches = await db
    .collection(artifactsMatchesPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId)
    .get();

  // Regerar a chave APAGA as partidas existentes. Se alguma já foi jogada
  // (em andamento/concluída ou com vencedor), exige confirmação explícita
  // (`force`) para não perder resultados silenciosamente.
  const force = request.data?.force === true;
  if (!force) {
    const hasPlayedMatches = existingMatches.docs.some((doc) => {
      const m = doc.data();
      const winnerId = typeof m.winnerId === "string" ? m.winnerId.trim() : "";
      return (
        isMatchCompleted(m.status) ||
        isMatchInProgress(m.status) ||
        winnerId.length > 0
      );
    });
    if (hasPlayedMatches) {
      throw new HttpsError(
        "failed-precondition",
        "A chave já tem partidas em andamento ou concluídas. " +
          "Regerar vai apagar os resultados atuais.",
        {reason: "bracket_has_results"},
      );
    }
  }

  // O qualify não tem grupos: não passa por `resolveBracketGroups` nem pela validação de grupos.
  // No Rei/Rainha da Praia quem monta e valida os grupos é o construtor próprio.
  const resolvedGroups = isQualify || isKingOfBeach ? [] : resolveBracketGroups(format, teamIds, groupsPreview);

  // Grupos + mata-mata: qualquer total de classificados a partir de 2 forma
  // chave. Potência de 2 (2, 4, 8, 16) cruza os grupos em vagas fixas; os demais
  // (3 grupos × 2 = 6, 5 × 2 = 10…) viram eliminatória semeada pela
  // classificação entre grupos, com folga para os melhores — ver
  // `buildGroupsKnockoutMatches`. Antes só a potência de 2 passava.
  if (format === "groups_knockout") {
    // Os grupos do preview são a fonte dos jogos de grupo e da classificação —
    // precisam bater EXATAMENTE com as duplas elegíveis: dupla não paga/na fila
    // não pode entrar na chave via preview, e dupla paga não pode sumir por o
    // preview ter sido montado antes de uma confirmação de pagamento.
    if (groupsPreview.length > 0) {
      const previewIds = resolvedGroups.flatMap((g) =>
        g.teamIds.map((id) => id.trim()).filter((id) => id.length > 0),
      );
      const previewSet = new Set(previewIds);
      if (previewSet.size !== previewIds.length) {
        throw new HttpsError(
          "failed-precondition",
          "Há dupla repetida na prévia de grupos. Sorteie os grupos novamente.",
          {reason: "groups_preview_duplicate"},
        );
      }
      const teamIdSet = new Set(teamIds);
      const stale =
        previewSet.size !== teamIdSet.size ||
        [...previewSet].some((id) => !teamIdSet.has(id));
      if (stale) {
        throw new HttpsError(
          "failed-precondition",
          "As inscrições confirmadas mudaram desde o sorteio dos grupos. " +
            "Recarregue a página e sorteie novamente.",
          {reason: "groups_preview_stale"},
        );
      }
    }
    // Melhores campanhas: a vaga não depende da colocação no grupo, então as
    // regras "por grupo" abaixo não se aplicam — só o total precisa fechar.
    if (overallQualifiers > 0) assertOverallQualifiers(overallQualifiers, teamIds.length);
  }
  if (format === "groups_knockout" && extraQualifiers > 0) {
    // N por grupo + os melhores X-ésimos: a regra própria cobre tamanho dos
    // grupos e total; as checagens "por grupo" abaixo pediriam Q duplas em
    // todo grupo, o que este modo justamente não exige.
    assertExtraQualifiers(qualifiersPerGroup, extraQualifiers, resolvedGroups);
  }
  if (format === "groups_knockout" && overallQualifiers === 0 && extraQualifiers === 0) {
    // O teste antigo de potência de 2 barrava de tabela um `qualifiersPerGroup`
    // quebrado (1.5 × 4 = 6). Sem ele a checagem precisa ser explícita.
    if (!Number.isInteger(qualifiersPerGroup) || qualifiersPerGroup < 1) {
      throw new HttpsError(
        "invalid-argument",
        "Classificados por grupo precisa ser um número inteiro a partir de 1.",
        {reason: "invalid_qualifiers_per_group"},
      );
    }
    const tooFewTeams = resolvedGroups.find(
      (g) => g.teamIds.filter((id) => id.trim()).length < qualifiersPerGroup,
    );
    if (tooFewTeams) {
      throw new HttpsError(
        "failed-precondition",
        `O grupo ${tooFewTeams.id} tem menos duplas do que os ` +
          `${qualifiersPerGroup} classificados configurados.`,
        {reason: "group_too_small"},
      );
    }
    const totalQualifiers = resolvedGroups.length * qualifiersPerGroup;
    if (totalQualifiers < MIN_KNOCKOUT_QUALIFIERS) {
      throw new HttpsError(
        "failed-precondition",
        `${totalQualifiers} classificado (${resolvedGroups.length} grupo × ` +
          `${qualifiersPerGroup}) não forma um mata-mata. Aumente o número de ` +
          "grupos ou de classificados por grupo.",
        {reason: "knockout_too_small", totalQualifiers},
      );
    }
  }

  // King of the Court não passa pelos builders de duelo: a rodada não tem dois
  // lados. A coreografia inteira mora em `buildKocCategoryDocs` — aqui fica só
  // a casca: traduzir o erro do gerador (campo pequeno, fase que não reduz) em
  // `failed-precondition`, para o wizard mostrar antes do dia.
  let koc: KocCategoryDocs | null = null;
  if (isKingOfCourt) {
    try {
      koc = buildKocCategoryDocs({
        teamIds,
        bracketConfig,
        categoryMeta: categoryMeta as Record<string, unknown> | undefined,
        groupsPreview,
        tournamentId,
        categoryId,
      });
    } catch (e) {
      if (e instanceof KocBracketError) {
        // `details` leva os números que a mensagem cita em forma de campo — a
        // tela não precisa lê-los do texto em português.
        throw new HttpsError(
          "failed-precondition",
          e.message,
          {reason: e.reason, ...e.details},
        );
      }
      throw e;
    }
  }

  const kob = isKingOfBeach ?
    await generateKobCategory(db, projectId, {
      teamIds,
      groupsPreview,
      bracketConfig,
      categoryMeta: categoryMeta as Record<string, unknown> | undefined,
      tournamentId,
      categoryId,
      bestOf,
      scoringProfile,
    }) :
    null;

  const qualifyBracket = qualifyLink ?
    buildQualifyKnockoutMatches(teamIds, qualifyLink.spots) :
    null;
  const matchDrafts = qualifyBracket ?
    qualifyBracket.matches :
    isKingOfCourt || isKingOfBeach ?
      [] :
      buildBracketMatchDrafts({
        format,
        teamIds,
        groups: resolvedGroups,
        qualifiersPerGroup,
        overallQualifiers,
        extraQualifiers,
      });

  const batch = db.batch();
  const matchesCol = db.collection(artifactsMatchesPath(projectId));

  for (const doc of existingMatches.docs) {
    batch.delete(doc.ref);
  }

  const ownFormatDocs = koc?.docs ?? kob?.docs;
  const newMatchDocs: Array<Record<string, unknown>> =
    ownFormatDocs ??
      matchDrafts.map((draft) =>
        bracketMatchDoc(draft, {
          tournamentId,
          categoryId,
          bestOf,
          scoringProfile,
          knockoutBestOf3: categoryMeta?.knockoutBestOf3 === true,
          qualify: isQualify,
        }),
      );

  for (const doc of newMatchDocs) {
    const ref = matchesCol.doc();
    batch.set(ref, {
      ...doc,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }

  const tournamentRef = db.doc(`tournaments/${tournamentId}`);
  batch.set(
    tournamentRef,
    {
      categoryOps: {
        [categoryId]: {
          bracketStatus: "published",
          bracketFormatOverride: format,
          seeds: teamIds,
          bracketConfig: qualifyBracket && qualifyLink ?
            {
              spots: qualifyLink.spots,
              sections: qualifyBracket.shape.sections,
              rounds: qualifyBracket.shape.rounds,
              directQualifiers: qualifyBracket.directQualifiers,
            } :
            {
              ...(bracketConfig ?? {}),
              ...(koc ?
                // Config EFETIVA da geração, não o que o cliente mandou: é o que
                // a mesa e o app leem para explicar a rodada.
                {...koc.config, phaseCount: koc.drafts[koc.drafts.length - 1]?.phase ?? 1} :
                {
                  // Melhores campanhas: o número por grupo vira valor de
                  // compatibilidade para o app antigo; quem manda é `overallQualifiers`.
                  qualifiersPerGroup: overallQualifiers > 0 ?
                    overallCompatQualifiersPerGroup(overallQualifiers, resolvedGroups) :
                    qualifiersPerGroup,
                }),
              // `merge: true`: sem apagar, regerar "por grupo" (ou em outro
              // formato) herdaria o total da publicação anterior e os portais
              // leriam o modo errado.
              overallQualifiers: overallQualifiers > 0 ? overallQualifiers : FieldValue.delete(),
              // N por grupo + os melhores X-ésimos. `qualifiersPerGroup` acima já é a
              // colocação das vagas extras (o "Top Q" que menos mente pro app antigo).
              extraQualifiers: extraQualifiers > 0 ? extraQualifiers : FieldValue.delete(),
            },
          // Rodada KOTC não tem grupo: o elenco vive em `kocTeamIds`, na rodada.
          groupsPreview: isKingOfCourt ? [] : resolvedGroups,
          ...(kob ? kobCategoryOpsFields(kob) : {}),
          updatedAt: FieldValue.serverTimestamp(),
        },
      },
      // Chave do qualify gerada: o "classificar todos" e as desistências anteriores deixam de valer.
      ...(qualifyLink ? {qualify: qualifyLinkRegenerationPatch(qualifyLink.qualifyCategoryId)} : {}),
      updatedAt: FieldValue.serverTimestamp(),
    },
    {merge: true},
  );

  // Força real do campo (spec 2026-09-10). Livre e "até X" (spec 2026-09-30)
  // pesam 0.125 pela faixa DECLARADA, o que pune um campo forte. O peso medido
  // é carimbado aqui, no mesmo batch da chave, porque é aqui que o elenco
  // congela: a partir de `bracketStatus` a substituição de atleta já é bloqueada.
  try {
    const strength = await measureCategoryFieldStrength(db, projectId, {
      tournamentId,
      categoryId,
      category: categoryMeta,
      sportCode: tournamentSportToLevelSportCode(tournamentData.sport),
      // DIVERGÊNCIA DELIBERADA: mede com a mesma definição de "dupla paga"
      // de `loadPaidTeamIds`/`bracketSizeFactor` (sem excluir `partnerPending`),
      // e NÃO com o conjunto de duplas da CHAVE (acima, :206-218), que exclui
      // reserva solo com parceiro pendente só para a semeadura visual. Manter
      // a medida alinhada ao denominador de `bracketSizeFactor` (que também
      // não exclui `partnerPending`) é o que importa aqui; efeito colateral:
      // uma reserva solo contribui o degrau do seu único integrante como se
      // fosse uma dupla inteira.
      teams: paidTeamsWithParticipants(inscriptionsSnap.docs),
      source: "bracket",
    });
    // Campo imensurável NÃO é carimbado: um zero congelaria o pior caso para
    // sempre. Sem carimbo, a premiação mede de novo (caminho preguiçoso).
    // Cobertura insuficiente (`shouldStampFieldStrength`) também não carimba,
    // pelo mesmo motivo — os dois caminhos de carimbo têm de concordar.
    if (strength && shouldStampFieldStrength(strength)) {
      batch.set(
        db.doc(
          `${fieldStrengthPath(projectId)}/${fieldStrengthDocId(tournamentId, categoryId)}`,
        ),
        fieldStrengthStampPayload(strength),
      );
    }
  } catch (e) {
    // Sem carimbo de força, a premiação mede e carimba sozinha (`source: "lazy"`),
    // então uma falha de leitura de ranking não pode derrubar a publicação da chave.
    logger.warn("runGenerateCategoryBracket: falha ao medir força do campo", {
      tournamentId, categoryId, e,
    });
  }

  await batch.commit();

  // Regerar apaga e recria as partidas, o que não dispara o trigger de atualização: sem esta
  // chamada as promovidas da chave antiga ficariam de pé na principal.
  if (qualifyLink) {
    try {
      await syncQualifyPromotion(db, projectId, tournamentId, categoryId);
    } catch (e) {
      logger.error("generateCategoryBracket: falha ao sincronizar a promoção do qualify", {
        tournamentId, categoryId, e,
      });
    }
  }

  // Passes de vaga vivos morrem com a publicação da chave. A trava de verdade é calculada a
  // cada uso (`categoryBracketPublished`); isto só deixa a lista do organizador honesta.
  try {
    const expired = await expireSpotPassesForCategory(db, tournamentId, categoryId);
    if (expired > 0) {
      logger.info("generateCategoryBracket: passes de vaga expirados", {
        tournamentId, categoryId, expired,
      });
    }
  } catch (e) {
    logger.warn("generateCategoryBracket: falha ao expirar passes de vaga", {
      tournamentId, categoryId, e,
    });
  }

  // Convites de substituição pendentes morrem com a publicação da chave.
  try {
    const {markStaleSubstitutionInvitesForCategory} = await import("./tournament-substitution.js");
    await markStaleSubstitutionInvitesForCategory(db, tournamentId, categoryId);
  } catch (e) {
    logger.warn("generateCategoryBracket: falha ao expirar convites de substituição", {
      tournamentId, categoryId, e,
    });
  }

  try {
    const categoryLabel = resolveCategoryLabel(tournamentData, categoryId);
    await notifyBracketPublishedAthletes({
      db,
      projectId,
      tournamentId,
      categoryId,
      categoryLabel,
      format,
      teamIds,
      teamsPath: (teamId) => `${artifactsTeamsPath(projectId)}/${teamId}`,
    });
  } catch (e) {
    logger.warn("generateCategoryBracket: falha ao notificar atletas", {
      tournamentId,
      categoryId,
      e,
    });
  }

  // Votação do destaque abre com a chave publicada; falha nela nunca derruba a chave.
  try {
    await openCategoryVoting(db, projectId, tournamentId, categoryId);
  } catch (e) {
    logger.error("generateCategoryBracket: falha ao abrir a votação do destaque", {tournamentId, categoryId, e});
  }

  return {matchCount: newMatchDocs.length, format};
}

export const generateCategoryBracket = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");
  return runGenerateCategoryBracket(uid, (request.data ?? {}) as GenerateBracketInput);
});

// `secrets`: a confirmação agora mata cobranças PIX abertas no Asaas, e sem o
// segredo ligado à função `getAsaasApiKey()` lança ASAAS_API_KEY_MISSING —
// o cancelamento viraria um no-op silencioso.
export const organizerConfirmRegistrationPayment = onCall({
  region: CLIENT_FACING_REGIONS,
  secrets: asaasArenaSecrets,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const registrationId = (request.data?.registrationId as string)?.trim();
  if (!registrationId) {
    throw new HttpsError("invalid-argument", "registrationId obrigatório");
  }
  // Opcional: confirma o pagamento de UM atleta da dupla/equipe em vez da
  // inscrição inteira. Sem isso, a confirmação sempre marcou todo mundo como
  // pago mesmo quando só um atleta tinha pago.
  const athleteUid = (request.data?.athleteUid as string | undefined)?.trim() || null;

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const ref = db.doc(`${artifactsInscriptionsPath(projectId)}/${registrationId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Inscrição não encontrada");

  const data = snap.data()!;
  const tournamentId = (data.tournamentId as string)?.trim();
  if (!tournamentId) throw new HttpsError("failed-precondition", "Torneio inválido");

  const categoryId = (data.categoryId as string | undefined)?.trim() ?? "";
  const tournament = await loadTournamentData(db, projectId, tournamentId);
  if (!tournament) {
    throw new HttpsError("not-found", "Torneio não encontrado");
  }

  await assertCanManageTournament(db, uid, tournamentId);

  // Time/atletas: os dois caminhos (por atleta e em bloco) precisam saber quem
  // é o elenco e o que já está confirmado, então isso não fica só dentro do
  // `if (athleteUid)`.
  const teamId = (data.teamId as string | undefined)?.trim() ?? "";
  const teamSnap = teamId ?
    await db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`).get() :
    null;
  const team = teamSnap?.exists ? teamSnap.data() ?? null : null;
  const athleteUids = registrationAthleteUids(data, team);
  const category = findCategory(tournament, categoryId);
  const teamSize = registrationTeamSize(data, category);

  if (athleteUid) {
    if (!athleteUids.includes(athleteUid)) {
      throw new HttpsError("invalid-argument", "Atleta não faz parte desta inscrição");
    }
    if (athleteUids.length > 1) {
      const plan = planOrganizerShareConfirmation({
        athleteUids,
        data,
        athleteUid,
        teamSize,
      });
      if (!plan.fullyConfirmed) {
        // Só este atleta confirmado — o resto da dupla/equipe segue pendente,
        // sem tocar em `isPaid`.
        await ref.update({
          sharePaidUids: FieldValue.arrayUnion(athleteUid),
          organizerConfirmedShareUids: FieldValue.arrayUnion(athleteUid),
          // O organizador deu baixa neste atleta: dinheiro real, ainda que sem
          // valor gravado. A vaga é dele e deixa de ter prazo — senão o atleta
          // seguiria vendo uma contagem que nunca vai disparar.
          ...registrationHoldClearedFields(),
          updatedAt: FieldValue.serverTimestamp(),
        });
        // A parcela dele passou a constar paga fora do gateway: se ele tinha um
        // PIX aberto, o QR seguiria pagável até expirar e o pagamento cairia
        // como duplicado — sem crédito e sem estorno automático.
        await cancelOpenPixPendingCharges({
          registrationRef: ref,
          reason: PIX_CANCELLED_ORGANIZER_CONFIRMED,
          onlyUid: athleteUid,
        });
        try {
          await deliverNotificationToUser({
            userId: athleteUid,
            title: "Pagamento confirmado",
            body: "O organizador confirmou o seu pagamento. Aguardando o " +
              "restante da dupla/equipe.",
            type: "tournament_registration_share_confirmed",
            data: {tournamentId, registrationId, url: `/torneios/${tournamentId}`},
          });
        } catch (notifyError) {
          logger.warn("Falha ao notificar confirmação parcial de pagamento", {
            registrationId,
            athleteUid,
            notifyError,
          });
        }
        return {ok: true, outcome: "partial"};
      }
      // Este era o último atleta faltando: cai no bloco de confirmação total
      // abaixo, que grava `isPaid` e avisa todo mundo.
    }
  } else if (bulkConfirmBlockedByPartialShare({athleteUids, data, teamSize})) {
    // Confirmar "a inscrição inteira" por cima de um pagamento parcial
    // reabriria o mesmo bug que a confirmação por atleta corrigiu — só que
    // pelo botão em bloco em vez do individual.
    throw new HttpsError(
      "failed-precondition",
      "Esta inscrição já tem pagamento parcial — confirme cada atleta " +
        "individualmente.",
    );
  }

  const entryFee = categoryId
    ? resolveCategoryEntryFee(tournament, categoryId)
    : 0;
  const paidAmount = organizerDirectConfirmPaidAmount(entryFee);

  await ref.update({
    isPaid: true,
    // Ao confirmar o pagamento, o time deixa de ser "fila".
    waitlist: false,
    // Confirmada pelo organizador: a vaga deixa de ter prazo de garantia.
    ...registrationHoldClearedFields(),
    paidAmount: paidAmount ?? FieldValue.delete(),
    paymentMethod: ORGANIZER_DIRECT_PAYMENT_METHOD,
    paidAt: FieldValue.serverTimestamp(),
    // Dá baixa no selo "A conferir" das inscrições em que os atletas declararam o pagamento
    // direto (`declaredPaidAt`). Confirmar é justamente o ato de dizer "o dinheiro caiu".
    paymentVerifiedByOrganizer: true,
    paymentVerifiedAt: FieldValue.serverTimestamp(),
    paymentVerifiedByUid: uid,
    ...(athleteUid ? {
      sharePaidUids: FieldValue.arrayUnion(athleteUid),
      organizerConfirmedShareUids: FieldValue.arrayUnion(athleteUid),
    } : {}),
    // Retrato do estado ANTES da baixa: é o que
    // `organizerRevertRegistrationPayment` usa para desfazer exatamente esta
    // escrita (parcela já paga pelo app, fila de espera, declaração do atleta)
    // em vez de jogar a inscrição num "pendente" genérico.
    ...(shouldCapturePaymentSnapshot(data) ?
      {[PAYMENT_SNAPSHOT_FIELD]: paymentSnapshotOf(data)} :
      {}),
    updatedAt: FieldValue.serverTimestamp(),
  });

  // Inscrição confirmada na baixa manual: nenhuma cobrança do gateway deve
  // sobreviver, senão o atleta ainda paga um QR que não tem mais o que creditar.
  await cancelOpenPixPendingCharges({
    registrationRef: ref,
    reason: PIX_CANCELLED_ORGANIZER_CONFIRMED,
  });

  // A baixa manual era o ÚNICO caminho de confirmação que não carimbava a
  // equipe: gravava `isPaid` e ia embora. Como o carimbo é o que dá `gender` e
  // o que põe a equipe nas listagens, todo time confirmado no balcão do
  // organizador nascia sem gênero e fora do Descobrir.
  if (teamId) {
    try {
      await markTeamRegistrationPaid(db, projectId, teamId);
    } catch (genderError) {
      logger.warn(
        `Falha ao carimbar pagamento da equipe ${teamId} (registration ${registrationId})`,
        genderError,
      );
    }
  }

  // Solo que pagou o total e ainda não tem parceiro: avisa para convidar
  // (o parceiro entra sem taxa) com deep link para o passo de parceiro.
  if (data.partnerPending === true) {
    try {
      const teamId = (data.teamId as string | undefined)?.trim() ?? "";
      const reservedUids = new Set<string>();
      if (teamId) {
        const teamSnap = await db
          .doc(`${artifactsTeamsPath(projectId)}/${teamId}`)
          .get();
        const team = teamSnap.data() ?? {};
        const memberUids = Array.isArray(team.memberUids) ? team.memberUids : [];
        for (const id of [...memberUids, team.player1Id, team.player2Id]) {
          if (typeof id === "string" && id.trim()) reservedUids.add(id.trim());
        }
      } else {
        // Solo novo (sem equipe): notifica o atleta da inscrição.
        const p1 = (data.player1Id as string | undefined)?.trim() ?? "";
        if (p1) reservedUids.add(p1);
      }
      const categoryId = (data.categoryId as string | undefined)?.trim() ?? "";
      const url =
        `/torneios/${tournamentId}/inscricao?registrationId=${registrationId}` +
        `&step=partner${categoryId ? `&categoryId=${encodeURIComponent(categoryId)}` : ""}`;
      await Promise.all(
        [...reservedUids].map((athleteUid) =>
          deliverNotificationToUser({
            userId: athleteUid,
            title: "Pagamento confirmado",
            body: "Vaga garantida! Convide seu parceiro — ele entra sem taxa.",
            type: "tournament_registration_partner_pending",
            data: {tournamentId, registrationId, url},
          }).catch(() => undefined),
        ),
      );
    } catch (notifyError) {
      logger.warn("Falha ao notificar convite de parceiro pós-confirmação", {
        registrationId,
        notifyError,
      });
    }
  } else {
    // Inscrição com elenco completo: avisa todos os atletas que o organizador
    // confirmou o pagamento — espelha o aviso que `organizerRevertRegistrationPayment`
    // já manda pro caminho inverso.
    try {
      const teamId = (data.teamId as string | undefined)?.trim() ?? "";
      const teamSnap = teamId ?
        await db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`).get() :
        null;
      const athleteUids = registrationAthleteUids(
        data,
        teamSnap?.exists ? teamSnap.data() : null,
      );
      // Mesma tela de compartilhamento pra onde o webhook do gateway já leva
      // quando o pagamento cai sozinho — a rota só monta essa tela se
      // tournamentName/categoryName vierem preenchidos, senão cai no wizard.
      const tournamentName = String(tournament.name || "Torneio");
      const categoryName = String(
        findCategory(tournament, categoryId)?.categoryName || categoryId || "Categoria",
      );
      const url =
        `/torneios/${tournamentId}/inscricao/sucesso?registrationId=${registrationId}` +
        `&tournamentName=${encodeURIComponent(tournamentName)}` +
        `&categoryName=${encodeURIComponent(categoryName)}`;
      await Promise.all(
        athleteUids.map((athleteUid) =>
          deliverNotificationToUser({
            userId: athleteUid,
            title: "Pagamento confirmado",
            body: "O organizador confirmou o pagamento da sua inscrição. Vaga garantida!",
            type: "tournament_registration_confirmed",
            data: {
              tournamentId,
              registrationId,
              url,
            },
          }).catch(() => undefined),
        ),
      );
    } catch (notifyError) {
      logger.warn("Falha ao notificar confirmação de pagamento", {
        registrationId,
        notifyError,
      });
    }
  }

  return {ok: true};
});

/**
 * Desfaz a baixa manual de pagamento — o organizador confirmou na dupla errada
 * e precisa voltar atrás.
 *
 * Só reverte o que ele mesmo lançou (`paymentMethod: organizer_direct`):
 * pagamento recebido pela plataforma tem dinheiro real do outro lado e sai por
 * estorno, não por edição de doc. A inscrição volta ao estado guardado na
 * confirmação (`paymentBeforeConfirm`) — pendente, "A conferir" ou fila —, e a
 * vaga NÃO é liberada: quem tira a dupla da categoria é a remoção.
 */
export const organizerRevertRegistrationPayment = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const registrationId = (request.data?.registrationId as string)?.trim();
  if (!registrationId) {
    throw new HttpsError("invalid-argument", "registrationId obrigatório");
  }
  // Opcional: desfaz a confirmação de UM atleta (estado parcial), em vez de
  // reverter a inscrição inteira.
  const athleteUid = (request.data?.athleteUid as string | undefined)?.trim() || null;

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const ref = db.doc(`${artifactsInscriptionsPath(projectId)}/${registrationId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Inscrição não encontrada");

  const data = snap.data() ?? {};
  const tournamentId = (data.tournamentId as string)?.trim();
  if (!tournamentId) throw new HttpsError("failed-precondition", "Torneio inválido");

  await assertCanManageTournament(db, uid, tournamentId);

  // A promovida não tem pagamento próprio (`paidAmount: 0`): o dinheiro está na do qualify.
  if (isPromotedRegistration(data)) {
    throw new HttpsError(
      "failed-precondition",
      PROMOTED_PAYMENT_REVERT_MESSAGE,
      {reason: QUALIFY_PROMOTED_REASON},
    );
  }

  if (athleteUid) {
    const shareBlock = shareRevertBlock(data, athleteUid);
    if (shareBlock) {
      throw new HttpsError(
        "failed-precondition",
        SHARE_REVERT_BLOCK_MESSAGE[shareBlock],
      );
    }
    await ref.update({
      sharePaidUids: FieldValue.arrayRemove(athleteUid),
      organizerConfirmedShareUids: FieldValue.arrayRemove(athleteUid),
      paymentRevertedAt: FieldValue.serverTimestamp(),
      paymentRevertedByUid: uid,
      updatedAt: FieldValue.serverTimestamp(),
    });
    // A baixa deste atleta apagou o prazo da vaga; desfazê-la sem devolver o
    // prazo deixaria a inscrição fora da varredura para sempre.
    if (shouldRestoreHoldAfterRevert(data)) {
      await refreshRegistrationHold(db, projectId, registrationId, {
        graceMinutes: REGISTRATION_HOLD_REVERT_GRACE_MINUTES,
      });
    }
    try {
      const tournament = await loadTournamentData(db, projectId, tournamentId);
      const body = buildPaymentRevertNotificationBody({
        tournamentName: String(tournament?.name ?? ""),
        outcome: "pending",
      });
      await deliverNotificationToUser({
        userId: athleteUid,
        title: "Pagamento revertido",
        body,
        type: "tournament_payment_reverted",
        data: {tournamentId, registrationId, url: `/torneios/${tournamentId}`},
      });
    } catch (notifyError) {
      logger.warn("Falha ao notificar reversão parcial de pagamento", {
        registrationId,
        athleteUid,
        notifyError,
      });
    }
    logger.info("Organizer reverted registration athlete share payment", {
      registrationId,
      tournamentId,
      uid,
      athleteUid,
    });
    return {ok: true, outcome: "pending"};
  }

  const block = paymentRevertBlock(data);
  if (block) {
    throw new HttpsError(
      "failed-precondition",
      PAYMENT_REVERT_BLOCK_MESSAGE[block],
    );
  }

  const plan = buildPaymentRevertPlan(data);
  await ref.update({
    ...plan.set,
    ...Object.fromEntries(
      plan.clear.map((field) => [field, FieldValue.delete()]),
    ),
    // Rastro de quem desfez: a inscrição continua viva, então cabe no próprio
    // doc (a remoção, que deleta, é que precisa de coleção de auditoria).
    paymentRevertedAt: FieldValue.serverTimestamp(),
    paymentRevertedByUid: uid,
    updatedAt: FieldValue.serverTimestamp(),
  });

  // Mesma dívida da confirmação: ela apagou o prazo da vaga, e sem devolvê-lo
  // a inscrição volta a "não paga" já imune à varredura. O recálculo relê o doc
  // JÁ revertido, então ele ainda pode concluir que não há prazo — a reversão
  // que devolveu a inscrição para a fila de espera, ou para um pagamento que
  // sobreviveu ao retrato, continua sem prazo, como deve.
  if (shouldRestoreHoldAfterRevert(data)) {
    await refreshRegistrationHold(db, projectId, registrationId, {
      graceMinutes: REGISTRATION_HOLD_REVERT_GRACE_MINUTES,
    });
  }

  // O atleta viu "Pago" e a inscrição volta a não paga: sem aviso ele só
  // descobre por acaso, abrindo o app.
  try {
    const teamId = (data.teamId as string | undefined)?.trim() ?? "";
    const teamSnap = teamId ?
      await db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`).get() :
      null;
    const athleteUids = registrationAthleteUids(
      data,
      teamSnap?.exists ? teamSnap.data() : null,
    );
    const tournament = await loadTournamentData(db, projectId, tournamentId);
    const body = buildPaymentRevertNotificationBody({
      tournamentName: String(tournament?.name ?? ""),
      outcome: plan.outcome,
    });
    await Promise.all(
      athleteUids.map((athleteUid) =>
        deliverNotificationToUser({
          userId: athleteUid,
          title: "Pagamento revertido",
          body,
          type: "tournament_payment_reverted",
          data: {
            tournamentId,
            registrationId,
            url: `/torneios/${tournamentId}`,
          },
        }).catch(() => undefined),
      ),
    );
  } catch (notifyError) {
    logger.warn("Falha ao notificar reversão de pagamento", {
      registrationId,
      notifyError,
    });
  }

  logger.info("Organizer reverted registration payment", {
    registrationId,
    tournamentId,
    uid,
    outcome: plan.outcome,
  });

  return {ok: true, outcome: plan.outcome};
});

export const organizerMoveToWaitlist = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const registrationId = (request.data?.registrationId as string)?.trim();
  if (!registrationId) {
    throw new HttpsError("invalid-argument", "registrationId obrigatório");
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const ref = db.doc(`${artifactsInscriptionsPath(projectId)}/${registrationId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Inscrição não encontrada");

  const tournamentId = (snap.data()?.tournamentId as string)?.trim();
  if (!tournamentId) throw new HttpsError("failed-precondition", "Torneio inválido");

  await assertCanManageTournament(db, uid, tournamentId);
  await ref.update({
    waitlist: true,
    // Fila de espera não ocupa vaga: sai da varredura de prazo.
    ...registrationHoldClearedFields(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return {ok: true};
});

// `secrets`: a remoção cancela cobranças PIX abertas no Asaas antes de apagar
// a inscrição — sem o segredo, `getAsaasApiKey()` lança e a remoção falha.
export const organizerRemoveFromCategory = onCall({
  region: CLIENT_FACING_REGIONS,
  secrets: asaasArenaSecrets,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const registrationId = (request.data?.registrationId as string)?.trim();
  if (!registrationId) {
    throw new HttpsError("invalid-argument", "registrationId obrigatório");
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const ref = db.doc(`${artifactsInscriptionsPath(projectId)}/${registrationId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Inscrição não encontrada");

  const data = snap.data() ?? {};
  const tournamentId = (data.tournamentId as string)?.trim();
  if (!tournamentId) throw new HttpsError("failed-precondition", "Torneio inválido");

  await assertCanManageTournament(db, uid, tournamentId);

  // Obrigatório: a inscrição é deletada logo abaixo, então este texto é a única
  // explicação que o atleta vai receber por perder a vaga.
  const description = parseRemovalDescription(request.data?.description);
  if (!description.ok) {
    throw new HttpsError("invalid-argument", description.message);
  }

  // Inscrição paga (inclui solo que pagou o total): registra/avisa reembolso.
  // Não há estorno automático — o organizador devolve manualmente o valor pago.
  const paidAmount = Number(data.paidAmount) || 0;
  const wasPaid = data.isPaid === true || paidAmount > 0;
  const refundAmount = paidAmount;

  const teamId = (data.teamId as string | undefined)?.trim() ?? "";
  const teamSnap = teamId
    ? await db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`).get()
    : null;
  // Inscrição sem `teamId` (solo novo) também tem atleta pra avisar: o helper
  // cai em player1Id/participantUids, coisa que a leitura só do team não fazia.
  const athleteUids = registrationAthleteUids(
    data,
    teamSnap?.exists ? teamSnap.data() : null,
  );

  // A equipe morre junto SÓ se for lixo de verdade. Esta remoção aceita
  // inscrição PAGA (calcula reembolso logo acima), e equipe que pagou tem
  // partida, ponto no ranking e perfil público — apagar o doc levaria tudo
  // isso junto e deixaria as partidas apontando pro nada.
  let deleteTeam = false;
  if (teamId) {
    const [teamRegsSnap, teamHasMatches] = await Promise.all([
      db
        .collection(artifactsInscriptionsPath(projectId))
        .where("teamId", "==", teamId)
        .get(),
      teamAppearsInAnyMatch(db, projectId, teamId),
    ]);
    const block = teamDeletionBlockReason({
      teamId,
      referencingRegistrationIds: teamRegsSnap.docs.map((d) => d.id),
      cancellingRegistrationId: registrationId,
      registration: data,
      team: teamSnap?.exists ? teamSnap.data() ?? null : null,
      teamHasMatches,
    });
    deleteTeam = block == null;
    if (block != null && block !== "noTeam") {
      logger.info("Equipe preservada na remoção pelo organizador", {
        registrationId, teamId, block,
      });
    }
  }

  // Contato do organizador vai junto na notificação: a inscrição morre aqui, e
  // com ela o acesso do atleta a `getTournamentOrganizerContact` (que exige
  // inscrição ativa). Sem isso ele lê o motivo e não tem a quem responder.
  const tournamentRef = db.doc(`tournaments/${tournamentId}`);
  const tournamentSnap = await tournamentRef.get();
  const tournament = (tournamentSnap.data() ?? {}) as Record<string, unknown>;
  const managerId = String(tournament.managerId ?? "").trim();
  const organizerContact = managerId
    ? organizerContactFromUser((await db.doc(`users/${managerId}`).get()).data() ?? {})
    : null;

  // Cobranças PIX abertas morrem ANTES de qualquer escrita (mesmo padrão do
  // cancelamento pelo atleta): se o Asaas falhar, a inscrição fica intacta e o
  // organizador tenta de novo. Sem isso a cobrança sobrevive ao doc e um
  // pagamento tardio cai como órfão no webhook — dinheiro sem inscrição.
  const pixPendingSnap = await ref.collection("pixPending").get();
  await cancelOpenPixChargesOrThrow({
    registrationId,
    pendingDocs: pixPendingSnap.docs,
  });

  // Auditoria antes do delete: sem ela a remoção pelo organizador não deixaria
  // rastro nenhum. Mesma coleção do "aprovar pedido de cancelamento".
  const batch = db.batch();
  const auditRef = db.collection("tournamentRegistrationCancellations").doc();
  batch.set(auditRef, {
    ...buildRegistrationCancellationAudit({
      registrationId,
      cancelledBy: uid,
      athleteUids,
      registration: data,
    }),
    cancelledAt: FieldValue.serverTimestamp(),
    removedByOrganizer: true,
    removalDescription: description.value,
  });
  // Subcoleção não morre com o pai: sem isso os `pixPending` ficariam órfãos.
  for (const doc of pixPendingSnap.docs) {
    batch.delete(doc.ref);
  }
  // A equipe morre junto — mesma regra do cancelamento pelo atleta
  // (`releaseRegistration`), que era o único caminho a fazer isso. Sem esta
  // linha a remoção pelo organizador apagava a inscrição e deixava o doc de
  // equipe para trás, sem dono e sem partida: era a maior fábrica de equipe
  // fantasma na listagem do app e do portal.
  if (deleteTeam) {
    batch.delete(db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`));
  }
  // Classificado do qualify saindo: a vaga que a promoção abriu volta, e a inscrição do
  // qualify vira desistente para a próxima sincronização não promovê-la de novo.
  if (isPromotedRegistration(data)) {
    const patch = promotedRemovalTournamentPatch({
      tournament,
      registration: data,
      occupiedAfterRemoval: await countOccupiedAfterRemoval(
        db, projectId, tournamentId, tournament, data, registrationId),
    });
    if (patch) {
      batch.set(tournamentRef, {...patch, updatedAt: FieldValue.serverTimestamp()}, {merge: true});
    }
  }
  batch.delete(ref);
  await batch.commit();

  // Inscrição do qualify saindo: a promovida dela sai junto (principal sem chave) ou vira
  // `qualifyDrift`. Falha aqui não desfaz a remoção, que já aconteceu.
  const removedCategoryId = String(data.categoryId ?? "").trim();
  if (removedCategoryId && isQualifyCategory(tournament, removedCategoryId)) {
    try {
      await syncQualifyPromotion(db, projectId, tournamentId, removedCategoryId);
    } catch (e) {
      logger.error("organizerRemoveFromCategory: falha ao sincronizar o qualify", {
        registrationId, tournamentId, categoryId: removedCategoryId, e,
      });
    }
  }

  await Promise.all(
    athleteUids.map((athleteUid) =>
      deliverNotificationToUser({
        userId: athleteUid,
        title: "Inscrição cancelada",
        body: buildRemovalNotificationBody({
          description: description.value,
          wasPaid,
          refundAmount,
          organizerPhone: organizerContact?.whatsappPhone,
        }),
        type: "tournament_registration_cancelled",
        data: {
          tournamentId,
          url: `/torneios/${tournamentId}`,
          // Guardado também cru pra uma futura ação "Falar no WhatsApp" no card
          // da notificação não depender de callable nenhuma.
          ...(organizerContact?.whatsappPhone
            ? {
              organizerName: organizerContact.name,
              organizerWhatsapp: organizerContact.whatsappPhone,
            }
            : {}),
        },
      }).catch(() => undefined),
    ),
  );

  logger.info("Organizer removed registration from category", {
    registrationId,
    tournamentId,
    uid,
    wasPaid,
  });

  return {ok: true, refundPending: wasPaid, refundAmount};
});

export const resendRegistrationPayment = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const registrationId = (request.data?.registrationId as string)?.trim();
  if (!registrationId) {
    throw new HttpsError("invalid-argument", "registrationId obrigatório");
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const ref = db.doc(`${artifactsInscriptionsPath(projectId)}/${registrationId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Inscrição não encontrada");

  const data = snap.data()!;
  const tournamentId = (data.tournamentId as string)?.trim();
  if (!tournamentId) throw new HttpsError("failed-precondition", "Torneio inválido");

  await assertCanManageTournament(db, uid, tournamentId);

  const teamId = (data.teamId as string)?.trim();
  if (!teamId) throw new HttpsError("failed-precondition", "Equipe inválida");

  const teamSnap = await db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`).get();
  const team = teamSnap.data();
  if (!team) throw new HttpsError("failed-precondition", "Equipe inválida");

  const categoryId = (data.categoryId as string)?.trim() ?? "";
  const sharePaidUids = sharePaidUidsFromRegistration(data);
  const athleteUids = [team.player1Id, team.player2Id]
    .map((id) => (typeof id === "string" ? id.trim() : ""))
    .filter((id, idx, arr) => id.length > 0 && arr.indexOf(id) === idx);
  const pendingUids = athleteUids.filter((id) => !sharePaidUids.includes(id));
  if (pendingUids.length === 0) {
    throw new HttpsError(
      "failed-precondition",
      "Todos os atletas desta inscrição já pagaram.",
    );
  }

  const paymentPath = tournamentRegistrationPaymentPath({
    tournamentId,
    registrationId,
    categoryId,
  });

  await Promise.all(
    pendingUids.map((athleteUid) =>
      deliverNotificationToUser({
        userId: athleteUid,
        title: "Cobrança de inscrição",
        body: "O organizador reenviou a cobrança da sua inscrição no torneio.",
        type: "tournament_payment_reminder",
        data: {
          tournamentId,
          registrationId,
          ...(categoryId ? {categoryId} : {}),
          url: paymentPath,
        },
        requireInteraction: true,
      }),
    ),
  );

  return {ok: true, notifiedCount: pendingUids.length};
});

export interface SendCategoryCommunicationInput {
  tournamentId: string;
  categoryId: string;
  message: string;
  audience?: string;
  sendPush?: boolean;
}

export async function sendCategoryCommunicationCore(
  db: Firestore,
  uid: string,
  input: SendCategoryCommunicationInput,
  projectId: string = getFirebaseProjectId(),
): Promise<{
  pushCount: number;
  pushNoChannel: number;
  pushFailed: number;
  whatsappLinks: Array<{teamId: string; links: string[]}>;
}> {
  const tournamentId = input.tournamentId?.trim();
  const categoryId = input.categoryId?.trim();
  const message = input.message?.trim();
  const audience = input.audience?.trim() || "all";
  const sendPush = input.sendPush !== false;

  if (!tournamentId || !categoryId || !message) {
    throw new HttpsError("invalid-argument", "Dados incompletos");
  }

  await assertCanManageTournament(db, uid, tournamentId);

  const inscriptionsSnap = await db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId)
    .get();

  const whatsappLinks: Array<{teamId: string; links: string[]}> = [];
  let pushSent = 0;
  let pushNoChannel = 0;
  let pushFailed = 0;

  for (const doc of inscriptionsSnap.docs) {
    const inscription = doc.data();
    const confirmed =
      inscription.isPaid === true && inscription.waitlist !== true;
    if (audience === "paid" && !confirmed) continue;
    if (audience === "pending" && confirmed) continue;

    const teamId = (inscription.teamId as string)?.trim() ?? "";

    // Elenco inteiro da inscrição: com equipe, `memberUids` cobre
    // trio/quarteto/quinteto (a dupla legada cai em player1/2); sem equipe
    // (reserva solo esperando dupla) o destinatário é o próprio inscrito.
    let team: Record<string, unknown> | null = null;
    if (teamId) {
      const teamSnap = await db
        .doc(`${artifactsTeamsPath(projectId)}/${teamId}`)
        .get();
      if (!teamSnap.exists) continue;
      team = teamSnap.data()!;
    }
    const playerIds = registrationAthleteUids(inscription, team);
    if (playerIds.length === 0) continue;

    const links: string[] = [];
    for (const playerId of playerIds) {
      const userSnap = await db.doc(`users/${playerId}`).get();
      const phone = (userSnap.data()?.phoneNumber as string)?.trim() ?? "";
      if (phone) {
        const waPhone = normalizePhoneForWhatsApp(phone);
        links.push(
          `https://wa.me/${waPhone}?text=${encodeURIComponent(message)}`,
        );
      }
      // O inbox in-app é gravado mesmo com o push desligado (`skipPush`):
      // sem isso o aviso não deixava rastro nenhum pro atleta, só o link de
      // WhatsApp na mão do organizador.
      const result = await deliverNotificationToUser({
        userId: playerId,
        title: "Mensagem do organizador",
        body: message.slice(0, 180),
        type: "tournament_communication",
        data: {tournamentId, categoryId, url: `/torneios/${tournamentId}`},
        requireInteraction: false,
        skipPush: !sendPush,
      });
      if (!sendPush) continue;
      if (result.sent > 0) pushSent++;
      else if (result.failed > 0) pushFailed++;
      else pushNoChannel++;
    }
    // Sem equipe a chave do destinatário é a própria inscrição — chave vazia
    // repetiria entre reservas solo e quebraria o `@for` do painel.
    whatsappLinks.push({teamId: teamId || doc.id, links});
  }

  try {
    await db.collection(`tournaments/${tournamentId}/categoryCommunications`).add({
      categoryId,
      message,
      audience,
      sendPush,
      pushCount: pushSent,
      pushNoChannel,
      pushFailed,
      createdAt: FieldValue.serverTimestamp(),
      createdBy: uid,
    });
  } catch (historyError) {
    logger.warn(
      `Histórico de comunicação falhou para tournament=${tournamentId}`,
      historyError,
    );
  }

  return {pushCount: pushSent, pushNoChannel, pushFailed, whatsappLinks};
}

export const sendCategoryCommunication = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  return sendCategoryCommunicationCore(getFirestore(), uid, {
    tournamentId: request.data?.tournamentId as string,
    categoryId: request.data?.categoryId as string,
    message: request.data?.message as string,
    audience: request.data?.audience as string,
    sendPush: request.data?.sendPush,
  });
});

export const closeTournamentRegistrations = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const tournamentId = (request.data?.tournamentId as string)?.trim();
  if (!tournamentId) {
    throw new HttpsError("invalid-argument", "tournamentId obrigatório");
  }

  const db = getFirestore();
  const tournament = await assertCanManageTournament(db, uid, tournamentId);
  const categories = ((tournament.categories as unknown[]) ?? []).map((item) => {
    if (typeof item !== "object" || item === null) return item;
    return {...(item as Record<string, unknown>), registrationClosed: true};
  });

  await db.doc(`tournaments/${tournamentId}`).update({
    listingStatus: "closed",
    categories,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return {ok: true};
});

/**
 * Desfaz o "Encerrar inscrições": torneio volta a `open` e as categorias perdem a trava
 * `registrationClosed` (que só o encerramento grava). Estender o prazo na edição não reabre
 * nada — o guard barra `closed` antes de olhar a data —, então este é o único caminho de volta.
 *
 * Recusa quando reabrir não adiantaria ou corromperia o evento: torneio fora de `closed`
 * (rascunho, cancelado, concluído, já aberto) e prazo de inscrição já vencido — aí o guard
 * continuaria recusando e o organizador acharia que reabriu. `status` só é tocado quando
 * espelha o `closed`, pra não pisar num estado que outro fluxo gravou ali.
 */
export async function reopenTournamentRegistrationsCore(
  db: Firestore,
  uid: string,
  tournamentIdRaw: string | undefined,
  now: Date = new Date(),
): Promise<{ok: true}> {
  const tournamentId = tournamentIdRaw?.trim();
  if (!tournamentId) {
    throw new HttpsError("invalid-argument", "tournamentId obrigatório");
  }

  const tournament = await assertCanManageTournament(db, uid, tournamentId);
  const norm = (raw: unknown) => String(raw ?? "").trim().toLowerCase();
  const listing = norm(tournament.listingStatus ?? tournament.status);
  if (listing !== "closed") {
    throw new HttpsError(
      "failed-precondition",
      "Só dá pra reabrir um torneio com inscrições encerradas.",
    );
  }

  const closesAt = tournament.registrationClosesAt;
  if (closesAt instanceof Timestamp && closesAt.toMillis() <= now.getTime()) {
    throw new HttpsError(
      "failed-precondition",
      "O prazo de inscrição já passou. Edite o torneio e estenda o prazo antes de reabrir.",
    );
  }

  const categories = ((tournament.categories as unknown[]) ?? []).map((item) => {
    if (typeof item !== "object" || item === null) return item;
    return {...(item as Record<string, unknown>), registrationClosed: false};
  });

  await db.doc(`tournaments/${tournamentId}`).update({
    listingStatus: "open",
    ...(norm(tournament.status) === "closed" ? {status: "open"} : {}),
    categories,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return {ok: true};
}

export const reopenTournamentRegistrations = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");
  return reopenTournamentRegistrationsCore(
    getFirestore(),
    uid,
    request.data?.tournamentId as string | undefined,
  );
});

/**
 * Inscrições fora da fila na categoria da inscrição removida, sem contar ela: é a ocupação
 * DEPOIS da remoção, o piso do teto que a promoção devolve.
 */
async function countOccupiedAfterRemoval(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  tournament: Record<string, unknown>,
  registration: Record<string, unknown>,
  registrationId: string,
): Promise<number> {
  // `in` aceita no máximo 10 valores; as chaves de uma categoria são 4 no pior caso.
  const keys = [...resolveCategoryMatchKeys(tournament, String(registration.categoryId ?? ""))]
    .slice(0, 10);
  if (keys.length === 0) return 0;
  const snap = await db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "in", keys)
    .get();
  return snap.docs.filter((doc) =>
    doc.id !== registrationId && doc.data()?.waitlist !== true).length;
}

/**
 * Avisa as duplas pagas de que o torneio foi cancelado (para buscarem o
 * reembolso). Resolve os times pagos -> uids dos atletas e entrega push+inbox.
 * Best-effort: falhas aqui não revertem o cancelamento já efetivado.
 */
async function notifyPaidTeamsOfCancellation(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  tournamentName: string,
  paidTeamIds: string[],
): Promise<void> {
  const uids = new Set<string>();
  for (const teamId of paidTeamIds) {
    const teamSnap = await db
      .doc(`${artifactsTeamsPath(projectId)}/${teamId}`)
      .get();
    const team = teamSnap.data() ?? {};
    for (const id of [team.player1Id, team.player2Id]) {
      if (typeof id === "string" && id.trim()) uids.add(id.trim());
    }
  }

  const body =
    `${tournamentName} foi cancelado pelo organizador. ` +
    "Procure o organizador para tratar do reembolso.";
  await Promise.all(
    [...uids].map((uid) =>
      deliverNotificationToUser({
        userId: uid,
        title: "Torneio cancelado",
        body,
        type: "tournament_cancelled",
        data: {tournamentId, url: `/torneios/${tournamentId}`},
      }),
    ),
  );
}

export const cancelTournament = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const tournamentId = (request.data?.tournamentId as string)?.trim();
  if (!tournamentId) {
    throw new HttpsError("invalid-argument", "tournamentId obrigatório");
  }

  const db = getFirestore();
  await assertCanManageTournament(db, uid, tournamentId);

  // Integridade financeira: não cancelar silenciosamente um torneio com
  // inscrições pagas — não há estorno automático, então o organizador precisa
  // confirmar (force) que vai reembolsar manualmente.
  const projectId = getFirebaseProjectId();
  const inscriptionsSnap = await db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .get();
  const paidCount = countPaidRegistrations(
    inscriptionsSnap.docs.map((d) => d.data()),
  );
  const force = request.data?.force === true;
  if (!canCancelTournament({paidCount, force})) {
    throw new HttpsError(
      "failed-precondition",
      `${paidCount} dupla(s) já pagaram a inscrição. Cancelar exige reembolso ` +
        "manual — confirme para prosseguir.",
      {reason: "has_paid_registrations", paidCount},
    );
  }

  const tournamentRef = db.doc(`tournaments/${tournamentId}`);
  await tournamentRef.update({
    listingStatus: "cancelled",
    cancelledAt: FieldValue.serverTimestamp(),
    refundsPending: paidCount > 0,
    paidRegistrationsAtCancel: paidCount,
    updatedAt: FieldValue.serverTimestamp(),
  });
  logger.info("Torneio cancelado pelo organizador", {
    tournamentId,
    uid,
    paidCount,
    force,
  });

  // Avisa as duplas pagas para buscarem o reembolso (best-effort).
  if (paidCount > 0) {
    try {
      const tournamentSnap = await tournamentRef.get();
      const tournamentName =
        typeof tournamentSnap.data()?.name === "string" ?
          (tournamentSnap.data()?.name as string) :
          "O torneio";
      const paidTeamIds = paidTeamIdsForCancellation(
        inscriptionsSnap.docs.map((d) => d.data()),
      );
      await notifyPaidTeamsOfCancellation(
        db,
        projectId,
        tournamentId,
        tournamentName,
        paidTeamIds,
      );
    } catch (e) {
      logger.error("cancelTournament: falha ao notificar duplas pagas", {
        tournamentId,
        e,
      });
    }
  }

  return {ok: true, paidCount};
});
