import {
  DEFAULT_KOB_CONFIG,
  isKingOfBeachFormat,
  kobCategoryOpsFrom,
  kobConfigFromRaw,
  type KobConfig,
  type KobFinalSnapshot,
  type KobGroupRoster,
} from '@nexago/king-of-beach';
import { parseTeamSizeField } from './team-size';
import { collection, doc, documentId, getDoc, getDocs, query, where, type Firestore } from 'firebase/firestore';

import { resolveRegistrationHoldMinutes } from '../tournaments/registration/registration-hold';
import { endOfDay } from '../tournaments/tournament-days';

/** `tournaments/{id}` (top-level, leitura pública) — espelha `TournamentDocumentMapper`
 *  (Flutter). Sem paginação: a coleção inteira é lida e filtrada/ordenada em memória (mesma
 *  escolha do app — "bounded query", não é uma tabela grande). */

function toDate(v: unknown): Date | null {
  const t = v as { toDate?: () => Date } | undefined;
  if (typeof t?.toDate === 'function') return t.toDate();
  if (typeof v === 'string') {
    const parsed = new Date(v);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
  }
  return null;
}

function optionalStr(v: unknown): string | null {
  return typeof v === 'string' && v.trim() ? v.trim() : null;
}

function numberOf(v: unknown): number | null {
  if (typeof v === 'number' && Number.isFinite(v)) return v;
  if (typeof v === 'string' && v.trim()) {
    const n = Number(v.replace(/[^\d.,-]/g, '').replace(',', '.'));
    return Number.isFinite(n) ? n : null;
  }
  return null;
}

export type TournamentGenderCat = 'M' | 'F' | 'Mix';

export interface TournamentPrize {
  position: number;
  value: number;
  label: string | null;
}

function prizesOf(raw: unknown): TournamentPrize[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .map((p) => {
      if (!p || typeof p !== 'object') return null;
      const o = p as Record<string, unknown>;
      const position = numberOf(o['position']);
      const value = numberOf(o['value']) ?? 0;
      if (position == null) return null;
      return { position, value, label: optionalStr(o['label']) };
    })
    .filter((p): p is TournamentPrize => p != null);
}

function genderCatOf(raw: unknown): TournamentGenderCat {
  const v = optionalStr(raw)?.toLowerCase() ?? '';
  if (v.includes('fem') || v === 'f') return 'F';
  if (v.includes('mist') || v.includes('mix')) return 'Mix';
  return 'M';
}

/** Rei/Rainha da Praia na categoria. Lido do doc do torneio, que NÃO é tempo real: serve de
 *  apoio às partidas (que são), nunca como a verdade sobre em que fase a categoria está. */
export interface KobCategoryPlan {
  /** Config efetiva da geração (`categoryOps[cat].bracketConfig`); antes dela, o plano do cadastro. */
  config: KobConfig;
  /** Grupos sorteados, na ordem de semeadura; vazio antes do sorteio. */
  groups: KobGroupRoster[];
  /** Quem a segunda fase recebeu, em ordem; `null` enquanto ela não foi montada. */
  stage2Qualified: string[] | null;
  final: KobFinalSnapshot | null;
}

function kobPlanOf(rawConfig: unknown, categoryOps: unknown, categoryId: string): KobCategoryPlan {
  const ops = kobCategoryOpsFrom(categoryOps, categoryId);
  return {
    config: ops?.config ?? kobConfigFromRaw(rawConfig) ?? { ...DEFAULT_KOB_CONFIG },
    groups: ops?.groups ?? [],
    stage2Qualified: ops?.stage2Qualified ?? null,
    final: ops?.final ?? null,
  };
}

export interface TournamentCategoryOffer {
  id: string;
  categoryName: string;
  entryFee: number;
  maxTeams: number;
  spotsLeft: number;
  level: string | null;
  /** Piso da categoria (nível mínimo exigido); `null` = sem piso, qualquer nível abaixo do teto entra. */
  minLevel: string | null;
  genderType: TournamentGenderCat;
  /** Categoria de EQUIPE nomeada (trio/quarteto/quinteto): 3–5. `null` = dupla clássica. */
  teamSize: number | null;
  /** Equipe sem restrição de gênero (`genderMode: 'free'`) — o `genderType` fica Mix só p/ exibição. */
  genderFree: boolean;
  /** Composição exata da equipe (misto): homens + mulheres = `teamSize`. `null` quando livre/dupla. */
  genderComposition: { men: number; women: number } | null;
  bracketFormat: string;
  registrationClosed: boolean;
  isCompleted: boolean;
  prizes: TournamentPrize[];
  qualifiersPerGroup: number;
  /** Modo "melhores campanhas" do grupos + mata-mata: passam as K melhores de UMA classificação
   *  geral entre todos os grupos, sem olhar a colocação no grupo. 0/ausente = por grupo. Com K > 0
   *  o `qualifiersPerGroup` é só um valor de compatibilidade do app antigo e NÃO vale pra exibição. */
  overallQualifiers?: number;
  /** Vagas extras do grupos + mata-mata ("2 por grupo + os 4 melhores 3ºs"): com X > 0, o
   *  `qualifiersPerGroup` (Q) é a colocação das vagas extras — passam 1…Q−1 de todo grupo e as X
   *  melhores Q-ésimas. 0/ausente = por grupo puro. Com `overallQualifiers` > 0 não vale. */
  extraQualifiers?: number;
  /** `'none' | 'top_only' | 'top' | 'full'` (cru do doc; herda da raiz — ver mapper). */
  uniformType: string | null;
  uniformNumberOnShirt: boolean;
  uniformNameOnShirt: boolean;
  uniformSizeOptionsTop: string[];
  uniformSizeOptionsShorts: string[];
  ageBand: string | null;
  ageRestrictionMode: string | null;
  ageMinYears: number | null;
  ageMaxYears: number | null;
  ageReference: string | null;
  /** Início da categoria (`startsAt`) definido pelo organizador, dentro do período do torneio.
   *  `null` = sem horário próprio (segue a agenda geral). */
  startsAt?: Date | null;
  /** Rei/Rainha da Praia: o plano e o que o servidor gravou ao montar cada fase. `null`/ausente
   *  em qualquer outro formato. */
  kob?: KobCategoryPlan | null;
}

function stringListOf(v: unknown): string[] {
  if (!Array.isArray(v)) return [];
  return v.map((s) => (typeof s === 'string' ? s.trim() : '')).filter((s) => s.length > 0);
}

/** Flags de uniforme da raiz do torneio (`uniformRequired`/`uniformNumberOnShirt`/`uniformNameOnShirt`). */
interface RootUniformFlags {
  required: boolean;
  numberOnShirt: boolean;
  nameOnShirt: boolean;
}

/** Configuração gravada na geração da chave/sorteio: o organizador pode mudar os classificados
 *  na tela Gerar chave, e o servidor grava em `categoryOps[cat].bracketConfig` sem tocar a
 *  categoria. Null = sem chave gerada. */
function bracketConfigOf(categoryOps: unknown, categoryId: string): Record<string, unknown> | null {
  if (!categoryOps || typeof categoryOps !== 'object') return null;
  const entry = (categoryOps as Record<string, unknown>)[categoryId];
  if (!entry || typeof entry !== 'object') return null;
  const config = (entry as Record<string, unknown>)['bracketConfig'];
  return config && typeof config === 'object' ? (config as Record<string, unknown>) : null;
}

function categoryOfferFromRaw(raw: unknown, rootUniform: RootUniformFlags, categoryOps: unknown): TournamentCategoryOffer | null {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  // Mesma ordem do Flutter (`id ?? categoryId ?? name`) — convites/inscrições gravam o id
  // resolvido pelo app, então o web precisa resolver igual pra casar a oferta.
  const id = optionalStr(o['id']) ?? optionalStr(o['categoryId']) ?? optionalStr(o['categoryName']) ?? optionalStr(o['name']);
  if (!id) return null;
  const maxTeams = numberOf(o['maxTeams']) ?? numberOf(o['spotsTotal']) ?? numberOf(o['capacity']) ?? 0;
  // Mesma ordem do servidor ao gerar a chave e do app: bracketConfig → categoria → 2.
  // Um `bracketConfig` sem o campo (KOTC não o usa) cai na categoria.
  const bracketConfig = bracketConfigOf(categoryOps, id);
  const qualifiers = numberOf(bracketConfig?.['qualifiersPerGroup']) ?? numberOf(o['qualifiersPerGroup']) ?? 2;
  // Melhores campanhas: com chave gerada vale só o `bracketConfig` (campo ausente ali = por
  // grupo, mesmo que a categoria tenha mudado depois); sem chave, o da categoria.
  const overallQualifiers = numberOf(bracketConfig ? bracketConfig['overallQualifiers'] : o['overallQualifiers']) ?? 0;
  // Vagas extras: mesma regra do servidor (`resolveExtraQualifiers`) — com chave gerada vale só o
  // `bracketConfig` (o servidor APAGA o campo de lá quando desligado, então ausente = sem vagas
  // extras); sem chave, o da categoria. Melhores campanhas vence: aí não há vaga extra.
  const extraQualifiersRaw = numberOf(bracketConfig ? bracketConfig['extraQualifiers'] : o['extraQualifiers']) ?? 0;
  const extraQualifiers =
    overallQualifiers <= 0 && Number.isInteger(extraQualifiersRaw) && extraQualifiersRaw > 0 ? extraQualifiersRaw : 0;
  const ageRestriction = o['ageRestriction'] && typeof o['ageRestriction'] === 'object' ? (o['ageRestriction'] as Record<string, unknown>) : null;

  // Herança (espelha `TournamentDocumentMapper._parseCategoryOffers`): categoria sem exigência
  // própria mas torneio com `uniformRequired` ⇒ vira `top_only` com as flags da raiz.
  let uniformType = optionalStr(o['uniformType']);
  let uniformNumberOnShirt = o['uniformNumberOnShirt'] === true;
  let uniformNameOnShirt = o['uniformNameOnShirt'] === true;
  const requiresOwnUniform = uniformType === 'top_only' || uniformType === 'top' || uniformType === 'full';
  if (!requiresOwnUniform && rootUniform.required) {
    uniformType = 'top_only';
    uniformNumberOnShirt = rootUniform.numberOnShirt;
    uniformNameOnShirt = rootUniform.nameOnShirt;
  }

  // Individual (1) ou equipe (trio/quarteto/quinteto) — gravados pelo portal do organizador.
  const teamSize = parseTeamSizeField(o['teamSize']);
  const bracketFormat = optionalStr(o['bracketFormat']) ?? 'single elimination';
  const compositionRaw = o['genderComposition'] && typeof o['genderComposition'] === 'object' ? (o['genderComposition'] as Record<string, unknown>) : null;
  const men = numberOf(compositionRaw?.['men']);
  const women = numberOf(compositionRaw?.['women']);
  const isTeam = teamSize != null && teamSize >= 3;
  const genderFree = isTeam && optionalStr(o['genderMode']) === 'free';
  const genderComposition =
    isTeam && !genderFree && men != null && women != null && men + women === teamSize ? { men, women } : null;

  return {
    id,
    categoryName: optionalStr(o['categoryName']) ?? optionalStr(o['name']) ?? id,
    entryFee: numberOf(o['entryFee']) ?? 0,
    maxTeams,
    spotsLeft: numberOf(o['spotsLeft']) ?? maxTeams,
    level: optionalStr(o['level']),
    minLevel: optionalStr(o['minLevel']),
    genderType: genderCatOf(o['genderType']),
    teamSize,
    genderFree,
    genderComposition,
    bracketFormat,
    registrationClosed: o['registrationClosed'] === true,
    isCompleted: o['isCompleted'] === true,
    prizes: prizesOf(o['prizes']),
    qualifiersPerGroup: Math.min(99, Math.max(1, qualifiers)),
    overallQualifiers: Math.max(0, overallQualifiers),
    extraQualifiers,
    uniformType,
    uniformNumberOnShirt,
    uniformNameOnShirt,
    uniformSizeOptionsTop: stringListOf(o['uniformSizeOptionsTop']),
    uniformSizeOptionsShorts: stringListOf(o['uniformSizeOptionsShorts']),
    ageBand: optionalStr(o['ageBand']),
    ageRestrictionMode: optionalStr(ageRestriction?.['mode']),
    ageMinYears: numberOf(ageRestriction?.['minAge']),
    ageMaxYears: numberOf(ageRestriction?.['maxAge']),
    ageReference: optionalStr(ageRestriction?.['reference']),
    startsAt: toDate(o['startsAt']),
    kob: isKingOfBeachFormat(bracketFormat) ? kobPlanOf(o['kobConfig'], categoryOps, id) : null,
  };
}

// ── Categoria de equipe (trio/quarteto/quinteto) — helpers de exibição ────────

export function isTeamCategoryOffer(category: Pick<TournamentCategoryOffer, 'teamSize'>): boolean {
  return category.teamSize != null && category.teamSize >= 3;
}

/** Categoria individual (`teamSize: 1`): inscrição só do atleta, sem parceiro. */
export function isIndividualCategoryOffer(category: Pick<TournamentCategoryOffer, 'teamSize'>): boolean {
  return category.teamSize === 1;
}

/** "Dupla" / "Trio" / "Quarteto" / "Quinteto" — pill de formato da categoria. */
export function categoryFormatLabel(category: Pick<TournamentCategoryOffer, 'teamSize'>): string {
  switch (category.teamSize) {
    case 1:
      return 'Individual';
    case 3:
      return 'Trio';
    case 4:
      return 'Quarteto';
    case 5:
      return 'Quinteto';
    default:
      return 'Dupla';
  }
}

/** Unidade das vagas: "duplas" ou "equipes". */
export function categoryUnitLabel(category: Pick<TournamentCategoryOffer, 'teamSize'>): string {
  if (category.teamSize === 1) return 'atletas';
  return isTeamCategoryOffer(category) ? 'equipes' : 'duplas';
}

export function categoryUnitSingular(category: Pick<TournamentCategoryOffer, 'teamSize'>): string {
  if (category.teamSize === 1) return 'atleta';
  return isTeamCategoryOffer(category) ? 'equipe' : 'dupla';
}

/** Chamada do botão de inscrição do torneio. Só fala em "dupla" (ou "equipe") quando TODAS as
 *  categorias abertas são disso; com categoria individual no meio (Rei/Rainha da Praia incluso),
 *  o texto fica neutro — o atleta dali não tem dupla nenhuma para inscrever. */
export function registrationCtaLabelOf(openCategories: readonly Pick<TournamentCategoryOffer, 'teamSize'>[]): string {
  const units = new Set(openCategories.map(categoryUnitSingular));
  if (units.size === 1 && units.has('dupla')) return 'Inscrever minha dupla';
  if (units.size === 1 && units.has('equipe')) return 'Inscrever minha equipe';
  return 'Fazer minha inscrição';
}

/** Detalhe de gênero da equipe: "Livre" (sem restrição) ou "2H + 2M" (composição mista). */
export function categoryGenderDetail(category: Pick<TournamentCategoryOffer, 'teamSize' | 'genderFree' | 'genderComposition'>): string | null {
  if (category.teamSize == null) return null;
  if (category.genderFree) return 'Livre';
  const comp = category.genderComposition;
  if (comp && comp.men > 0 && comp.women > 0) return `${comp.men}H + ${comp.women}M`;
  return null;
}

/** `scheduled|open|bracketsReady|almostFull|live|completed|ended` — espelha
 *  `listingStatusFromRaw`/`resolveListingStatus` (Flutter), colapsado pra 4 estados na UI. */
export type TournamentRawStatus = 'scheduled' | 'open' | 'bracketsReady' | 'almostFull' | 'live' | 'completed' | 'ended';
export type TournamentListingStatus = 'open' | 'almost_full' | 'live' | 'ended';

function rawStatusFromString(raw: string | null): TournamentRawStatus | null {
  const v = raw?.toLowerCase().trim() ?? '';
  if (!v) return null;
  if (v.includes('draft') || v.includes('programado')) return 'scheduled';
  if (v.includes('cancel')) return 'ended';
  if (v.includes('closed') || v.includes('inscri') && v.includes('encerr')) return 'bracketsReady';
  if (v.includes('brackets ready') || v.includes('chaves prontas')) return 'bracketsReady';
  if (v.includes('almost') || v.includes('quase lotado')) return 'almostFull';
  if (v.includes('progress') || v.includes('andamento') || v === 'live' || v.includes('ao vivo')) return 'live';
  if (v.includes('completed') || v.includes('conclu')) return 'completed';
  if (v.includes('ended') || v.includes('encerrado') || v.includes('finalizado')) return 'ended';
  if (v.includes('open') || v.includes('aberta')) return 'open';
  return null;
}

export interface TournamentSummary {
  id: string;
  name: string;
  city: string;
  location: string;
  locationAddress: string | null;
  dateLabel: string | null;
  startAt: Date | null;
  endAt: Date | null;
  format: 'Dupla' | 'Individual';
  capacity: number;
  enrolledCount: number;
  featured: boolean;
  liveMatchesNow: number;
  rawStatus: TournamentRawStatus | null;
  /** Cancelado pelo organizador (`cancelTournament` grava `listingStatus: 'cancelled'`). O
   *  `rawStatus` colapsa cancelado em `ended`, então quem precisa da distinção — o painel, que
   *  esconde a inscrição de um torneio que não vai acontecer — lê esta flag. */
  isCancelled: boolean;
  /** Rascunho ou cancelado — some da listagem pública mas o `rawStatus` colapsado não distingue
   *  "cancelado" de "encerrado" (`isPubliclyListedTournament`). */
  isDraftOrCancelled: boolean;
  leagueId: string | null;
  leagueStageId: string | null;
  leagueStageOrder: number | null;
  leagueStageName: string | null;
  coverUrl: string | null;
  managerId: string | null;
  regulationsText: string | null;
  sport: string | null;
  paymentMode: 'appPixCard' | 'directWithOrganizer';
  /** Formas aceitas no pagamento pelo app (`onlinePaymentMethods`): só Pix, só cartão ou as duas.
   *  Ausente = as duas — ver `tournamentOnlinePaymentMethods`. */
  onlinePaymentMethods?: ReadonlyArray<OnlinePaymentMethod>;
  organizerPix: { key: string; keyType: string; recipientName: string; city: string } | null;
  waitlistEnabled: boolean;
  /** Torneio sem inscrição individual: em categoria de DUPLA a vaga só nasce quando o parceiro
   *  aceita o convite. A trava real é da CF `registerSoloTournament`; aqui o portal só deixa de
   *  oferecer o caminho da reserva solo. */
  requireFormedPair: boolean;
  /** O atleta vê a lista de equipes inscritas (aba Equipes). Decisão do organizador; campo
   *  AUSENTE vale `true` — ver `enrolledTeamsVisibleOf`. */
  enrolledTeamsVisible: boolean;
  /** Tempo técnico automático no 21º ponto (opção do wizard, só vôlei de praia): a mesa abre o
   *  minuto sozinha quando a soma do set chega a 21. Ausente = desligado. */
  autoTechnicalTimeout?: boolean;
  /** Minutos de garantia da vaga após o elenco fechar — default 30 quando ausente. */
  registrationHoldMinutes: number;
  /** Instante em que as inscrições abrem (`registrationOpensAt` no doc). Antes dele a CF
   *  recusa inscrição mesmo com o torneio publicado como `open`. */
  registrationOpensAt: Date | null;
  /** Instante em que as inscrições FECHAM (`registrationClosesAt` no doc). Depois dele a CF
   *  recusa qualquer inscrição (`assertTournamentAcceptsRegistration`), então o portal aplica
   *  o prazo no passo 1 em vez de deixar a recusa aparecer três telas adiante. Campo opcional
   *  — sem backfill, e `null` significa "sem prazo", nunca "encerrado". */
  registrationClosesAt: Date | null;
  tournamentPrizes: TournamentPrize[];
  categories: TournamentCategoryOffer[];
}

/** O organizador expõe o roster? Campo AUSENTE = VISÍVEL: a lista existia antes da flag, e
 *  torneio já criado não pode perdê-la porque ninguém marcou uma caixa nova. Só o `false`
 *  explícito esconde. */
export type OnlinePaymentMethod = 'pix' | 'card';

/**
 * Formas aceitas no pagamento pelo app (`tournaments.onlinePaymentMethods`). Espelho de
 * `tournamentOnlinePaymentMethods` (functions/src/tournament-registration-pix-helpers.ts): ausente,
 * vazio ou fora do contrato = as duas — todo o acervo anterior à escolha.
 */
export function tournamentOnlinePaymentMethods(raw: unknown): OnlinePaymentMethod[] {
  if (!Array.isArray(raw)) return ['pix', 'card'];
  const methods = (['pix', 'card'] as const).filter((m) => raw.includes(m));
  return methods.length > 0 ? [...methods] : ['pix', 'card'];
}

export function enrolledTeamsVisibleOf(data: Record<string, unknown>): boolean {
  return data['enrolledTeamsVisible'] !== false;
}

export function organizerPixOf(raw: unknown): TournamentSummary['organizerPix'] {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  const key = optionalStr(o['key']);
  if (!key) return null;
  return {
    key,
    // Vazio (não `'random'`): o wizard do organizador não pergunta o tipo da
    // chave, então sem isso `resolveKeyKind` (pix-brcode.ts) nunca cai no
    // auto-detect por formato e trata telefone/CPF/CNPJ como EVP aleatória.
    keyType: optionalStr(o['keyType']) ?? '',
    recipientName: optionalStr(o['recipientName']) ?? '',
    city: optionalStr(o['city']) ?? '',
  };
}

/** Status bruto do doc (`listingStatus`, com `status` como fallback), minúsculo. */
function rawStatusStringOf(data: Record<string, unknown>): string {
  return (optionalStr(data['listingStatus']) ?? optionalStr(data['status']) ?? '').toLowerCase();
}

/** Rascunho ou cancelado. `cancelled`/`canceled`/`cancelado`/`cancelada` — todo o vocabulário
 *  aceito pelo backend (`tournament-registration-guards`) contém "cancel". */
function isDraftOrCancelledStatus(statusRaw: string): boolean {
  return statusRaw.includes('draft') || statusRaw.includes('programado') || statusRaw.includes('cancel');
}

/** Exportado para o perfil do organizador, que lê os torneios dele por `managerId`. */
export function tournamentSummaryFromDoc(id: string, data: Record<string, unknown>): TournamentSummary {
  const rootUniform: RootUniformFlags = {
    required: data['uniformRequired'] === true,
    numberOnShirt: data['uniformNumberOnShirt'] === true,
    nameOnShirt: data['uniformNameOnShirt'] === true,
  };
  const categories = Array.isArray(data['categories'])
    ? data['categories'].map((c) => categoryOfferFromRaw(c, rootUniform, data['categoryOps'])).filter((c): c is TournamentCategoryOffer => c != null)
    : [];
  const capacity = numberOf(data['capacity']) || categories.reduce((sum, c) => sum + c.maxTeams, 0);
  const statusRaw = rawStatusStringOf(data);
  const isCancelled = statusRaw.includes('cancel');
  return {
    id,
    name: optionalStr(data['name']) ?? 'Torneio',
    city: optionalStr(data['city']) ?? '',
    location: optionalStr(data['locationName']) ?? optionalStr(data['location']) ?? optionalStr(data['venueName']) ?? '',
    locationAddress: optionalStr(data['locationAddress']),
    dateLabel: optionalStr(data['dateLabel']),
    startAt: toDate(data['startAt']) ?? toDate(data['startDate']),
    endAt: toDate(data['endAt']) ?? toDate(data['endDate']),
    // "Individual" só quando TODAS as categorias são individuais: um torneio de tênis com
    // simples e duplas não pode se anunciar como individual.
    format: categories.length > 0
      ? (categories.every((c) => c.teamSize === 1) ? 'Individual' : 'Dupla')
      : optionalStr(data['format'])?.toLowerCase().includes('individual') ? 'Individual' : 'Dupla',
    capacity,
    enrolledCount: numberOf(data['enrolledCount']) ?? 0,
    featured: data['featured'] === true,
    liveMatchesNow: numberOf(data['liveMatchesNow']) ?? 0,
    rawStatus: rawStatusFromString(statusRaw),
    isCancelled,
    isDraftOrCancelled: isDraftOrCancelledStatus(statusRaw),
    leagueId: optionalStr(data['leagueId']),
    leagueStageId: optionalStr(data['leagueStageId']),
    leagueStageOrder: numberOf(data['leagueStageOrder']),
    leagueStageName: optionalStr(data['leagueStageName']),
    coverUrl: optionalStr(data['coverUrl']) ?? optionalStr(data['imageUrl']) ?? optionalStr(data['coverImageUrl']) ?? optionalStr(data['posterUrl']) ?? optionalStr(data['thumbnailUrl']),
    managerId: optionalStr(data['managerId']),
    regulationsText: optionalStr(data['regulationsText']),
    sport: optionalStr(data['sport']),
    paymentMode: optionalStr(data['paymentMode']) === 'directWithOrganizer' ? 'directWithOrganizer' : 'appPixCard',
    onlinePaymentMethods: tournamentOnlinePaymentMethods(data['onlinePaymentMethods']),
    organizerPix: organizerPixOf(data['organizerPix']),
    waitlistEnabled: data['waitlistEnabled'] !== false,
    requireFormedPair: data['requireFormedPair'] === true,
    enrolledTeamsVisible: enrolledTeamsVisibleOf(data),
    autoTechnicalTimeout: data['autoTechnicalTimeout'] === true,
    registrationHoldMinutes: resolveRegistrationHoldMinutes(data),
    registrationOpensAt: toDate(data['registrationOpensAt']),
    registrationClosesAt: toDate(data['registrationClosesAt']),
    tournamentPrizes: prizesOf(data['prizes']),
    categories,
  };
}

/** Espelha `resolveListingStatus` (Flutter), colapsado pros 4 estados que a UI usa:
 *  `scheduled`→open (com `registrationOpensAt`), `bracketsReady`→almost_full (inscrição
 *  fechada, ainda não é o dia), `completed`→ended. */
export function tournamentListingStatus(t: Pick<TournamentSummary, 'startAt' | 'endAt' | 'rawStatus' | 'liveMatchesNow' | 'enrolledCount' | 'capacity'>, now = new Date()): TournamentListingStatus {
  const raw = resolveTournamentRawStatus(t, now);
  switch (raw) {
    case 'scheduled':
    case 'open':
      return 'open';
    case 'bracketsReady':
    case 'almostFull':
      return 'almost_full';
    case 'live':
      return 'live';
    case 'completed':
    case 'ended':
      return 'ended';
  }
}

function resolveTournamentRawStatus(
  t: Pick<TournamentSummary, 'startAt' | 'endAt' | 'rawStatus' | 'liveMatchesNow' | 'enrolledCount' | 'capacity'>,
  now: Date,
): TournamentRawStatus {
  if (t.rawStatus === 'completed' || t.rawStatus === 'ended') return t.rawStatus;
  if (t.liveMatchesNow > 0) return 'live';
  // `endAt`/`startAt` são só data (meia-noite): o torneio acaba no FIM do último dia. Comparar
  // com a meia-noite dava o evento por encerrado às 00:00 do próprio dia — e com ele a inscrição.
  const lastDay = t.endAt ?? t.startAt;
  const end = lastDay ? endOfDay(lastDay) : null;
  if (t.rawStatus === 'live') return end && now > end ? 'completed' : 'live';
  if (end && now > end) return 'completed';
  if (t.startAt) {
    const sameDay = now.toDateString() === t.startAt.toDateString();
    if (sameDay && (t.rawStatus === 'open' || t.rawStatus === 'almostFull')) return 'live';
  }
  if (t.rawStatus) return t.rawStatus;
  const spotsLeft = t.capacity - t.enrolledCount;
  if (spotsLeft <= 0) return 'completed';
  if (spotsLeft <= 5) return 'almostFull';
  if (t.startAt && t.startAt.getTime() - now.getTime() < 2 * 60 * 60_000 && t.startAt.getTime() - now.getTime() > 0) return 'live';
  return 'open';
}

/** Campos do torneio que decidem se uma categoria ainda aceita dupla. */
export type RegistrationTournamentFields = Pick<
  TournamentSummary,
  'startAt' | 'endAt' | 'rawStatus' | 'liveMatchesNow' | 'enrolledCount' | 'capacity' | 'waitlistEnabled' | 'registrationOpensAt'
>;

/**
 * A categoria ainda aceita uma dupla nova — por inscrição direta ou lista de espera?
 *
 * Independe de quem está olhando: é a oferta em si. Quem já está inscrito continua vendo a
 * própria inscrição, mas isso não muda o fato de a categoria estar aberta ou fechada.
 *
 * `spotsLeft` vem de fora porque a contagem fresca mora em `inscriptions`
 * (`fetchCategoryEnrolledCounts`), não no `spotsLeft` do doc do torneio.
 */
export function categoryAcceptsRegistration(
  t: RegistrationTournamentFields,
  cat: Pick<TournamentCategoryOffer, 'isCompleted' | 'registrationClosed'>,
  spotsLeft: number,
  now = new Date(),
): boolean {
  if (cat.isCompleted || cat.registrationClosed) return false;
  // Espelha o guard da CF (`assertTournamentAcceptsRegistration`): antes de
  // `registrationOpensAt` o servidor recusa, mesmo com o torneio `open`.
  if (t.registrationOpensAt && t.registrationOpensAt.getTime() > now.getTime()) return false;
  if (tournamentListingStatus(t, now) === 'ended') return false;
  return spotsLeft > 0 || t.waitlistEnabled;
}

/** Instante em que as inscrições abrem: o campo real do doc quando o organizador o gravou;
 *  sem ele, torneio `scheduled` continua caindo na data de início como antes. */
export function registrationOpensAt(
  t: Pick<TournamentSummary, 'rawStatus' | 'startAt' | 'registrationOpensAt'>,
): Date | null {
  if (t.registrationOpensAt) return t.registrationOpensAt;
  return t.rawStatus === 'scheduled' ? t.startAt : null;
}

/** "05/09 às 10:00" — parede local do instante de abertura, para CTAs e avisos. */
export function registrationOpensLabel(d: Date): string {
  const two = (v: number) => String(v).padStart(2, '0');
  return `${two(d.getDate())}/${two(d.getMonth() + 1)} às ${two(d.getHours())}:${two(d.getMinutes())}`;
}

const SHORT_WEEKDAYS = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
const SHORT_MONTHS = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];

/** "qua, 08 jul · 23h59" — parede LOCAL do instante gravado em `registrationClosesAt`, mesmo
 *  formato de `tournamentRegistrationClosesLabel` no app. Formatar o instante cru (UTC)
 *  adiantaria 3h no Brasil. */
export function registrationClosesLabel(d: Date): string {
  const two = (v: number) => String(v).padStart(2, '0');
  return `${SHORT_WEEKDAYS[d.getDay()]}, ${two(d.getDate())} ${SHORT_MONTHS[d.getMonth()]} · ${two(d.getHours())}h${two(d.getMinutes())}`;
}

/** O torneio já acabou pra quem opera: finalizado/concluído pelo organizador ou cancelado.
 *  Só o status **gravado** conta — nada de `resolveTournamentRawStatus`, que deriva "acabou"
 *  do `endAt`: um evento que fura o horário previsto sumiria da mesa no meio da rodada. */
export function tournamentIsFinishedOrCancelled(t: Pick<TournamentSummary, 'rawStatus' | 'isCancelled'>): boolean {
  return t.isCancelled || t.rawStatus === 'completed' || t.rawStatus === 'ended';
}

/**
 * Torneio visível na listagem pública do portal (busca/Competir): nem rascunho/cancelado, nem
 * publicado "por link".
 *
 * `visibility: 'linkOnly'` some da listagem mas continua abrindo pelo link direto e aceitando
 * inscrição — a visibilidade nunca foi uma trava de inscrição, só de vitrine. Doc **sem** o
 * campo é anterior ao seletor de visibilidade (jun/2026) e segue listado: o site é estrito e
 * trata a ausência como link-only, mas aqui a mesma regra sumiria com todo o histórico.
 */
export function isPubliclyListedTournamentDoc(data: Record<string, unknown>): boolean {
  if (isDraftOrCancelledStatus(rawStatusStringOf(data))) return false;
  return data['visibility'] !== 'linkOnly';
}

export async function fetchAllTournaments(db: Firestore): Promise<TournamentSummary[]> {
  const snap = await getDocs(collection(db, 'tournaments'));
  return snap.docs
    .map((d) => ({ id: d.id, data: d.data() as Record<string, unknown> }))
    .filter(({ data }) => isPubliclyListedTournamentDoc(data))
    .map(({ id, data }) => tournamentSummaryFromDoc(id, data));
}

export async function fetchTournament(db: Firestore, id: string): Promise<TournamentSummary | null> {
  const snap = await getDoc(doc(db, 'tournaments', id));
  if (!snap.exists()) return null;
  return tournamentSummaryFromDoc(snap.id, snap.data() as Record<string, unknown>);
}

export async function fetchTournamentSummariesByIds(db: Firestore, ids: readonly string[]): Promise<Map<string, TournamentSummary>> {
  const unique = [...new Set(ids.filter((id) => id.trim().length > 0))];
  const result = new Map<string, TournamentSummary>();
  if (unique.length === 0) return result;

  const chunkPromises: Promise<void>[] = [];
  for (let i = 0; i < unique.length; i += 10) {
    const chunk = unique.slice(i, i + 10);
    chunkPromises.push(
      getDocs(query(collection(db, 'tournaments'), where(documentId(), 'in', chunk))).then((snap) => {
        for (const d of snap.docs) result.set(d.id, tournamentSummaryFromDoc(d.id, d.data() as Record<string, unknown>));
      }),
    );
  }
  await Promise.all(chunkPromises);
  return result;
}

export async function fetchTournamentNamesByIds(db: Firestore, ids: readonly string[]): Promise<Map<string, string>> {
  const summaries = await fetchTournamentSummariesByIds(db, ids);
  const result = new Map<string, string>();
  for (const [id, s] of summaries) result.set(id, s.name);
  return result;
}

/** Contagem de inscritos por categoria vinda de `inscriptions` (mais fresca que `spotsLeft` do
 *  doc do torneio, que pode estar desatualizado) — espelha `categoryEnrolledCount`. */
export async function fetchCategoryEnrolledCounts(db: Firestore, projectId: string, tournamentId: string): Promise<Map<string, number>> {
  const snap = await getDocs(query(collection(db, 'artifacts', projectId, 'public', 'data', 'inscriptions'), where('tournamentId', '==', tournamentId)));
  const counts = new Map<string, number>();
  for (const d of snap.docs) {
    const categoryId = optionalStr((d.data() as Record<string, unknown>)['categoryId']);
    if (!categoryId) continue;
    counts.set(categoryId, (counts.get(categoryId) ?? 0) + 1);
  }
  return counts;
}

/** Inscritos por torneio, para telas de lista (o card do Competir) — mesma fonte de
 *  `fetchCategoryEnrolledCounts`, agrupada por torneio em vez de por categoria. O
 *  `enrolledCount` do doc do torneio não serve: nasce `0` e nunca é incrementado. `in` aceita
 *  10 valores por consulta, então vai em blocos (igual `fetchTournamentSummariesByIds`). */
export async function fetchEnrolledCountsByTournament(
  db: Firestore,
  projectId: string,
  tournamentIds: readonly string[],
): Promise<Map<string, number>> {
  const unique = [...new Set(tournamentIds.filter((id) => id.trim().length > 0))];
  const counts = new Map<string, number>();
  if (unique.length === 0) return counts;

  const chunkPromises: Promise<void>[] = [];
  for (let i = 0; i < unique.length; i += 10) {
    const chunk = unique.slice(i, i + 10);
    chunkPromises.push(
      getDocs(
        query(collection(db, 'artifacts', projectId, 'public', 'data', 'inscriptions'), where('tournamentId', 'in', chunk)),
      ).then((snap) => {
        for (const d of snap.docs) {
          const tid = optionalStr((d.data() as Record<string, unknown>)['tournamentId']);
          if (tid) counts.set(tid, (counts.get(tid) ?? 0) + 1);
        }
      }),
    );
  }
  await Promise.all(chunkPromises);
  return counts;
}

export function tournamentIsLive(t: Pick<TournamentSummary, 'startAt' | 'endAt' | 'rawStatus' | 'liveMatchesNow' | 'enrolledCount' | 'capacity'>, now = new Date()): boolean {
  return tournamentListingStatus(t, now) === 'live';
}

export function tournamentIsCompleted(t: Pick<TournamentSummary, 'startAt' | 'endAt' | 'rawStatus' | 'liveMatchesNow' | 'enrolledCount' | 'capacity'>, now = new Date()): boolean {
  return tournamentListingStatus(t, now) === 'ended';
}
