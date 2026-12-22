import { tournamentLiveStreamOf } from '@nexago/live-stream';
import { parseTeamSizeField } from './team-size';
import {
  collection,
  doc,
  endAt,
  getDoc,
  getDocs,
  limit,
  onSnapshot,
  orderBy,
  query,
  runTransaction,
  startAfter,
  startAt,
  updateDoc,
  where,
  type DocumentData,
  type QueryDocumentSnapshot,
  type Unsubscribe,
} from 'firebase/firestore';
import { deleteObject, getDownloadURL, ref, uploadBytes } from 'firebase/storage';
import { scoringProfileFromRaw, sportLabel } from '@nexago/sports';
import { organizerFirestore } from './firestore';
import { organizerStorage } from './storage';
import { collectedFromDoc } from './tournament-collected';
import { isKingOfBeachCategory, KING_OF_BEACH_FORMAT, kobCategoryOpsFrom, kobConfigFromRaw } from './kob-category';
import { kocClampMaxPerRound, parseKocPhases, type KocPhaseSpec } from './koc-phase-plan';
import { qualifyLinksFromRaw } from './qualify-link';
import { roleFromStaffMirror } from './tournament-role';
import type { TournamentPaymentMode } from './tournament-create.model';
import type {
  OrganizerMatchOpsConfig,
  OrganizerTournament,
  OrganizerTournamentCategory,
  OrganizerTournamentSponsor,
  OrganizerTournamentStatus,
  TelaoConfig,
  TournamentRole,
} from './tournament.model';

/** `tournaments/{id}` (top-level, leitura pública, espelha `TournamentDocumentMapper`/
 *  `tournament_create_mapper.dart` + `league_stage_tournament_factory.dart`) filtrado por
 *  `managerId == uid` — mesmo campo que `OrganizerTournamentsRepository.watchManagedTournaments`
 *  (Flutter) usa — mais os torneios em que o uid é gestor da equipe (espelho
 *  `users/{uid}/tournamentStaff`). Sem paginação, ordena em memória por `startAt` desc. */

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

function categoryGenderFromRaw(raw: unknown): 'male' | 'female' | 'mixed' | null {
  const v = optionalStr(raw)?.toLowerCase() ?? '';
  if (v === 'female' || v === 'fem' || v === 'feminino') return 'female';
  if (v === 'mixed' || v === 'misto') return 'mixed';
  if (v === 'male' || v === 'masc' || v === 'masculino') return 'male';
  return null;
}

function numberOf(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
}

function stringListOf(v: unknown): string[] {
  if (!Array.isArray(v)) return [];
  return v.map((s) => (typeof s === 'string' ? s.trim() : '')).filter((s) => s.length > 0);
}

/** Rótulo do esporte pelo catálogo (`@nexago/sports`); ausente → "Esporte". */
export function sportLabelOf(raw: unknown): string {
  return sportLabel(raw) ?? 'Esporte';
}

/** Colapsa `listingStatus`/`status` (draft/open/closed/completed/cancelled, + variantes
 *  legadas em português — ver `tournament-completion.ts`) pros estados do painel.
 *
 *  `closed` só diz que as inscrições fecharam (botão Encerrar inscrições) — pode ser dias antes do
 *  evento, e continua assim quando o torneio é adiado. Só vira "Em andamento" a partir do dia do
 *  início; sem `startAt` fica como antes. Exportada para teste. */
export function statusFromRaw(raw: string, startAt: Date | null, now: Date = new Date()): OrganizerTournamentStatus {
  const v = raw.toLowerCase().trim();
  if (v.includes('cancel')) return 'cancelado';
  if (v.includes('complet') || v.includes('conclu')) return 'concluido';
  if (v === 'closed') return startAt && startOfDay(startAt) > startOfDay(now) ? 'encerradas' : 'andamento';
  if (v.includes('andamento') || v.includes('progress') || v === 'live') return 'andamento';
  return 'inscricoes'; // 'open', 'draft' ou desconhecido
}

function startOfDay(d: Date): number {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
}

/** `overallQualifiers` cru → inteiro ≥ 0. Qualquer coisa fora disso é 0, o modo por grupo. */
function overallQualifiersOf(v: unknown): number {
  return Math.max(0, Math.floor(numberOf(v) ?? 0));
}

/** `extraQualifiers` cru → inteiro > 0, senão 0 (desligado) — a mesma tolerância do servidor
 *  (`resolveExtraQualifiers`): fração, texto ou negativo não liga o modo. */
function extraQualifiersOf(v: unknown): number {
  return typeof v === 'number' && Number.isInteger(v) && v > 0 ? v : 0;
}

function setTargetOf(raw: unknown): number | null {
  const profile = scoringProfileFromRaw(raw);
  return profile?.kind === 'sets_points' ? profile.setTarget : null;
}

/** Exportada para teste: é aqui que o que o WIZARD gravou vira a categoria que
 *  a tela de gerar chave lê. Um campo que o wizard grava e esta função não lê
 *  não dá erro em lugar nenhum — a chave só nasce com outra forma. */
export function categoryFromRaw(raw: unknown): OrganizerTournamentCategory | null {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  const id = optionalStr(o['id']) ?? optionalStr(o['categoryId']);
  if (!id) return null;
  const teamSizeRaw = numberOf(o['teamSize']);
  return {
    id,
    name: optionalStr(o['categoryName']) ?? optionalStr(o['name']) ?? id,
    gender: categoryGenderFromRaw(o['genderType'] ?? o['gender']),
    maxTeams: numberOf(o['maxTeams']) ?? numberOf(o['spotsTotal']),
    entryFee: numberOf(o['entryFee']) ?? 0,
    // 1 = individual, 3–5 = equipe nomeada, resto = dupla (null).
    teamSize: parseTeamSizeField(teamSizeRaw),
    bracketFormat: optionalStr(o['bracketFormat']),
    teamsPerGroup: numberOf(o['teamsPerGroup']) ?? 4,
    qualifiersPerGroup: numberOf(o['qualifiersPerGroup']) ?? 2,
    overallQualifiers: overallQualifiersOf(o['overallQualifiers']),
    extraQualifiers: extraQualifiersOf(o['extraQualifiers']),
    kocTeamsPerCourt: numberOf(o['teamsPerCourt']) ?? 4,
    kocRoundsPerBracket: numberOf(o['roundsPerBracket']) ?? 1,
    kocQualifiersPerRound: numberOf(o['qualifiersPerRound']) ?? 2,
    kocPhases: parseKocPhases(o['kocPhases']),
    // Duas grafias, como os dois leitores do backend (`resolveKocConfig` e
    // `categoryMetaOf`): o WIZARD grava `maxTeamsPerRound` sem prefixo
    // (`tournament-create-mapper.ts`, `league-create.model.ts`) e só
    // `saveKocPhasePlan` grava a forma com prefixo. Ler só a prefixada jogava
    // fora o teto escolhido no wizard — a tela de gerar chave caía no 5 padrão
    // e propunha duas semis de 3 onde o organizador pediu uma de 6.
    kocMaxTeamsPerRound: kocClampMaxPerRound(
      numberOf(o['kocMaxTeamsPerRound']) ?? numberOf(o['maxTeamsPerRound']),
    ),
    kocRoundDurationSec: numberOf(o['roundDurationSec']) ?? 900,
    ...(optionalStr(o['bracketFormat']) === KING_OF_BEACH_FORMAT ? { kobConfig: kobConfigFromRaw(o['kobConfig']) } : {}),
    bestOf: optionalStr(o['bestOf']),
    setTarget: setTargetOf(o['scoringProfile']),
    uniformType: optionalStr(o['uniformType']),
    uniformNumberOnShirt: o['uniformNumberOnShirt'] === true,
    uniformNameOnShirt: o['uniformNameOnShirt'] === true,
    uniformSizeOptionsTop: stringListOf(o['uniformSizeOptionsTop']),
    uniformSizeOptionsShorts: stringListOf(o['uniformSizeOptionsShorts']),
  };
}

export function matchOpsFromRaw(raw: unknown): OrganizerMatchOpsConfig {
  const o = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  return {
    dayStart: optionalStr(o['dayStart']) ?? '07:00',
    dayEnd: optionalStr(o['dayEnd']) ?? '24:00',
    defaultMatchDurationMin: numberOf(o['defaultMatchDurationMin']) ?? 30,
    minRestBetweenMatchesMin: numberOf(o['minRestBetweenMatchesMin']) ?? 30,
    dynamicRescheduleEnabled: o['dynamicRescheduleEnabled'] !== false,
  };
}

export function courtsFromRaw(raw: unknown, courtsCount: number | null): { id: string; name: string; order: number }[] {
  const parsed = Array.isArray(raw)
    ? raw
        .filter((x): x is Record<string, unknown> => x != null && typeof x === 'object')
        .map((o) => ({ id: optionalStr(o['id']) ?? '', name: optionalStr(o['name']) ?? '', order: numberOf(o['order']) ?? 0 }))
        .filter((c) => c.id)
        .sort((a, b) => a.order - b.order)
    : [];
  // Mesma regra do app (`resolveTournamentCourts`): courtsCount manda — subir de 2 pra 4
  // quadras precisa valer mesmo com a lista antiga de 2 ainda gravada. Mas ele só manda
  // quando EXISTE: doc sem o campo (todo torneio de produção) caía num 4 inventado, que
  // descartava as quadras REAIS e fabricava Q1..Q4 — a grade de Agendamento passava a
  // oferecer quadra que o torneio não tem, e `scheduleMatch` gravava esse courtId na
  // partida. Sem lista e sem contador, o piso de 1 garante ao menos uma coluna (com
  // `courtsCount: 0`, o `=== ` de antes devolvia [] e a grade ficava sem onde clicar).
  const count = Math.max(courtsCount ?? parsed.length, 1);
  if (parsed.length === count) return parsed;
  return Array.from({ length: count }, (_, i) => ({ id: `Q${i + 1}`, name: `Quadra ${i + 1}`, order: i + 1 }));
}

/** Exportada para teste, mesmo espírito de `categoryFromRaw`: item sem `id`/`name`/`logoUrl`
 *  não é um patrocinador válido e some da lista em vez de quebrar a leitura do torneio inteiro. */
export function sponsorFromRaw(raw: unknown): OrganizerTournamentSponsor | null {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  const id = optionalStr(o['id']);
  const name = optionalStr(o['name']);
  const logoUrl = optionalStr(o['logoUrl']);
  if (!id || !name || !logoUrl) return null;
  return { id, name, logoUrl };
}

export function telaoConfigFromRaw(raw: unknown): TelaoConfig | null {
  if (!raw || typeof raw !== 'object') return null;
  const o = raw as Record<string, unknown>;
  return {
    courtIds: Array.isArray(o['courtIds']) ? o['courtIds'].filter((x): x is string => typeof x === 'string' && x.trim().length > 0) : [],
    showUpcoming: o['showUpcoming'] !== false,
    showCall: o['showCall'] !== false,
    showAvatars: o['showAvatars'] !== false,
    autoRotate: o['autoRotate'] !== false,
    showStreak: o['showStreak'] !== false,
    showFinalMode: o['showFinalMode'] !== false,
    showPublicQr: o['showPublicQr'] !== false,
  };
}

/** Capa do torneio — mesmos fallbacks de chave do app (`TournamentDocumentMapper._imageUrl`). */
function coverUrlOf(data: Record<string, unknown>): string | null {
  for (const key of ['coverUrl', 'imageUrl', 'coverImageUrl', 'posterUrl', 'thumbnailUrl']) {
    const v = optionalStr(data[key]);
    if (v) return v;
  }
  return null;
}

/** Classificados por grupo gravados na geração da chave/sorteio — o organizador pode mudar o
 *  número na tela Gerar chave, e o servidor grava em `categoryOps[cat].bracketConfig` sem tocar
 *  a categoria. Null = sem chave gerada com esse valor (ou KOTC, que não usa o campo). */
function bracketQualifiersPerGroupOf(categoryOps: unknown, categoryId: string): number | null {
  if (!categoryOps || typeof categoryOps !== 'object') return null;
  const entry = (categoryOps as Record<string, unknown>)[categoryId];
  if (!entry || typeof entry !== 'object') return null;
  const config = (entry as Record<string, unknown>)['bracketConfig'];
  if (!config || typeof config !== 'object') return null;
  return numberOf((config as Record<string, unknown>)['qualifiersPerGroup']);
}

/** Modo "melhores campanhas" gravado na geração da chave. Com `bracketConfig` presente, a chave
 *  ausente vale 0 (chave gerada por grupo) — é o que impede uma categoria que mudou de modo
 *  depois de publicada de desmentir a chave. Null = ainda não há `bracketConfig`. */
function bracketOverallQualifiersOf(categoryOps: unknown, categoryId: string): number | null {
  const config = categoryOpsEntry(categoryOps, categoryId)?.['bracketConfig'];
  if (!config || typeof config !== 'object') return null;
  return overallQualifiersOf((config as Record<string, unknown>)['overallQualifiers']);
}

/** Vagas extras gravadas na geração da chave. Mesma regra de `bracketOverallQualifiersOf`: com
 *  `bracketConfig` presente, a chave ausente vale 0 (o servidor apaga o campo quando desliga). */
function bracketExtraQualifiersOf(categoryOps: unknown, categoryId: string): number | null {
  const config = categoryOpsEntry(categoryOps, categoryId)?.['bracketConfig'];
  if (!config || typeof config !== 'object') return null;
  return extraQualifiersOf((config as Record<string, unknown>)['extraQualifiers']);
}

/** `categoryOps[cat].bracketStatus` cru; null = categoria sem chave publicada. */
function bracketStatusOf(categoryOps: unknown, categoryId: string): string | null {
  if (!categoryOps || typeof categoryOps !== 'object') return null;
  const entry = (categoryOps as Record<string, unknown>)[categoryId];
  if (!entry || typeof entry !== 'object') return null;
  return optionalStr((entry as Record<string, unknown>)['bracketStatus']);
}

function categoryOpsEntry(categoryOps: unknown, categoryId: string): Record<string, unknown> | null {
  if (!categoryOps || typeof categoryOps !== 'object') return null;
  const entry = (categoryOps as Record<string, unknown>)[categoryId];
  return entry && typeof entry === 'object' ? (entry as Record<string, unknown>) : null;
}

/** Campos do qualify em `categoryOps[q]` — só existem quando a chave do qualify foi gerada. */
function qualifyOpsOf(categoryOps: unknown, categoryId: string): { qualifyDrift?: boolean; qualifyDirectQualifiers?: string[] } {
  const entry = categoryOpsEntry(categoryOps, categoryId);
  if (!entry) return {};
  const config = entry['bracketConfig'];
  const direct = config && typeof config === 'object' ? (config as Record<string, unknown>)['directQualifiers'] : null;
  return {
    ...(entry['qualifyDrift'] === true ? { qualifyDrift: true } : {}),
    ...(Array.isArray(direct) ? { qualifyDirectQualifiers: direct.map((id) => String(id).trim()).filter((id) => id !== '') } : {}),
  };
}

/** Rei/Rainha da Praia: as fases já geradas. Vazio nas outras modalidades. */
function kobOpsOf(categoryOps: unknown, category: OrganizerTournamentCategory): Pick<OrganizerTournamentCategory, 'kobOps'> {
  return isKingOfBeachCategory(category) ? { kobOps: kobCategoryOpsFrom(categoryOps, category.id) } : {};
}

/** Classificados por grupo de fato, na mesma ordem do servidor ao gerar a chave
 *  (`organizer-category-ops.ts`) e do app (`tournament_document_mapper.dart`):
 *  bracketConfig → categoria → 2 (o default já vem de `categoryFromRaw`). */
export function effectiveQualifiersPerGroup(category: OrganizerTournamentCategory): number {
  const value = category.bracketQualifiersPerGroup ?? category.qualifiersPerGroup;
  return Math.min(Math.max(1, value), 99);
}

/** Quantas duplas da classificação geral vão ao mata-mata no modo "melhores campanhas"; 0 = a
 *  categoria classifica por grupo. Mesma ordem do servidor: `bracketConfig` da chave publicada →
 *  categoria → 0. Com valor > 0 as telas IGNORAM `effectiveQualifiersPerGroup`: nesse modo o
 *  servidor só grava o número por grupo como compatibilidade para o app antigo. */
export function effectiveOverallQualifiers(category: OrganizerTournamentCategory): number {
  return category.bracketOverallQualifiers ?? category.overallQualifiers ?? 0;
}

/** Vagas extras do modo "N por grupo + os melhores X-ésimos"; 0 = desligado. Mesma ordem de
 *  `effectiveOverallQualifiers` (`bracketConfig` → categoria → 0), e "melhores campanhas" vence,
 *  como no servidor. Com valor > 0, `effectiveQualifiersPerGroup` é Q, a colocação das vagas
 *  extras: passam direto Q − 1 por grupo. */
export function effectiveExtraQualifiers(category: OrganizerTournamentCategory): number {
  if (effectiveOverallQualifiers(category) > 0) return 0;
  return category.bracketExtraQualifiers ?? category.extraQualifiers ?? 0;
}

/** Exportada para teste: é aqui que o doc do torneio vira o modelo que as telas leem. */
export function tournamentFromDoc(id: string, data: Record<string, unknown>, myRole: TournamentRole | null): OrganizerTournament {
  const categories = Array.isArray(data['categories'])
    ? data['categories']
        .map(categoryFromRaw)
        .filter((c): c is OrganizerTournamentCategory => c != null)
        .map((c) => ({ ...c, bracketQualifiersPerGroup: bracketQualifiersPerGroupOf(data['categoryOps'], c.id), bracketOverallQualifiers: bracketOverallQualifiersOf(data['categoryOps'], c.id), bracketExtraQualifiers: bracketExtraQualifiersOf(data['categoryOps'], c.id), bracketStatus: bracketStatusOf(data['categoryOps'], c.id), ...qualifyOpsOf(data['categoryOps'], c.id), ...kobOpsOf(data['categoryOps'], c) }))
    : [];
  const capacityFallback = categories.reduce((sum, c) => sum + (c.maxTeams ?? 0), 0);
  const statusRaw = optionalStr(data['listingStatus']) ?? optionalStr(data['status']) ?? '';
  const courtsCount = numberOf(data['courtsCount']) ?? 4;
  const paymentMode: TournamentPaymentMode = data['paymentMode'] === 'directWithOrganizer' ? 'directWithOrganizer' : 'appPixCard';
  return {
    id,
    name: optionalStr(data['name']) ?? 'Torneio',
    managerId: optionalStr(data['managerId']) ?? '',
    sportLabel: sportLabelOf(data['sport']),
    sportId: optionalStr(data['sport']),
    coverUrl: coverUrlOf(data),
    status: statusFromRaw(statusRaw, toDate(data['startAt'])),
    // Estrito de propósito: o site só publica `visibility === 'publicListing'`, então doc antigo
    // SEM o campo não tem página pública (404). Tratar a ausência como `linkOnly` é o que faz o
    // link compartilhado apontar pra um lugar que existe. O wizard, esse sim, assume público
    // quando cria (`tournament-create-mapper.ts`).
    visibility: data['visibility'] === 'publicListing' ? 'publicListing' : 'linkOnly',
    // Mesma leitura do wizard (`tournament-create-mapper.ts`): só `directWithOrganizer` explícito
    // sai do padrão de cobrança pelo app.
    paymentMode,
    collected: collectedFromDoc(data, paymentMode),
    startAt: toDate(data['startAt']),
    endAt: toDate(data['endAt']),
    city: optionalStr(data['city']),
    location: optionalStr(data['locationName']) ?? optionalStr(data['location']),
    categories,
    qualifyLinks: qualifyLinksFromRaw(data['qualify'], categories.map((c) => c.id)),
    capacity: numberOf(data['capacity']) ?? (capacityFallback > 0 ? capacityFallback : null),
    // Ausente = fila ligada, exatamente como o servidor lê (`waitlistEnabled !== false`).
    waitlistEnabled: data['waitlistEnabled'] !== false,
    leagueId: optionalStr(data['leagueId']),
    courts: courtsFromRaw(data['courts'], numberOf(data['courtsCount'])),
    courtsCount,
    matchOps: matchOpsFromRaw(data['matchOps']),
    bigScreen: telaoConfigFromRaw(data['bigScreen']),
    uniformRequired: data['uniformRequired'] === true,
    uniformNumberOnShirt: data['uniformNumberOnShirt'] === true,
    uniformNameOnShirt: data['uniformNameOnShirt'] === true,
    autoTechnicalTimeout: data['autoTechnicalTimeout'] === true,
    sponsors: Array.isArray(data['sponsors'])
      ? data['sponsors'].map(sponsorFromRaw).filter((s): s is OrganizerTournamentSponsor => s != null)
      : [],
    liveStream: tournamentLiveStreamOf(data),
    myRole,
  };
}

/** Config efetiva do telão: defaults com tudo ligado e todas as quadras; `courtIds` filtrado
 *  pelas quadras que existem HOJE no torneio (quadra removida some da seleção; seleção que
 *  ficou vazia volta a todas — a TV nunca fica preta por config órfã). */
export function effectiveTelaoConfig(t: OrganizerTournament): TelaoConfig {
  const allCourtIds = t.courts.map((c) => c.id);
  const cfg = t.bigScreen;
  if (!cfg) {
    return { courtIds: allCourtIds, showUpcoming: true, showCall: true, showAvatars: true, autoRotate: true, showStreak: true, showFinalMode: true, showPublicQr: true };
  }
  const courtIds = cfg.courtIds.filter((id) => allCourtIds.includes(id));
  return { ...cfg, courtIds: courtIds.length > 0 ? courtIds : allCourtIds };
}

/** Ids + papel dos torneios em que o uid é staff que entra neste portal —
 *  espelho `users/{uid}/tournamentStaff`, mantido por Cloud Function. Mesário
 *  fica de fora (sem a role `organizer` ele não loga aqui). Falha aqui não pode
 *  derrubar a lista de torneios próprios. */
async function listStaffTournamentRoles(uid: string): Promise<Map<string, TournamentRole>> {
  try {
    const db = organizerFirestore();
    const snap = await getDocs(collection(db, 'users', uid, 'tournamentStaff'));
    const roles = new Map<string, TournamentRole>();
    for (const d of snap.docs) {
      const role = roleFromStaffMirror(d.data() as Record<string, unknown>);
      if (role) roles.set(d.id, role);
    }
    return roles;
  } catch {
    return new Map();
  }
}

/** Torneios próprios (`managerId == uid`) + torneios em que o uid é staff da equipe —
 *  cada um marcado com `myRole` (`'owner'` nos próprios, o papel do espelho nos de staff),
 *  o campo que o guard do Financeiro e o KPI do Início usam pra saber quem alcança o caixa. */
export async function listMyTournaments(uid: string): Promise<OrganizerTournament[]> {
  const db = organizerFirestore();
  const [ownedSnap, staffRoles] = await Promise.all([
    getDocs(query(collection(db, 'tournaments'), where('managerId', '==', uid))),
    listStaffTournamentRoles(uid),
  ]);
  const tournaments = ownedSnap.docs.map((d) => tournamentFromDoc(d.id, d.data() as Record<string, unknown>, 'owner'));
  const ownedIds = new Set(tournaments.map((t) => t.id));
  const staffIds = [...staffRoles.keys()].filter((id) => !ownedIds.has(id));
  const staffSnaps = await Promise.all(staffIds.map((id) => getDoc(doc(db, 'tournaments', id))));
  staffSnaps.forEach((snap, i) => {
    if (snap.exists()) tournaments.push(tournamentFromDoc(snap.id, snap.data() as Record<string, unknown>, staffRoles.get(staffIds[i]!)!));
  });
  return tournaments.sort((a, b) => (b.startAt?.getTime() ?? 0) - (a.startAt?.getTime() ?? 0));
}

/** Torneios das etapas de uma liga (`leagueId == id`) — uma query só, em vez de um `get` por
 *  etapa. Cada etapa do doc da liga referencia no máximo um torneio destes. */
export async function listTournamentsByLeague(leagueId: string): Promise<OrganizerTournament[]> {
  const db = organizerFirestore();
  const snap = await getDocs(query(collection(db, 'tournaments'), where('leagueId', '==', leagueId)));
  // Sem uid em mão nesta função (LigaStore não injeta AuthService) — não dá pra saber se quem
  // está vendo é dono, staff ou alheio ao torneio. `null` nunca alcança dinheiro.
  return snap.docs.map((d) => tournamentFromDoc(d.id, d.data() as Record<string, unknown>, null));
}

export async function getTournament(id: string): Promise<OrganizerTournament | null> {
  const db = organizerFirestore();
  const snap = await getDoc(doc(db, 'tournaments', id));
  if (!snap.exists()) return null;
  // Idem: função genérica usada por várias telas do painel sem receber o uid de quem está
  // logado — `organizerGuard` não confere vínculo com ESTE torneio (super admin passa livre).
  return tournamentFromDoc(snap.id, snap.data() as Record<string, unknown>, null);
}

/** Versão ao vivo de `getTournament` — o telão escuta o doc pra reagir a mudança de config
 *  (`bigScreen`) e de quadras sem recarregar a página da TV. */
export function watchTournament(id: string, onChange: (t: OrganizerTournament | null) => void, onError?: (error: unknown) => void): Unsubscribe {
  return onSnapshot(
    doc(organizerFirestore(), 'tournaments', id),
    // Atende a página pública `/t/:id` e o telão de TV — nenhuma sessão organizadora aqui,
    // não existe "meu papel" pra preencher.
    (snap) => onChange(snap.exists() ? tournamentFromDoc(snap.id, snap.data() as Record<string, unknown>, null) : null),
    (err) => onError?.(err),
  );
}

/** Página da aba Plataforma (super admin). */
export interface AllTournamentsPage {
  tournaments: OrganizerTournament[];
  /** Último doc da página — devolva em `cursor` pra pedir a próxima. */
  cursor: QueryDocumentSnapshot<DocumentData> | null;
  hasMore: boolean;
}

/** Tamanho da página da aba Plataforma. */
export const ALL_TOURNAMENTS_PAGE_SIZE = 40;

/**
 * Ordenação da consulta da aba Plataforma.
 *
 * Buscar por nome NÃO é só um filtro a mais: `orderBy('startAt')` descarta em
 * silêncio todo doc sem o campo, e torneio em rascunho costuma não ter data.
 * Ordenar por `name` é o único caminho que alcança esses docs — por isso a
 * busca troca de ordenação em vez de acrescentar um `where`.
 */
export function allTournamentsPlan(term: string, hasCursor: boolean): { orderField: 'name' | 'startAt'; usesCursor: boolean } {
  if (term) return { orderField: 'name', usesCursor: false };
  return { orderField: 'startAt', usesCursor: hasCursor };
}

/** A busca não pagina: o intervalo de prefixo já devolve o resultado inteiro. */
export function allTournamentsHasMore(term: string, returned: number): boolean {
  return !term && returned === ALL_TOURNAMENTS_PAGE_SIZE;
}

/**
 * Todos os torneios da plataforma — só a aba de super admin usa. `tournaments`
 * é de leitura pública nas rules, então a query vai direta ao Firestore, sem
 * callable e sem índice composto (não há `where`).
 *
 * Os dois caminhos de ordenação não são estilo: **`orderBy('startAt')` exclui
 * em silêncio todo doc sem `startAt`** (Firestore descarta quem não tem o
 * campo do orderBy), e torneio em rascunho costuma não ter data. A busca por
 * nome ordena por `name`, e é por ela que esses docs aparecem — mesma solução
 * do repositório de torneios do backoffice.
 */
export async function listAllTournaments(options: { term?: string; cursor?: QueryDocumentSnapshot<DocumentData> | null } = {}): Promise<AllTournamentsPage> {
  const db = organizerFirestore();
  const term = options.term?.trim() ?? '';
  const cursor = options.cursor ?? null;

  //  fecha o intervalo do prefixo (último caractere da faixa de uso privado).
  const plan = allTournamentsPlan(term, cursor != null);
  const constraints = plan.orderField === 'name'
    ? [orderBy('name'), startAt(term), endAt(`${term}`), limit(ALL_TOURNAMENTS_PAGE_SIZE)]
    : plan.usesCursor
      ? [orderBy('startAt', 'desc'), startAfter(cursor!), limit(ALL_TOURNAMENTS_PAGE_SIZE)]
      : [orderBy('startAt', 'desc'), limit(ALL_TOURNAMENTS_PAGE_SIZE)];

  const snap = await getDocs(query(collection(db, 'tournaments'), ...constraints));
  return {
    // Aba Plataforma (super admin): lista torneios de TODOS os organizadores, então "meu papel"
    // não se aplica na maioria das linhas — não dá pra saber sem ler o espelho de staff por
    // torneio, e mesmo o super admin não vira staff de si (ver memória `tournament-staff`).
    tournaments: snap.docs.map((d) => tournamentFromDoc(d.id, d.data() as Record<string, unknown>, null)),
    cursor: snap.docs.length > 0 ? (snap.docs[snap.docs.length - 1] ?? null) : null,
    hasMore: allTournamentsHasMore(term, snap.docs.length),
  };
}

/**
 * Nome de exibição dos organizadores, por uid — para rotular os torneios
 * alheios na aba Plataforma. Lê `public_profiles`, o espelho SEM PII mantido
 * por Cloud Function e legível por qualquer autenticado; `users` traria e-mail
 * e telefone que esta tela não precisa. Uid sem espelho fica de fora do mapa.
 */
export async function listOrganizerNames(uids: readonly string[]): Promise<Map<string, string>> {
  const db = organizerFirestore();
  const unique = [...new Set(uids.filter((uid) => uid.trim().length > 0))];
  const snaps = await Promise.all(unique.map((uid) => getDoc(doc(db, 'public_profiles', uid)).catch(() => null)));
  const names = new Map<string, string>();
  snaps.forEach((snap, i) => {
    if (!snap?.exists()) return;
    const data = snap.data() as Record<string, unknown>;
    // Mesma ordem de fallback do espelho (`PUBLIC_PROFILE_FIELDS`): não existe `displayName` aqui.
    const name = optionalStr(data['fullName']) ?? optionalStr(data['name']) ?? optionalStr(data['nickname']);
    if (name) names.set(unique[i]!, name);
  });
  return names;
}

/** Grava a config do telão direto no doc (rules: update permitido ao `managerId`/staff
 *  manager). Exceção consciente à convenção "toda escrita via callable": é preferência de
 *  exibição, não regra de negócio. */
export function saveTelaoConfig(tournamentId: string, config: TelaoConfig): Promise<void> {
  return updateDoc(doc(organizerFirestore(), 'tournaments', tournamentId), { bigScreen: { ...config, courtIds: [...config.courtIds] } });
}

/**
 * Devolve o array `categories` com o plano de fases KOTC aplicado na categoria indicada.
 *
 * Puro de propósito — `saveKocPhasePlan` é a única chamadora, dentro de uma transação, mas a
 * cirurgia em si não precisa do Firestore para ser testada. Categoria alheia ao alvo volta pela
 * mesma referência (nada a clonar); `categoryId` que não bate com ninguém devolve o array como
 * veio, sem gravar nada.
 */
export function kocCategoriesWithPlan(
  categories: readonly unknown[],
  categoryId: string,
  plan: KocPhaseSpec[],
  maxTeamsPerRound: number,
): unknown[] {
  return categories.map((c) => {
    if (c == null || typeof c !== 'object') return c;
    const row = c as Record<string, unknown>;
    if (String(row['id'] ?? '') !== categoryId) return row;
    return {
      ...row,
      kocPhases: plan.map((p) => ({ ...p, bracketSizes: [...p.bracketSizes] })),
      kocMaxTeamsPerRound: maxTeamsPerRound,
    };
  });
}

/**
 * Existe categoria com esse id no array `categories`?
 *
 * Extraída para o teste alcançar a MESMA checagem que `saveKocPhasePlan` usa para decidir entre
 * gravar e recusar — sem precisar de Firestore. Mesma convenção de leitura de `id` que
 * `kocCategoriesWithPlan` usa (nunca o fallback para `categoryId` que a LEITURA tem em
 * `categoryFromRaw`; escrita sempre grava `id`, ver `tournament-create-mapper.ts`).
 */
export function kocCategoryExists(categories: readonly unknown[], categoryId: string): boolean {
  return categories.some(
    (c) => c != null && typeof c === 'object' && String((c as Record<string, unknown>)['id'] ?? '') === categoryId,
  );
}

/**
 * Grava o plano de fases KOTC na categoria.
 *
 * Precisa estar no doc da categoria — e não só no payload da geração — porque o SORTEIO AO VIVO
 * lê de lá e acontece antes da chave existir.
 *
 * Transação, não leitura-e-escrita solta: o Firestore não sabe atualizar um elemento do array
 * `categories` por id, então a gravação reescreve o array inteiro. Duas pessoas da equipe
 * editando categorias DIFERENTES ao mesmo tempo é rotina neste produto — sem transação, a
 * segunda escrita levaria o array que já estava em memória antes da primeira e apagaria a
 * categoria inteira que a primeira acabou de gravar, não só os campos de KOTC dela.
 *
 * `categoryId` que não existe no torneio RECUSA em vez de voltar quieta (fix round 2/5): um write
 * que não escreve e não avisa é a mesma forma de bug que `resolveKocConfig` teve — a geração
 * ainda funcionaria com o plano do payload em memória, nada pareceria errado no ato, e só o
 * SORTEIO AO VIVO de um dia futuro cairia nas regras antigas por a categoria nunca ter recebido
 * o plano.
 */
export async function saveKocPhasePlan(
  tournamentId: string,
  categoryId: string,
  plan: KocPhaseSpec[],
  maxTeamsPerRound: number,
): Promise<void> {
  const db = organizerFirestore();
  const ref = doc(db, 'tournaments', tournamentId);
  await runTransaction(db, async (tx) => {
    const snap = await tx.get(ref);
    const raw = snap.data() ?? {};
    const categories = Array.isArray(raw['categories']) ? (raw['categories'] as unknown[]) : [];
    if (!kocCategoryExists(categories, categoryId)) {
      throw new Error(`Categoria "${categoryId}" não encontrada no torneio "${tournamentId}".`);
    }
    tx.update(ref, { categories: kocCategoriesWithPlan(categories, categoryId, plan, maxTeamsPerRound) });
  });
}

const MAX_SPONSOR_LOGO_BYTES = 4 * 1024 * 1024;

/** Mesmo limite/validação do logo da organização (`organizer-settings-repository.ts`). */
export function validateSponsorLogoFile(file: File): string | null {
  if (!file.type.startsWith('image/')) return 'Escolha um arquivo de imagem.';
  if (file.size > MAX_SPONSOR_LOGO_BYTES) return 'Imagem muito grande (máximo 4 MB).';
  return null;
}

/** Storage `tournaments/{id}/sponsors/{sponsorId}.jpg` — mesmo esquema da capa
 *  (`uploadTournamentCover`, em `tournament-create-mapper.ts`), coberto pela mesma regra genérica
 *  de `tournaments/{tournamentId}/**` (já previa "logos de patrocinadores" no comentário). */
export async function uploadTournamentSponsorLogo(tournamentId: string, sponsorId: string, file: Blob): Promise<string> {
  const storage = organizerStorage();
  const logoRef = ref(storage, `tournaments/${tournamentId}/sponsors/${sponsorId}.jpg`);
  await uploadBytes(logoRef, file, { contentType: file.type || 'image/jpeg' });
  return getDownloadURL(logoRef);
}

/** Array `sponsors` sem o item de determinado id — exportada para o teste alcançar a mesma
 *  filtragem que `removeTournamentSponsor` usa, sem precisar de Firestore. */
export function sponsorsWithout(sponsors: readonly unknown[], sponsorId: string): unknown[] {
  return sponsors.filter((s) => !(s != null && typeof s === 'object' && (s as Record<string, unknown>)['id'] === sponsorId));
}

/** Sobe o logo e grava `{id, name, logoUrl}` no array `sponsors` — transação, mesma razão de
 *  `saveKocPhasePlan`: o Firestore não atualiza um elemento do array por id, então dois
 *  organizadores adicionando patrocinador ao mesmo tempo reescreveriam o array por cima um do
 *  outro sem ela. */
export async function addTournamentSponsor(tournamentId: string, name: string, logoFile: Blob): Promise<OrganizerTournamentSponsor> {
  const id = `sponsor-${Date.now()}`;
  const logoUrl = await uploadTournamentSponsorLogo(tournamentId, id, logoFile);
  const sponsor: OrganizerTournamentSponsor = { id, name: name.trim(), logoUrl };
  const db = organizerFirestore();
  const docRef = doc(db, 'tournaments', tournamentId);
  await runTransaction(db, async (tx) => {
    const snap = await tx.get(docRef);
    const raw = snap.data() ?? {};
    const sponsors = Array.isArray(raw['sponsors']) ? (raw['sponsors'] as unknown[]) : [];
    tx.update(docRef, { sponsors: [...sponsors, sponsor] });
  });
  return sponsor;
}

/** Remove do array `sponsors` e apaga o arquivo no Storage — a remoção do registro vale mesmo se
 *  o arquivo já não existir (upload que falhou antes, por exemplo). */
export async function removeTournamentSponsor(tournamentId: string, sponsorId: string): Promise<void> {
  const db = organizerFirestore();
  const docRef = doc(db, 'tournaments', tournamentId);
  await runTransaction(db, async (tx) => {
    const snap = await tx.get(docRef);
    const raw = snap.data() ?? {};
    const sponsors = Array.isArray(raw['sponsors']) ? (raw['sponsors'] as unknown[]) : [];
    tx.update(docRef, { sponsors: sponsorsWithout(sponsors, sponsorId) });
  });
  try {
    await deleteObject(ref(organizerStorage(), `tournaments/${tournamentId}/sponsors/${sponsorId}.jpg`));
  } catch {
    // Arquivo pode já não existir — não impede a remoção do registro.
  }
}
