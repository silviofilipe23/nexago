/**
 * Ranking Escada no portal do organizador (spec `2026-12-17-ranking-escada-design.md`).
 *
 * Funções puras: leitura dos docs `ladders/{id}` e `ladderEntries`, o rascunho do wizard de
 * criação, o texto colado da lista inicial e o que falta para publicar a 1ª rodada. Toda
 * escrita vai pela callable `ladderOrganizerAction` (`ladders-repository.ts`): as rules negam
 * escrita do cliente, e as regras de verdade (segunda-feira, semanas inteiras, categorias
 * válidas, mínimo de 4 atletas) moram no servidor. Aqui só se evita mandar o que ele recusaria.
 */
import {
  DEFAULT_ROUND_WEEKS,
  LADDER_SPORTS,
  type LadderDivision,
  type LadderEntry,
  type LadderSummary,
} from '@nexago/ladders';

// Leitura dos docs: mora em `@nexago/ladders`, compartilhada com o portal do atleta.
export type {
  LadderDivision,
  LadderEntry,
  LadderEntryStatus,
  LadderHistoryItem,
  LadderStageRow,
  LadderStageState,
  LadderStatus,
  LadderSummary,
} from '@nexago/ladders';
export {
  DEFAULT_ROUND_WEEKS,
  LADDER_SPORTS,
  LADDER_STAGE_LABEL,
  LADDER_STATUS_LABEL,
  ladderSportLabel,
  ladderStages,
  parseLadderEntry,
  parseLadderSummary,
} from '@nexago/ladders';

export const MIN_GROUP_ATHLETES = 4;
export const MAX_DIVISIONS = 4;
export const MAX_CATEGORIES = 6;
export const MAX_IMPORT_ROWS = 300;
export const ROUND_WEEK_OPTIONS: readonly number[] = [1, 2, 3, 4, 5, 6];

const DAY_MS = 86_400_000;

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
  organizationName: string;
  state: string;
  city: string;
  description: string;
  /** Aparece na lista de ligas do atleta desde a criação. */
  listed: boolean;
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
    organizationName: '',
    state: '',
    city: '',
    description: '',
    listed: true,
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
  if (draft.name.trim().length < 3) errors.push('Dê um nome à liga (mínimo 3 letras).');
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
    ...showcasePayload(draft),
  };
}

// ── Liga: vitrine e etapas ────────────────────────────────────────────────────

/** O que o atleta lê no cartão e na página da liga, fora o ranking. */
export interface LadderShowcase {
  organizationName: string;
  state: string;
  city: string;
  description: string;
  listed: boolean;
}

export function showcaseOf(ladder: LadderSummary): LadderShowcase {
  return {
    organizationName: ladder.organizationName ?? '',
    state: ladder.state ?? '',
    city: ladder.city ?? '',
    description: ladder.description ?? '',
    listed: ladder.listed,
  };
}

export function showcasePayload(showcase: LadderShowcase): Record<string, unknown> {
  return {
    organizationName: showcase.organizationName.trim(),
    state: showcase.state,
    city: showcase.city,
    description: showcase.description.trim(),
    listed: showcase.listed,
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
  /** Conta nexaGO escolhida na busca. Sem conta a linha não entra: o servidor recusa. */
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

/** Atleta escolhido direto na busca, sem passar pela lista colada. `line` só identifica a
 *  linha na tela (o `track` do `@for`). */
export function accountRow(
  athlete: { uid: string; name: string },
  categories: readonly string[],
  line: number,
): ImportRow {
  const category = categories.length === 1 ? categories[0]! : '';
  return {
    line,
    name: athlete.name,
    category,
    newcomer: false,
    athleteId: athlete.uid,
    athleteName: athlete.name,
    error: category ? null : 'Informe a categoria.',
  };
}

/** Erro de duplicidade: a mesma conta em duas linhas. Aponta o nº da primeira na lista. */
export function withDuplicateErrors(rows: readonly ImportRow[]): ImportRow[] {
  const seen = new Map<string, number>();
  return rows.map((r, i) => {
    if (!r.athleteId) return r;
    const first = seen.get(r.athleteId);
    if (first == null) {
      seen.set(r.athleteId, i + 1);
      return r;
    }
    return { ...r, error: r.error ?? `Mesma conta do nº ${first}.` };
  });
}

/** O envio leva só a conta: atleta sem conta nexaGO não entra no ranking. */
export function importPayloadRows(rows: readonly ImportRow[]): Record<string, unknown>[] {
  return rows.map((r) => {
    if (!r.athleteId) throw new Error(`Linha sem conta: ${r.name}`);
    return { athleteId: r.athleteId, category: r.category, newcomer: r.newcomer };
  });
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
      blocker: `Nenhuma divisão tem ${MIN_GROUP_ATHLETES} atletas com conta. Importe a lista escolhendo a conta de cada atleta.`,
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
