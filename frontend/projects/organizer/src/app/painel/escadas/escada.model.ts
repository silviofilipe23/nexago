/**
 * Ranking Escada no portal do organizador (spec `2026-12-17-ranking-escada-design.md`).
 *
 * Funções puras: leitura dos docs `ladders/{id}` e `ladderEntries`, o rascunho do wizard de
 * criação, o texto colado da lista inicial e o que falta para publicar a 1ª rodada. Toda
 * escrita vai pela callable `ladderOrganizerAction` (`ladders-repository.ts`): as rules negam
 * escrita do cliente, e as regras de verdade (segunda-feira, semanas inteiras, categorias
 * válidas, mínimo de 4 atletas) moram no servidor. Aqui só se evita mandar o que ele recusaria.
 */
import { scoringProfileFromRaw, type ScoringProfile } from '@nexago/sports';

export type LadderStatus = 'draft' | 'running' | 'closed' | 'cancelled';
export type LadderEntryStatus = 'invited' | 'active' | 'excluded' | 'withdrawn';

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
  /** Perfil de placar do esporte com set único (`bestOf: 1`), gravado na criação. */
  scoringProfile: ScoringProfile | null;
}

/** Uma rodada fechada na ficha do atleta (`history` do entry, gravado no fechamento). */
export interface LadderHistoryItem {
  round: number;
  /** Grupo da rodada fechada; `null` se ficou sem grupo. */
  group: number | null;
  place: number | null;
  /** Deslocamento em grupos; negativo sobe. */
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

export const LADDER_STATUS_LABEL: Record<LadderStatus, string> = {
  draft: 'Rascunho',
  running: 'Em andamento',
  closed: 'Encerrado',
  cancelled: 'Cancelado',
};

/** Esportes de raquete em duplas, com placar por games: o formato (parceiro girando e set
 *  único) foi desenhado para eles. O servidor aceita qualquer esporte com placar, mas o
 *  portal só oferece os que fazem sentido. */
export const LADDER_SPORTS: readonly { code: string; label: string }[] = [
  { code: 'padel', label: 'Padel' },
  { code: 'beachTennis', label: 'Beach tennis' },
  { code: 'tennis', label: 'Tênis' },
];

export const MIN_GROUP_ATHLETES = 4;
export const MAX_DIVISIONS = 4;
export const MAX_CATEGORIES = 6;
export const MAX_IMPORT_ROWS = 300;
export const DEFAULT_ROUND_WEEKS = 3;
export const ROUND_WEEK_OPTIONS: readonly number[] = [1, 2, 3, 4, 5, 6];

const DAY_MS = 86_400_000;

function str(raw: unknown): string {
  return typeof raw === 'string' ? raw.trim() : '';
}

function int(raw: unknown): number | null {
  return typeof raw === 'number' && Number.isInteger(raw) ? raw : null;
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
    .map((d) => (d ?? {}) as Record<string, unknown>)
    .map((d) => ({
      id: str(d['id']),
      label: str(d['label']),
      categories: Array.isArray(d['categories']) ? d['categories'].map(str).filter(Boolean) : [],
    }))
    .filter((d) => d.id !== '');
}

export function parseLadderSummary(id: string, raw: Record<string, unknown> | undefined): LadderSummary {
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
    scoringProfile: scoringProfileFromRaw(data['scoringProfile']),
  };
}

export function parseLadderEntry(id: string, raw: Record<string, unknown> | undefined): LadderEntry {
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
    .map((h) => (h ?? {}) as Record<string, unknown>)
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

export function ladderSportLabel(code: string): string {
  return LADDER_SPORTS.find((s) => s.code === code)?.label ?? code;
}

// ── Datas (dayKey `YYYY-MM-DD`, aritmética de calendário sem fuso) ─────────────

function keyToUtcNoon(key: string): number {
  const [y, m, d] = key.split('-').map(Number);
  return Date.UTC(y!, (m ?? 1) - 1, d ?? 1, 12);
}

function utcToKey(ms: number): string {
  return new Date(ms).toISOString().slice(0, 10);
}

export function isDayKey(key: string): boolean {
  return /^\d{4}-\d{2}-\d{2}$/.test(key) && utcToKey(keyToUtcNoon(key)) === key;
}

export function addDaysKey(key: string, days: number): string {
  return utcToKey(keyToUtcNoon(key) + days * DAY_MS);
}

export function isMondayKey(key: string): boolean {
  return isDayKey(key) && new Date(keyToUtcNoon(key)).getUTCDay() === 1;
}

/** As próximas `count` segundas a partir de hoje (inclusive, se hoje for segunda). */
export function upcomingMondays(todayKey: string, count: number): string[] {
  const weekday = new Date(keyToUtcNoon(todayKey)).getUTCDay();
  const first = addDaysKey(todayKey, (8 - weekday) % 7);
  return Array.from({ length: count }, (_, i) => addDaysKey(first, i * 7));
}

const WEEKDAY_SHORT = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];

/** `seg, 01/02/2027` */
export function formatDayKey(key: string): string {
  if (!isDayKey(key)) return '';
  const [y, m, d] = key.split('-');
  return `${WEEKDAY_SHORT[new Date(keyToUtcNoon(key)).getUTCDay()]}, ${d}/${m}/${y}`;
}

export interface RoundCalendarPreview {
  /** Último dia de jogo (domingo). */
  lastDay: string;
  /** Segunda em que a rodada fecha sozinha, às 12:00. */
  closesOn: string;
  /** Prazo para publicar a 1ª rodada: até o fim do 2º dia (o lembrete do responsável sai no 3º). */
  publishBy: string;
  /** Prazo para o grupo propor uma data: fim do 5º dia. */
  proposalBy: string;
}

/** Mesmas contas do `roundWindow` do servidor (`ladder-calendar.ts`), em dias de calendário. */
export function roundCalendar(startKey: string, durationDays: number): RoundCalendarPreview {
  return {
    lastDay: addDaysKey(startKey, durationDays - 1),
    closesOn: addDaysKey(startKey, durationDays),
    publishBy: addDaysKey(startKey, 1),
    proposalBy: addDaysKey(startKey, 4),
  };
}

// ── Rascunho do wizard ────────────────────────────────────────────────────────

export interface LadderDivisionDraft {
  label: string;
  /** Texto livre: "A, B, C". */
  categoriesText: string;
}

export interface LadderDraft {
  name: string;
  sport: string;
  divisions: LadderDivisionDraft[];
  firstRoundStartsOn: string;
  roundWeeks: number;
  /** Vazio = sem fim definido (o organizador encerra). */
  finalRoundText: string;
  acceptsNewcomers: boolean;
}

export function emptyLadderDraft(firstMonday: string): LadderDraft {
  return {
    name: '',
    sport: 'padel',
    divisions: [{ label: 'Masculino', categoriesText: 'A, B, C' }],
    firstRoundStartsOn: firstMonday,
    roundWeeks: DEFAULT_ROUND_WEEKS,
    finalRoundText: '',
    acceptsNewcomers: true,
  };
}

export function splitCategories(text: string): string[] {
  return text
    .split(/[,;\n]/)
    .map((c) => c.trim().slice(0, 20))
    .filter(Boolean);
}

/** Erros do passo 1 (identidade). */
export function identityErrors(draft: LadderDraft): string[] {
  const errors: string[] = [];
  if (draft.name.trim().length < 3) errors.push('Dê um nome ao ranking (mínimo 3 letras).');
  if (!LADDER_SPORTS.some((s) => s.code === draft.sport)) errors.push('Escolha o esporte.');
  return errors;
}

/** Erros do passo 2 (divisões e categorias). */
export function divisionErrors(draft: LadderDraft): string[] {
  const errors: string[] = [];
  if (draft.divisions.length === 0 || draft.divisions.length > MAX_DIVISIONS) {
    errors.push(`Use de 1 a ${MAX_DIVISIONS} divisões.`);
  }
  const labels = draft.divisions.map((d) => d.label.trim().toLowerCase());
  if (labels.some((l) => l === '')) errors.push('Toda divisão precisa de nome.');
  if (new Set(labels).size !== labels.length) errors.push('Há duas divisões com o mesmo nome.');
  for (const d of draft.divisions) {
    const cats = splitCategories(d.categoriesText);
    const name = d.label.trim() || 'sem nome';
    if (cats.length === 0 || cats.length > MAX_CATEGORIES) {
      errors.push(`A divisão ${name} precisa de 1 a ${MAX_CATEGORIES} categorias.`);
    } else if (new Set(cats.map((c) => c.toLowerCase())).size !== cats.length) {
      errors.push(`A divisão ${name} tem categoria repetida.`);
    }
  }
  return errors;
}

export function parseFinalRound(text: string): number | null | 'invalid' {
  const t = text.trim();
  if (t === '') return null;
  const n = Number(t);
  return Number.isInteger(n) && n >= 1 && n <= 60 ? n : 'invalid';
}

/** Erros do passo 3 (calendário). */
export function calendarErrors(draft: LadderDraft, todayKey: string): string[] {
  const errors: string[] = [];
  if (!isMondayKey(draft.firstRoundStartsOn)) errors.push('A 1ª rodada começa numa segunda-feira.');
  else if (draft.firstRoundStartsOn < todayKey) errors.push('A data da 1ª rodada já passou.');
  if (!ROUND_WEEK_OPTIONS.includes(draft.roundWeeks)) errors.push('A rodada dura de 1 a 6 semanas.');
  if (parseFinalRound(draft.finalRoundText) === 'invalid') errors.push('Número de rodadas inválido (1 a 60).');
  return errors;
}

export function draftErrors(draft: LadderDraft, todayKey: string): string[] {
  return [...identityErrors(draft), ...divisionErrors(draft), ...calendarErrors(draft, todayKey)];
}

export function createPayload(draft: LadderDraft): Record<string, unknown> {
  const finalRound = parseFinalRound(draft.finalRoundText);
  return {
    name: draft.name.trim(),
    sport: draft.sport,
    divisions: draft.divisions.map((d) => ({ label: d.label.trim(), categories: splitCategories(d.categoriesText) })),
    firstRoundStartsOn: draft.firstRoundStartsOn,
    roundDurationDays: draft.roundWeeks * 7,
    finalRound: finalRound === 'invalid' ? null : finalRound,
    acceptsNewcomers: draft.acceptsNewcomers,
  };
}

// ── Lista colada ──────────────────────────────────────────────────────────────

export interface ImportRow {
  /** Linha no texto colado, 1-based (para o organizador achar o erro). */
  line: number;
  name: string;
  category: string;
  /** Novato da abertura: entra no fim do bloco da categoria. */
  newcomer: boolean;
  /** Conta nexaGO vinculada pela busca. Sem conta, vira convite. */
  athleteId: string | null;
  athleteName: string | null;
  error: string | null;
}

const NEWCOMER_WORDS = new Set(['novo', 'nova', 'novato', 'novata', 'n']);

/**
 * Uma linha por atleta, na ordem do ranking anterior. Aceita a numeração da planilha
 * ("12.", "12 -", "12)") e colunas separadas por tab, `;` ou `|`:
 * `Nome ; Categoria ; novato`. Sem categoria, usa a última da divisão (a mais fraca)
 * se ela tiver só uma; senão marca erro para o organizador escolher.
 */
export function parseImportText(text: string, categories: readonly string[]): ImportRow[] {
  const byLower = new Map(categories.map((c) => [c.toLowerCase(), c]));
  const rows: ImportRow[] = [];
  text.split(/\r?\n/).forEach((rawLine, i) => {
    const line = rawLine.replace(/^\s*\d{1,3}\s*[.)º°-]?\s+/, '').trim();
    if (line === '') return;
    const cols = line.split(/\t|;|\|/).map((c) => c.trim());
    const name = (cols[0] ?? '').replace(/\s+/g, ' ').slice(0, 80);
    const rest = cols.slice(1).filter(Boolean);
    const newcomer = rest.some((c) => NEWCOMER_WORDS.has(c.toLowerCase()));
    const catRaw = rest.find((c) => !NEWCOMER_WORDS.has(c.toLowerCase())) ?? '';
    const category = catRaw ? byLower.get(catRaw.toLowerCase()) ?? '' : categories.length === 1 ? categories[0]! : '';
    let error: string | null = null;
    if (name.length < 2) error = 'Nome vazio.';
    else if (catRaw && !category) error = `Categoria "${catRaw}" não existe nesta divisão.`;
    else if (!category) error = 'Informe a categoria.';
    rows.push({ line: i + 1, name, category, newcomer, athleteId: null, athleteName: null, error });
  });
  return rows;
}

/** Erro de duplicidade: a mesma conta vinculada a duas linhas. */
export function withDuplicateErrors(rows: readonly ImportRow[]): ImportRow[] {
  const seen = new Map<string, number>();
  return rows.map((r) => {
    if (!r.athleteId) return r;
    const first = seen.get(r.athleteId);
    if (first == null) {
      seen.set(r.athleteId, r.line);
      return r;
    }
    return { ...r, error: r.error ?? `Mesma conta da linha ${first}.` };
  });
}

export function importPayloadRows(rows: readonly ImportRow[]): Record<string, unknown>[] {
  return rows.map((r) =>
    r.athleteId
      ? { athleteId: r.athleteId, category: r.category, newcomer: r.newcomer }
      : { name: r.name, category: r.category, newcomer: r.newcomer },
  );
}

// ── Publicar a 1ª rodada ──────────────────────────────────────────────────────

export interface GroupPlan {
  fours: number;
  fives: number;
  /** Os últimos da lista, que ficam sem grupo nesta rodada. */
  idle: number;
}

/** Mesmo corte do servidor (`groupLayout` em `ladder-groups.ts`): N = 4k + r. Se r ≤ k, os r
 *  últimos grupos têm 5; senão os r últimos da lista ficam de fora da rodada. */
export function groupPlan(count: number): GroupPlan {
  if (!Number.isInteger(count) || count < MIN_GROUP_ATHLETES) return { fours: 0, fives: 0, idle: Math.max(0, count | 0) };
  const k = Math.floor(count / MIN_GROUP_ATHLETES);
  const r = count % MIN_GROUP_ATHLETES;
  return r > k ? { fours: k, fives: 0, idle: r } : { fours: k - r, fives: r, idle: 0 };
}

/** "3 grupos de 4 e 1 de 5", "1 grupo de 4", "nenhum grupo". */
export function groupPlanLabel(plan: GroupPlan): string {
  const parts: string[] = [];
  if (plan.fours > 0) parts.push(`${plan.fours} ${plan.fours === 1 ? 'grupo' : 'grupos'} de 4`);
  if (plan.fives > 0) parts.push(plan.fours > 0 ? `${plan.fives} de 5` : `${plan.fives} ${plan.fives === 1 ? 'grupo' : 'grupos'} de 5`);
  return parts.length > 0 ? parts.join(' e ') : 'nenhum grupo';
}

export interface DivisionCount {
  division: LadderDivision;
  active: number;
  invited: number;
  /** Grupos que a rodada teria com quem tem conta e posição hoje. */
  plan: GroupPlan;
}

export function divisionCounts(ladder: LadderSummary, entries: readonly LadderEntry[]): DivisionCount[] {
  return ladder.divisions.map((division) => {
    const own = entries.filter((e) => e.divisionId === division.id);
    const active = own.filter((e) => e.status === 'active').length;
    return {
      division,
      active,
      invited: own.filter((e) => e.status === 'invited').length,
      plan: groupPlan(active),
    };
  });
}

export interface PublishReadiness {
  canPublish: boolean;
  /** Motivo que impede publicar. */
  blocker: string | null;
  /** Avisos que não impedem (ex.: convites pendentes perdem a posição). */
  warnings: string[];
}

export function publishReadiness(
  ladder: LadderSummary,
  entries: readonly LadderEntry[],
  todayKey: string,
): PublishReadiness {
  if (ladder.status !== 'draft') return { canPublish: false, blocker: 'A 1ª rodada já foi publicada.', warnings: [] };
  const counts = divisionCounts(ladder, entries);
  const publishBy = roundCalendar(ladder.firstRoundStartsOn, ladder.roundDurationDays).publishBy;
  if (todayKey > publishBy) {
    return {
      canPublish: false,
      blocker: `O prazo para publicar a 1ª rodada era ${formatDayKey(publishBy)}. Troque a data de início abaixo.`,
      warnings: [],
    };
  }
  if (!counts.some((c) => c.active >= MIN_GROUP_ATHLETES)) {
    return {
      canPublish: false,
      blocker: `Nenhuma divisão tem ${MIN_GROUP_ATHLETES} atletas com conta. Importe a lista ou espere os convites serem aceitos.`,
      warnings: [],
    };
  }
  const warnings: string[] = [];
  const invited = counts.reduce((sum, c) => sum + c.invited, 0);
  if (invited > 0) {
    warnings.push(
      `${invited} ${invited === 1 ? 'convite ainda não foi aceito' : 'convites ainda não foram aceitos'}. ` +
        'Quem aceitar depois de publicar perde a posição importada e entra no fim da lista.',
    );
  }
  for (const c of counts) {
    if (c.active > 0 && c.active < MIN_GROUP_ATHLETES) {
      warnings.push(`${c.division.label} tem só ${c.active} com conta e fica sem grupo nesta rodada.`);
    } else if (c.plan.idle > 0) {
      warnings.push(
        `${c.division.label}: ${c.active} atletas não fecham em grupos de 4 e 5, então ` +
          `${c.plan.idle === 1 ? 'o último da lista fica' : `os ${c.plan.idle} últimos da lista ficam`} sem grupo nesta rodada.`,
      );
    }
  }
  return { canPublish: true, blocker: null, warnings };
}

/** Ordem de exibição: posição, depois quem ainda não tem posição (convites e novatos). */
export function sortEntries(entries: readonly LadderEntry[]): LadderEntry[] {
  return [...entries].sort((a, b) => {
    const pa = a.position ?? Number.MAX_SAFE_INTEGER;
    const pb = b.position ?? Number.MAX_SAFE_INTEGER;
    return pa - pb || a.name.localeCompare(b.name, 'pt-BR');
  });
}
