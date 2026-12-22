/**
 * Ranking Escada: leitura dos docs que os portais mostram (spec
 * `2026-12-17-ranking-escada-design.md`). Compartilhado entre o portal do organizador e o do
 * atleta.
 *
 * Funções puras e defensivas sobre `ladders/{id}`, `ladderEntries` e `ladderRounds`. As rules
 * liberam leitura pública e negam escrita do cliente: toda escrita vai pelas callables
 * `ladderOrganizerAction` e `ladderAthleteAction`.
 */
import { scoringProfileFromRaw, type ScoringProfile } from '@nexago/sports';

export type LadderStatus = 'draft' | 'running' | 'closed' | 'cancelled';
export type LadderEntryStatus = 'invited' | 'active' | 'excluded' | 'withdrawn';
export type RoundStatus = 'open' | 'closing' | 'closed';

export interface LadderDivision {
  id: string;
  label: string;
  /** Da mais forte para a mais fraca. */
  categories: readonly string[];
}

export interface LadderSummary {
  id: string;
  name: string;
  sport: string;
  status: LadderStatus;
  seasonYear: number | null;
  divisions: readonly LadderDivision[];
  roundDurationDays: number;
  /** `YYYY-MM-DD`, sempre uma segunda-feira. */
  firstRoundStartsOn: string;
  currentRound: number;
  finalRound: number | null;
  acceptsNewcomers: boolean;
  /** O que a liga mostra na listagem, além do ranking. */
  city: string | null;
  state: string | null;
  organizationName: string | null;
  description: string | null;
  /** O atleta encontra a liga na listagem do app, do portal e do site. */
  listed: boolean;
  /** Perfil de placar do esporte com set único (`bestOf: 1`), gravado na criação. */
  scoringProfile: ScoringProfile | null;
}

/** Uma rodada fechada na ficha do atleta (`history` do entry, gravado no fechamento). */
export interface LadderHistoryItem {
  round: number;
  /** Grupo da rodada fechada; `null` se ficou sem grupo. */
  group: number | null;
  place: number | null;
  /** Deslocamento na lista; negativo sobe. */
  delta: number | null;
  position: number | null;
  walkover: boolean;
  outcome: 'played' | 'walkover' | 'not_played' | 'idle';
}

export interface LadderEntry {
  id: string;
  uid: string | null;
  divisionId: string;
  category: string;
  status: LadderEntryStatus;
  name: string;
  photoUrl: string | null;
  /** 1..N; `null` para convidado sem conta e para novato que ainda não entrou numa rodada. */
  position: number | null;
  paidManually: boolean;
  history: readonly LadderHistoryItem[];
}

export interface LadderRound {
  round: number;
  /** Segunda-feira de início, `YYYY-MM-DD`. */
  startDate: string;
  startsAtMs: number | null;
  endsAtMs: number | null;
  closesAtMs: number | null;
  status: RoundStatus;
  /** Quem ficou sem grupo na rodada, por divisão. */
  idle: Readonly<Record<string, readonly string[]>>;
  closedAtMs: number | null;
}

export const LADDER_STATUS_LABEL: Record<LadderStatus, string> = {
  draft: 'Rascunho',
  running: 'Em andamento',
  closed: 'Encerrado',
  cancelled: 'Cancelado',
};

/** Esportes de raquete em duplas, com placar por games: o formato (parceiro girando e set
 *  único) foi desenhado para eles. O servidor aceita qualquer esporte com placar, mas os
 *  portais só oferecem os que fazem sentido. */
export const LADDER_SPORTS: readonly { code: string; label: string }[] = [
  { code: 'padel', label: 'Padel' },
  { code: 'beachTennis', label: 'Beach tennis' },
  { code: 'tennis', label: 'Tênis' },
];

export const DEFAULT_ROUND_WEEKS = 3;
export const LADDER_TIMEZONE = 'America/Sao_Paulo';

type Raw = Record<string, unknown>;

function str(raw: unknown): string {
  return typeof raw === 'string' ? raw.trim() : '';
}

function int(raw: unknown): number | null {
  return typeof raw === 'number' && Number.isInteger(raw) ? raw : null;
}

function strList(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.filter((x): x is string => typeof x === 'string') : [];
}

/** Timestamp do Firestore (cliente), Date ou número em ms. */
export function millisOf(raw: unknown): number | null {
  if (typeof raw === 'number' && Number.isFinite(raw)) return raw;
  if (raw instanceof Date) return raw.getTime();
  if (raw && typeof (raw as { toMillis?: unknown }).toMillis === 'function') {
    return (raw as { toMillis: () => number }).toMillis();
  }
  return null;
}

function parseStatus(raw: unknown): LadderStatus {
  return raw === 'running' || raw === 'closed' || raw === 'cancelled' ? raw : 'draft';
}

function parseEntryStatus(raw: unknown): LadderEntryStatus {
  return raw === 'invited' || raw === 'excluded' || raw === 'withdrawn' ? raw : 'active';
}

function parseDivisions(raw: unknown): LadderDivision[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .map((d) => (d ?? {}) as Raw)
    .map((d) => ({
      id: str(d['id']),
      label: str(d['label']),
      categories: Array.isArray(d['categories']) ? d['categories'].map(str).filter(Boolean) : [],
    }))
    .filter((d) => d.id !== '');
}

export function parseLadderSummary(id: string, raw: Raw | undefined): LadderSummary {
  const data = raw ?? {};
  return {
    id,
    name: str(data['name']) || 'Ranking sem nome',
    sport: str(data['sport']),
    status: parseStatus(data['status']),
    seasonYear: int(data['seasonYear']),
    divisions: parseDivisions(data['divisions']),
    roundDurationDays: int(data['roundDurationDays']) ?? DEFAULT_ROUND_WEEKS * 7,
    firstRoundStartsOn: str(data['firstRoundStartsOn']),
    currentRound: int(data['currentRound']) ?? 0,
    finalRound: int(data['finalRound']),
    acceptsNewcomers: data['acceptsNewcomers'] === true,
    city: str(data['city']) || null,
    state: str(data['state']) || null,
    organizationName: str(data['organizationName']) || null,
    description: str(data['description']) || null,
    // Mesma regra do servidor (`ladderListingStatus`): sem escolha, rascunho fica escondido.
    listed: typeof data['listed'] === 'boolean' ? data['listed'] : parseStatus(data['status']) !== 'draft',
    scoringProfile: scoringProfileFromRaw(data['scoringProfile']),
  };
}

export function parseLadderEntry(id: string, raw: Raw | undefined): LadderEntry {
  const data = raw ?? {};
  return {
    id,
    uid: str(data['uid']) || null,
    divisionId: str(data['divisionId']),
    category: str(data['category']),
    status: parseEntryStatus(data['status']),
    name: str(data['name']) || 'Atleta',
    photoUrl: str(data['photoUrl']) || null,
    position: int(data['position']),
    paidManually: data['paidManually'] === true,
    history: parseHistory(data['history']),
  };
}

function parseHistory(raw: unknown): LadderHistoryItem[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .map((h) => (h ?? {}) as Raw)
    .map((h) => {
      const outcome = h['outcome'];
      return {
        round: int(h['round']) ?? 0,
        group: int(h['group']),
        place: int(h['place']),
        delta: int(h['delta']),
        position: int(h['position']),
        walkover: h['walkover'] === true,
        outcome: outcome === 'walkover' || outcome === 'not_played' || outcome === 'idle' ? outcome : 'played',
      } as LadderHistoryItem;
    })
    .filter((h) => h.round > 0)
    .sort((x, y) => x.round - y.round);
}

export function parseLadderRound(id: string, raw: Raw | undefined): LadderRound {
  const data = raw ?? {};
  const idleRaw = (data['idle'] && typeof data['idle'] === 'object' ? data['idle'] : {}) as Raw;
  const idle: Record<string, string[]> = {};
  for (const [div, list] of Object.entries(idleRaw)) idle[div] = strList(list);
  const status = data['status'];
  const round = int(data['round']) ?? Number(id);
  return {
    round: Number.isFinite(round) ? round : 0,
    startDate: str(data['startDate']),
    startsAtMs: millisOf(data['startsAt']),
    endsAtMs: millisOf(data['endsAt']),
    closesAtMs: millisOf(data['closesAt']),
    status: status === 'closing' || status === 'closed' ? status : 'open',
    idle,
    closedAtMs: millisOf(data['closedAt']),
  };
}

/** O mínimo de um grupo que a página pública usa: quem está em qual grupo da rodada. */
export interface LadderGroupRef {
  id: string;
  round: number;
  divisionId: string;
  index: number;
  athleteIds: readonly string[];
}

export function parseLadderGroupRef(id: string, raw: Raw | undefined): LadderGroupRef {
  const data = raw ?? {};
  return {
    id,
    round: int(data['round']) ?? 0,
    divisionId: str(data['divisionId']),
    index: int(data['index']) ?? 0,
    athleteIds: strList(data['athleteIds']),
  };
}

export function ladderSportLabel(code: string): string {
  return LADDER_SPORTS.find((s) => s.code === code)?.label ?? code;
}
