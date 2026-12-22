/**
 * Ranking Escada: caminhos, formato dos docs e leitura defensiva.
 *
 * Coleções novas, escritas só por Cloud Functions (rules negam escrita ao
 * cliente):
 *   ladders/{ladderId}
 *   ladders/{ladderId}/ladderEntries/{entryId}   (entryId = uid; convite sem conta: "inv_…")
 *   ladders/{ladderId}/ladderRounds/{round}
 *   ladders/{ladderId}/ladderGroups/{round}_{divisionId}_{index}
 *   ladderInvites/{token}                          (privado: só o servidor lê)
 *
 * Telefone não entra em nenhum desses docs (contato via `groupContacts`).
 */
import {HttpsError} from "firebase-functions/v2/https";
import {Timestamp} from "firebase-admin/firestore";
import type {ScoreSet, ScoringProfile} from "../sports/scoring";
import type {RoundWindow} from "./ladder-calendar";
import type {LadderGame} from "./ladder-standings";
import type {
  DeadlineFlags,
  FixedDate,
  GroupScheduleState,
  ProposalAnswer,
  ScheduleProposal,
  WalkoverReason,
} from "./ladder-schedule";

export const LADDERS = "ladders";
export const ENTRIES = "ladderEntries";
export const ROUNDS = "ladderRounds";
export const GROUPS = "ladderGroups";
export const INVITES = "ladderInvites";

/** Prazo para os outros do grupo contestarem o placar lançado. */
export const CONTEST_WINDOW_MS = 24 * 60 * 60 * 1000;

/** Intervalo mínimo entre dois lembretes de data para quem marca o jogo do grupo. */
export const SCHEDULER_REMINDER_COOLDOWN_MS = 24 * 60 * 60 * 1000;

export type Data = Record<string, unknown>;

export type LadderStatus = "draft" | "running" | "closed" | "cancelled";
export type EntryStatus = "invited" | "active" | "excluded" | "withdrawn";
export type ResultStatus = "none" | "reported" | "confirmed" | "contested";

export interface LadderDivision {
  readonly id: string;
  readonly label: string;
  /** Da mais forte para a mais fraca. */
  readonly categories: readonly string[];
}

export interface LadderDoc {
  readonly managerId: string;
  readonly name: string;
  readonly sport: string;
  readonly timezone: string;
  readonly status: LadderStatus;
  readonly divisions: readonly LadderDivision[];
  readonly roundDurationDays: number;
  readonly firstRoundStartsOn: string;
  readonly currentRound: number;
  /** Última rodada da temporada; `null` = segue até o organizador encerrar. */
  readonly finalRound: number | null;
  readonly scoringProfile: ScoringProfile;
  readonly acceptsNewcomers: boolean;
}

export interface StoredGame {
  readonly sideA: [string, string];
  readonly sideB: [string, string];
  readonly sitsOut: string | null;
  readonly sets: ScoreSet[];
  readonly interrupted: boolean;
}

export interface StoredProposal {
  readonly id: string;
  readonly by: string;
  readonly startsAt: Timestamp;
  readonly place: string;
  readonly answers: Record<string, ProposalAnswer>;
}

export interface GroupDoc {
  readonly ladderId: string;
  readonly round: number;
  readonly divisionId: string;
  /** Grupo 1, 2, 3… (decisão P5). */
  readonly index: number;
  readonly athleteIds: string[];
  readonly games: StoredGame[];
  readonly proposals: StoredProposal[];
  readonly fixed: FixedDate | null;
  readonly walkovers: Record<string, WalkoverReason>;
  readonly deadlines: DeadlineFlags;
  /** Último lembrete de data a quem marca o jogo (automático ou cobrado pelo organizador). */
  readonly schedulerRemindedAt: Timestamp | null;
  readonly resultStatus: ResultStatus;
  readonly reportedBy: string | null;
  readonly reportedAt: Timestamp | null;
  readonly contestedBy: string | null;
  readonly tiebreak: string[];
  readonly manualOrder: string[] | null;
  readonly status: "open" | "closed";
}

export function groupId(round: number, divisionId: string, index: number): string {
  return `${round}_${divisionId}_${index}`;
}

function str(raw: unknown): string {
  return typeof raw === "string" ? raw : "";
}

function strArray(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.filter((x): x is string => typeof x === "string") : [];
}

function pair(raw: unknown): [string, string] {
  const list = strArray(raw);
  return [list[0] ?? "", list[1] ?? ""];
}

function num(raw: unknown, fallback: number): number {
  return typeof raw === "number" && Number.isFinite(raw) ? raw : fallback;
}

export function millisOf(raw: unknown): number | null {
  if (raw instanceof Timestamp) return raw.toMillis();
  if (raw instanceof Date) return raw.getTime();
  return null;
}

export function parseSets(raw: unknown): ScoreSet[] {
  if (!Array.isArray(raw)) return [];
  return raw.map((s) => {
    const set = (s ?? {}) as Data;
    const tb = set.tb as Data | null | undefined;
    return {
      a: num(set.a, 0),
      b: num(set.b, 0),
      tb: tb && typeof tb === "object" ? {a: num(tb.a, 0), b: num(tb.b, 0)} : null,
    };
  });
}

export function parseLadder(data: Data | undefined): LadderDoc {
  if (!data) throw new HttpsError("not-found", "Ranking não encontrado.");
  const divisions = Array.isArray(data.divisions) ? (data.divisions as Data[]).map((d) => ({
    id: str(d.id),
    label: str(d.label),
    categories: strArray(d.categories),
  })) : [];
  return {
    managerId: str(data.managerId),
    name: str(data.name),
    sport: str(data.sport),
    timezone: str(data.timezone) || "America/Sao_Paulo",
    status: (str(data.status) || "draft") as LadderStatus,
    divisions,
    roundDurationDays: num(data.roundDurationDays, 21),
    firstRoundStartsOn: str(data.firstRoundStartsOn),
    currentRound: num(data.currentRound, 0),
    finalRound: typeof data.finalRound === "number" ? data.finalRound : null,
    scoringProfile: data.scoringProfile as ScoringProfile,
    acceptsNewcomers: data.acceptsNewcomers === true,
  };
}

export function parseGroup(data: Data | undefined): GroupDoc {
  if (!data) throw new HttpsError("not-found", "Grupo não encontrado.");
  const games = Array.isArray(data.games) ? (data.games as Data[]).map((g) => ({
    sideA: pair(g.sideA),
    sideB: pair(g.sideB),
    sitsOut: typeof g.sitsOut === "string" ? g.sitsOut : null,
    sets: parseSets(g.sets),
    interrupted: g.interrupted === true,
  })) : [];
  const proposals = Array.isArray(data.proposals) ? (data.proposals as Data[]).map((p) => ({
    id: str(p.id),
    by: str(p.by),
    startsAt: p.startsAt as Timestamp,
    place: str(p.place),
    answers: (p.answers ?? {}) as Record<string, ProposalAnswer>,
  })) : [];
  const fixed = data.fixed && typeof data.fixed === "object" ? data.fixed as FixedDate : null;
  return {
    ladderId: str(data.ladderId),
    round: num(data.round, 0),
    divisionId: str(data.divisionId),
    index: num(data.index, 0),
    athleteIds: strArray(data.athleteIds),
    games,
    proposals,
    fixed,
    walkovers: parseWalkovers(data.walkovers),
    deadlines: (data.deadlines ?? {}) as DeadlineFlags,
    schedulerRemindedAt: data.schedulerRemindedAt instanceof Timestamp ? data.schedulerRemindedAt : null,
    resultStatus: (str(data.resultStatus) || "none") as ResultStatus,
    reportedBy: typeof data.reportedBy === "string" ? data.reportedBy : null,
    reportedAt: data.reportedAt instanceof Timestamp ? data.reportedAt : null,
    contestedBy: typeof data.contestedBy === "string" ? data.contestedBy : null,
    tiebreak: strArray(data.tiebreak),
    manualOrder: Array.isArray(data.manualOrder) ? strArray(data.manualOrder) : null,
    status: str(data.status) === "closed" ? "closed" : "open",
  };
}

/**
 * W.O. ficam gravados como lista ([{uid, reason}]): lista é trocada inteira num
 * `set` com merge, e um mapa não perderia a chave do W.O. anulado.
 */
export function parseWalkovers(raw: unknown): Record<string, WalkoverReason> {
  if (!Array.isArray(raw)) return {};
  const out: Record<string, WalkoverReason> = {};
  for (const item of raw as Data[]) {
    if (typeof item?.uid === "string") out[item.uid] = (str(item.reason) || "organizer") as WalkoverReason;
  }
  return out;
}

export function walkoversToStore(walkovers: Readonly<Record<string, WalkoverReason>>): {uid: string; reason: WalkoverReason}[] {
  return Object.entries(walkovers).map(([uid, reason]) => ({uid, reason}));
}

export function hasResult(group: GroupDoc): boolean {
  return group.resultStatus !== "none";
}

export function toScheduleProposal(p: StoredProposal): ScheduleProposal {
  return {id: p.id, by: p.by, startsAtMs: millisOf(p.startsAt) ?? 0, place: p.place, answers: p.answers};
}

export function scheduleStateOf(group: GroupDoc): GroupScheduleState {
  return {
    athleteIds: group.athleteIds,
    proposals: group.proposals.map(toScheduleProposal),
    fixed: group.fixed,
    walkovers: group.walkovers,
    deadlines: group.deadlines,
    hasResult: hasResult(group),
  };
}

export function ladderGamesOf(group: GroupDoc): LadderGame[] {
  return group.games
    .filter((g) => g.sets.length > 0)
    .map((g) => ({sideA: g.sideA, sideB: g.sideB, sets: g.sets, interrupted: g.interrupted}));
}

/**
 * Próximo instante em que o sweeper precisa olhar o grupo (`null` = nenhum).
 * Indexado sozinho (`nextSweepAt <= agora`), sem índice composto.
 */
export function nextSweepAtMs(group: GroupDoc, window: RoundWindow): number | null {
  if (group.status === "closed") return null;
  const candidates: number[] = [];
  if (group.resultStatus === "reported" && group.reportedAt) {
    candidates.push(group.reportedAt.toMillis() + CONTEST_WINDOW_MS);
  }
  const schedulingAlive = !hasResult(group) && Object.keys(group.walkovers).length === 0;
  if (schedulingAlive) {
    if (!group.deadlines.reminderSent) candidates.push(window.reminderAtMs);
    if (!group.deadlines.proposalDeadlineApplied) candidates.push(window.proposalDeadlineMs);
    if (!group.deadlines.scheduleDeadlineApplied) candidates.push(window.scheduleDeadlineMs);
  }
  return candidates.length ? Math.min(...candidates) : null;
}

export function timestampOrNull(ms: number | null): Timestamp | null {
  return ms == null ? null : Timestamp.fromMillis(ms);
}

export function displayNameOf(profile: Data | undefined): string {
  for (const field of ["fullName", "name", "nickname"]) {
    const value = profile?.[field];
    if (typeof value === "string" && value.trim()) return value.trim();
  }
  return "Atleta";
}

export function photoUrlOf(profile: Data | undefined): string | null {
  for (const field of ["profilePhotoUrl", "avatarUrl", "photoURL"]) {
    const value = profile?.[field];
    if (typeof value === "string" && value.trim()) return value.trim();
  }
  return null;
}
