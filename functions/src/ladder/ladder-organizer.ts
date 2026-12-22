/**
 * Ranking Escada: ações do organizador (gestor do ranking ou admin).
 */
import {HttpsError} from "firebase-functions/v2/https";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {hasRoleInClaims, isSuperAdminClaim} from "../auth-roles";
import {resolveSport} from "../sports/catalog";
import {scoringProfileFromRaw} from "../sports/scoring";
import {DEFAULT_LADDER_TIMEZONE, DEFAULT_ROUND_DURATION_DAYS, isMonday, localDateKey} from "./ladder-calendar";
import {initialOrder} from "./ladder-import";
import {
  ENTRIES,
  GROUPS,
  INVITES,
  LADDERS,
  SCHEDULER_REMINDER_COOLDOWN_MS,
  displayNameOf,
  hasResult,
  nextSweepAtMs,
  parseGroup,
  parseLadder,
  photoUrlOf,
  timestampOrNull,
  walkoversToStore,
  type Data,
  type GroupDoc,
  type LadderDoc,
  type StoredGame,
} from "./ladder-model";
import type {LadderNotification} from "./ladder-notify";
import {closeRoundCore, commitWrites, loadEntries, proposalDayLabel, publishFirstRoundCore, windowOf} from "./ladder-round";
import {responsibleOf} from "./ladder-schedule";
import {validateLadderGame} from "./ladder-standings";
import {parseGameInputs} from "./ladder-athlete";

export type Claims = Record<string, unknown> | undefined;

const MIN_ROUND_DAYS = 7;
const MAX_ROUND_DAYS = 42;
const MAX_DIVISIONS = 4;
const MAX_CATEGORIES = 6;
const MAX_IMPORT_ROWS = 300;

export interface OrganizerResult {
  readonly result: Data;
  readonly notifications: readonly LadderNotification[];
}

function isPlatformAdmin(claims: Claims): boolean {
  return isSuperAdminClaim(claims) || hasRoleInClaims(claims, "admin");
}

function text(raw: unknown, field: string, max = 80): string {
  const value = typeof raw === "string" ? raw.trim() : "";
  if (!value) throw new HttpsError("invalid-argument", `${field} é obrigatório.`);
  return value.slice(0, max);
}

function slug(label: string, fallback: string): string {
  const s = label.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  return s || fallback;
}

export async function loadManagedLadder(db: Firestore, ladderId: string, uid: string, claims: Claims): Promise<LadderDoc> {
  if (!ladderId) throw new HttpsError("invalid-argument", "ladderId é obrigatório.");
  const ladder = parseLadder((await db.doc(`${LADDERS}/${ladderId}`).get()).data() as Data | undefined);
  if (ladder.managerId !== uid && !isPlatformAdmin(claims)) {
    throw new HttpsError("permission-denied", "Só o organizador do ranking pode fazer isso.");
  }
  return ladder;
}

function parseDivisions(raw: unknown): Data[] {
  const list = Array.isArray(raw) ? raw as Data[] : [];
  if (list.length === 0 || list.length > MAX_DIVISIONS) {
    throw new HttpsError("invalid-argument", `Informe de 1 a ${MAX_DIVISIONS} divisões.`);
  }
  const used = new Set<string>();
  return list.map((d, i) => {
    const label = text(d?.label, "Nome da divisão", 40);
    let id = slug(label, `div${i + 1}`);
    while (used.has(id)) id = `${id}-${i + 1}`;
    used.add(id);
    const categories = (Array.isArray(d?.categories) ? d.categories as unknown[] : [])
      .map((c) => (typeof c === "string" ? c.trim().slice(0, 20) : ""))
      .filter(Boolean);
    if (categories.length === 0 || categories.length > MAX_CATEGORIES || new Set(categories).size !== categories.length) {
      throw new HttpsError("invalid-argument", `Cada divisão precisa de 1 a ${MAX_CATEGORIES} categorias diferentes.`);
    }
    return {id, label, categories};
  });
}

function parseDuration(raw: unknown): number {
  if (raw == null) return DEFAULT_ROUND_DURATION_DAYS;
  const n = Number(raw);
  if (!Number.isInteger(n) || n < MIN_ROUND_DAYS || n > MAX_ROUND_DAYS || n % 7 !== 0) {
    throw new HttpsError("invalid-argument", "A rodada dura de 1 a 6 semanas inteiras.");
  }
  return n;
}

function parseStartDate(raw: unknown, nowMs: number, timeZone: string): string {
  const key = typeof raw === "string" ? raw : "";
  if (!isMonday(key)) throw new HttpsError("invalid-argument", "A 1ª rodada começa numa segunda-feira.");
  if (key < localDateKey(nowMs, timeZone)) throw new HttpsError("invalid-argument", "A data de início já passou.");
  return key;
}

function parseFinalRound(raw: unknown): number | null {
  if (raw == null) return null;
  const n = Number(raw);
  if (!Number.isInteger(n) || n < 1 || n > 60) throw new HttpsError("invalid-argument", "Número de rodadas inválido.");
  return n;
}

/** Texto opcional da vitrine: vazio apaga. */
function optionalText(raw: unknown, max: number): string | null {
  const value = typeof raw === "string" ? raw.trim().slice(0, max) : "";
  return value || null;
}

/** O que a liga mostra na listagem além do ranking em si (espelho em `ladder-league.ts`). */
const SHOWCASE_LIMITS = {city: 80, state: 40, organizationName: 80, description: 1000} as const;

function showcasePatch(input: Data): Data {
  const patch: Data = {};
  for (const [field, max] of Object.entries(SHOWCASE_LIMITS)) {
    if (input[field] !== undefined) patch[field] = optionalText(input[field], max);
  }
  if (typeof input.listed === "boolean") patch.listed = input.listed;
  return patch;
}

export async function createLadderCore(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  if (!hasRoleInClaims(claims, "organizer") && !isPlatformAdmin(claims)) {
    throw new HttpsError("permission-denied", "Só organizadores criam ranking.");
  }
  const sport = resolveSport(input.sport);
  const profile = sport ? scoringProfileFromRaw(sport.scoringProfile) : null;
  if (!sport || !profile) throw new HttpsError("invalid-argument", "Escolha um esporte com placar.");
  const timezone = DEFAULT_LADDER_TIMEZONE;
  const ref = db.collection(LADDERS).doc();
  const entryFee = input.entryFee == null ? null : Number(input.entryFee);
  await ref.set({
    managerId: uid,
    name: text(input.name, "Nome do ranking"),
    sport: sport.code,
    seasonYear: Number(input.seasonYear) || Number(localDateKey(nowMs, timezone).slice(0, 4)),
    timezone,
    status: "draft",
    divisions: parseDivisions(input.divisions),
    roundDurationDays: parseDuration(input.roundDurationDays),
    firstRoundStartsOn: parseStartDate(input.firstRoundStartsOn, nowMs, timezone),
    currentRound: 0,
    finalRound: parseFinalRound(input.finalRound),
    // Set único (bestOf 1) com as regras de games do esporte.
    scoringProfile: {...profile, bestOf: 1},
    acceptsNewcomers: input.acceptsNewcomers === true,
    entryFee: entryFee != null && Number.isFinite(entryFee) && entryFee >= 0 ? entryFee : null,
    ...showcasePatch(input),
    createdAt: Timestamp.fromMillis(nowMs),
    updatedAt: Timestamp.fromMillis(nowMs),
  });
  return {result: {ladderId: ref.id}, notifications: []};
}

export async function updateLadderCore(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  const ladder = await loadManagedLadder(db, ladderId, uid, claims);
  const patch: Data = {updatedAt: Timestamp.fromMillis(nowMs), ...showcasePatch(input)};
  if (input.name !== undefined) patch.name = text(input.name, "Nome do ranking");
  if (input.acceptsNewcomers !== undefined) patch.acceptsNewcomers = input.acceptsNewcomers === true;
  if (input.finalRound !== undefined) {
    const finalRound = parseFinalRound(input.finalRound);
    if (finalRound != null && finalRound < ladder.currentRound) {
      throw new HttpsError("invalid-argument", "A última rodada não pode ser anterior à atual.");
    }
    patch.finalRound = finalRound;
  }
  const draftOnly = ["divisions", "roundDurationDays", "firstRoundStartsOn"].filter((k) => input[k] !== undefined);
  if (draftOnly.length > 0 && ladder.status !== "draft") {
    throw new HttpsError("failed-precondition", "Divisões e calendário só mudam antes da 1ª rodada.");
  }
  if (input.divisions !== undefined) patch.divisions = parseDivisions(input.divisions);
  if (input.roundDurationDays !== undefined) patch.roundDurationDays = parseDuration(input.roundDurationDays);
  if (input.firstRoundStartsOn !== undefined) patch.firstRoundStartsOn = parseStartDate(input.firstRoundStartsOn, nowMs, ladder.timezone);
  await db.doc(`${LADDERS}/${ladderId}`).set(patch, {merge: true});
  return {result: {ladderId}, notifications: []};
}

/**
 * Importa a lista inicial (só em rascunho). Todo atleta entra pela conta
 * nexaGO (`athleteId`, escolhida na busca do painel): linha só com nome é
 * recusada, sem convite. A ordem da divisão é refeita: veteranos na ordem
 * importada e novatos no fim do bloco da categoria.
 *
 * Convites criados antes dessa regra (`ladderInvites`) continuam valendo:
 * `listInvitesCore` e o `join` com token seguem atendendo quem já tem link.
 */
export async function importEntriesCore(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  const ladder = await loadManagedLadder(db, ladderId, uid, claims);
  if (ladder.status !== "draft") throw new HttpsError("failed-precondition", "A lista inicial só muda antes da 1ª rodada.");
  const division = ladder.divisions.find((d) => d.id === input.divisionId);
  if (!division) throw new HttpsError("invalid-argument", "Divisão não encontrada.");
  const rows = Array.isArray(input.rows) ? input.rows as Data[] : [];
  if (rows.length === 0 || rows.length > MAX_IMPORT_ROWS) {
    throw new HttpsError("invalid-argument", `Envie de 1 a ${MAX_IMPORT_ROWS} atletas.`);
  }

  const existing = (await loadEntries(db, ladderId)).filter((e) => e.data.divisionId === division.id);
  const takenUids = new Set(existing.map((e) => e.id));
  const writes: {path: string; data: Data; merge: boolean}[] = [];
  const imported: {id: string; category: string; newcomer: boolean}[] = [];

  for (const row of rows) {
    const category = typeof row?.category === "string" ? row.category : "";
    if (!division.categories.includes(category)) {
      throw new HttpsError("invalid-argument", `Categoria inválida: ${category || "(vazia)"}.`);
    }
    const athleteId = typeof row.athleteId === "string" ? row.athleteId.trim() : "";
    if (!athleteId) {
      throw new HttpsError("invalid-argument", "Todo atleta precisa ter conta na nexaGO. Escolha a conta de cada um na busca.");
    }
    const newcomer = row.newcomer === true;
    if (takenUids.has(athleteId)) throw new HttpsError("already-exists", "Atleta repetido na lista.");
    const profile = await db.doc(`public_profiles/${athleteId}`).get();
    if (!profile.exists) throw new HttpsError("not-found", "Atleta não encontrado.");
    takenUids.add(athleteId);
    imported.push({id: athleteId, category, newcomer});
    writes.push({
      path: `${LADDERS}/${ladderId}/${ENTRIES}/${athleteId}`, merge: false,
      data: {
        uid: athleteId, divisionId: division.id, category, status: "active",
        name: displayNameOf(profile.data() as Data), photoUrl: photoUrlOf(profile.data() as Data),
        consecutiveWalkovers: 0, paidManually: false, history: [], position: null,
        joinedAt: Timestamp.fromMillis(nowMs), importedNewcomer: newcomer,
      },
    });
  }

  const previous = existing
    .sort((x, y) => (Number(x.data.position) || Infinity) - (Number(y.data.position) || Infinity))
    .map((e) => ({id: e.id, category: String(e.data.category ?? ""), newcomer: e.data.importedNewcomer === true}));
  const order = initialOrder([...previous, ...imported], division.categories);
  order.forEach((id, i) => {
    const w = writes.find((x) => x.path.endsWith(`/${ENTRIES}/${id}`));
    if (w) w.data = {...w.data, position: i + 1};
    else writes.push({path: `${LADDERS}/${ladderId}/${ENTRIES}/${id}`, merge: true, data: {position: i + 1}});
  });
  await commitWrites(db, writes);
  // `invites` fica vazio: o painel publicado antes da regra ainda lê o campo.
  return {result: {imported: imported.length, invites: []}, notifications: []};
}

/** Tokens de convite pendentes, para o organizador reenviar o link. */
export async function listInvitesCore(db: Firestore, uid: string, claims: Claims, input: Data): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  await loadManagedLadder(db, ladderId, uid, claims);
  const snap = await db.collection(INVITES).where("ladderId", "==", ladderId).get();
  const entries = new Map((await loadEntries(db, ladderId)).map((e) => [e.id, e.data]));
  const invites = snap.docs
    .map((d) => ({token: d.id, entryId: String((d.data() as Data).entryId ?? "")}))
    .filter((i) => entries.get(i.entryId)?.status === "invited")
    .map((i) => ({...i, name: entries.get(i.entryId)?.name ?? ""}));
  return {result: {invites}, notifications: []};
}

async function entryOrThrow(db: Firestore, ladderId: string, entryId: string): Promise<Data> {
  if (!entryId) throw new HttpsError("invalid-argument", "entryId é obrigatório.");
  const snap = await db.doc(`${LADDERS}/${ladderId}/${ENTRIES}/${entryId}`).get();
  if (!snap.exists) throw new HttpsError("not-found", "Atleta não está no ranking.");
  return snap.data() as Data;
}

export async function setCategoryCore(db: Firestore, uid: string, claims: Claims, input: Data): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  const entryId = String(input.entryId ?? "");
  const ladder = await loadManagedLadder(db, ladderId, uid, claims);
  const entry = await entryOrThrow(db, ladderId, entryId);
  const division = ladder.divisions.find((d) => d.id === entry.divisionId);
  if (!division?.categories.includes(String(input.category))) throw new HttpsError("invalid-argument", "Categoria inválida.");
  await db.doc(`${LADDERS}/${ladderId}/${ENTRIES}/${entryId}`).set({category: input.category}, {merge: true});
  return {result: {ok: true}, notifications: []};
}

export async function markPaidCore(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  const entryId = String(input.entryId ?? "");
  await loadManagedLadder(db, ladderId, uid, claims);
  await entryOrThrow(db, ladderId, entryId);
  const paid = input.paid === true;
  await db.doc(`${LADDERS}/${ladderId}/${ENTRIES}/${entryId}`).set(
    {paidManually: paid, paidMarkedAt: paid ? Timestamp.fromMillis(nowMs) : null}, {merge: true});
  return {result: {ok: true}, notifications: []};
}

/**
 * Tira o atleta do ranking. Em rascunho, apaga e refaz a ordem; com o ranking
 * rodando, marca `withdrawn` e a lista sobe no próximo fechamento.
 */
export async function removeEntryCore(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  const entryId = String(input.entryId ?? "");
  const ladder = await loadManagedLadder(db, ladderId, uid, claims);
  const entry = await entryOrThrow(db, ladderId, entryId);
  if (ladder.status === "draft") {
    await db.doc(`${LADDERS}/${ladderId}/${ENTRIES}/${entryId}`).delete();
    const rest = (await loadEntries(db, ladderId))
      .filter((e) => e.data.divisionId === entry.divisionId)
      .sort((x, y) => (Number(x.data.position) || Infinity) - (Number(y.data.position) || Infinity));
    await commitWrites(db, rest.map((e, i) => ({
      path: `${LADDERS}/${ladderId}/${ENTRIES}/${e.id}`, merge: true, data: {position: i + 1},
    })));
    return {result: {ok: true}, notifications: []};
  }
  await db.doc(`${LADDERS}/${ladderId}/${ENTRIES}/${entryId}`).set(
    {status: "withdrawn", withdrawnAt: Timestamp.fromMillis(nowMs)}, {merge: true});
  return {result: {ok: true}, notifications: []};
}

export async function publishFirstRoundAction(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  await loadManagedLadder(db, ladderId, uid, claims);
  const {notifications, round} = await publishFirstRoundCore(db, ladderId, nowMs);
  return {result: {round}, notifications};
}

export async function closeRoundAction(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  const ladderId = String(input.ladderId ?? "");
  await loadManagedLadder(db, ladderId, uid, claims);
  const out = await closeRoundCore(db, ladderId, uid, nowMs);
  return {result: {closedRound: out.closedRound, nextRound: out.nextRound}, notifications: out.notifications};
}

/** Lê o grupo da rodada aberta numa transação e aplica `mutate` (organizador). */
async function mutateOpenGroup(
  db: Firestore, uid: string, claims: Claims, input: Data,
  mutate: (group: GroupDoc, ladder: LadderDoc) => Data,
): Promise<void> {
  const ladderId = String(input.ladderId ?? "");
  const id = String(input.groupId ?? "");
  const ladder = await loadManagedLadder(db, ladderId, uid, claims);
  const ref = db.doc(`${LADDERS}/${ladderId}/${GROUPS}/${id}`);
  await db.runTransaction(async (tx) => {
    const group = parseGroup((await tx.get(ref)).data() as Data | undefined);
    if (group.status !== "open") throw new HttpsError("failed-precondition", "A rodada deste grupo já fechou.");
    const patch = mutate(group, ladder);
    const next = parseGroup({...(group as unknown as Data), ...patch, walkovers: patch.walkovers ?? walkoversToStore(group.walkovers)});
    tx.set(ref, {...patch, nextSweepAt: timestampOrNull(nextSweepAtMs(next, windowOf(ladder, group.round)))}, {merge: true});
  });
}

export async function organizerSetResultCore(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  await mutateOpenGroup(db, uid, claims, input, (group, ladder) => {
    const games: StoredGame[] = parseGameInputs(input.games, group);
    for (const [i, g] of games.entries()) {
      const issues = validateLadderGame(g, ladder.scoringProfile);
      if (issues.length) throw new HttpsError("invalid-argument", `Jogo ${i + 1}: ${issues[0]}`);
    }
    return {
      games, resultStatus: "confirmed", contestedBy: null, contestReason: null,
      reportedBy: group.reportedBy ?? uid, reportedAt: group.reportedAt ?? Timestamp.fromMillis(nowMs),
      confirmedBy: uid, confirmedAt: Timestamp.fromMillis(nowMs),
    };
  });
  return {result: {ok: true}, notifications: []};
}

export async function setManualOrderCore(db: Firestore, uid: string, claims: Claims, input: Data): Promise<OrganizerResult> {
  await mutateOpenGroup(db, uid, claims, input, (group) => {
    if (input.order == null) return {manualOrder: null};
    const order = Array.isArray(input.order) ? input.order.map(String) : [];
    const valid = order.length === group.athleteIds.length && group.athleteIds.every((a) => order.includes(a));
    if (!valid) throw new HttpsError("invalid-argument", "A ordem precisa ter todos os atletas do grupo.");
    return {manualOrder: order};
  });
  return {result: {ok: true}, notifications: []};
}

export async function setWalkoverCore(db: Firestore, uid: string, claims: Claims, input: Data): Promise<OrganizerResult> {
  const athleteId = String(input.athleteId ?? "");
  await mutateOpenGroup(db, uid, claims, input, (group) => {
    if (!group.athleteIds.includes(athleteId)) throw new HttpsError("invalid-argument", "Atleta fora do grupo.");
    const walkovers = {...group.walkovers};
    if (input.walkover === true) walkovers[athleteId] = "organizer";
    else delete walkovers[athleteId];
    return {walkovers: walkoversToStore(walkovers)};
  });
  return {result: {ok: true}, notifications: []};
}

/** Organizador fixa a data de uma proposta (caso omisso). */
export async function organizerFixDateCore(db: Firestore, uid: string, claims: Claims, input: Data): Promise<OrganizerResult> {
  await mutateOpenGroup(db, uid, claims, input, (group) => {
    const proposal = group.proposals.find((p) => p.id === input.proposalId);
    if (!proposal) throw new HttpsError("not-found", "Proposta não encontrada.");
    return {fixed: {proposalId: proposal.id, by: "organizer"}};
  });
  return {result: {ok: true}, notifications: []};
}

/**
 * Cobra a data do jogo de quem marca, enquanto o grupo não tem proposta e o
 * prazo não venceu. No máximo um lembrete a cada 24h por grupo, contando o
 * automático do dia 3; a transação impede dois cliques de avisarem duas vezes.
 */
export async function remindSchedulerCore(db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number): Promise<OrganizerResult> {
  let notification: LadderNotification | null = null;
  await mutateOpenGroup(db, uid, claims, input, (group, ladder) => {
    if (Object.keys(group.walkovers).length > 0) {
      throw new HttpsError("failed-precondition", "O grupo teve W.O. e não joga nesta rodada.");
    }
    if (hasResult(group)) throw new HttpsError("failed-precondition", "O placar deste grupo já foi lançado.");
    if (group.proposals.length > 0) {
      throw new HttpsError("failed-precondition", "Este grupo já tem data proposta. Atualize a tela.");
    }
    if (nowMs >= windowOf(ladder, group.round).proposalDeadlineMs) {
      throw new HttpsError("failed-precondition", "O prazo para propor a data já passou.");
    }
    const lastMs = group.schedulerRemindedAt?.toMillis() ?? null;
    if (lastMs != null && nowMs < lastMs + SCHEDULER_REMINDER_COOLDOWN_MS) {
      throw new HttpsError("failed-precondition", "Este grupo recebeu um lembrete há menos de 24 horas.");
    }
    notification = {
      userId: responsibleOf(group.athleteIds),
      type: "ladder_schedule_reminder",
      title: ladder.name,
      body: `O organizador está cobrando a data do jogo do Grupo ${group.index}. ` +
        `Proponha até ${proposalDayLabel(ladder, group.round)} para não levar W.O.`,
      data: {ladderId: String(input.ladderId), groupId: String(input.groupId)},
    };
    return {schedulerRemindedAt: Timestamp.fromMillis(nowMs)};
  });
  return {result: {remindedAtMs: nowMs}, notifications: notification ? [notification] : []};
}
