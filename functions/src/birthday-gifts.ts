/**
 * Brindes de aniversário (backoffice › Aniversários). Regra única em
 * `appAdminConfig/birthdayGifts`; todo dia às 09:00 (São Paulo) a agendada dá o presente aos
 * aniversariantes do dia: um doc por atleta e ano em `birthdayGiftGrants/{ano}_{uid}` e, quando
 * o brinde é cupom, um cupom pessoal da Loja (`storeCoupons`, `ownerUid` = o atleta).
 *
 * Regra e cálculo em `birthday-gifts-model.ts`.
 * Contrato: docs/superpowers/specs/2026-12-10-brindes-de-aniversario-design.md.
 */
import * as logger from "firebase-functions/logger";
import {HttpsError, onCall, type CallableRequest} from "firebase-functions/v2/https";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {getAuth} from "firebase-admin/auth";
import {Timestamp, getFirestore, type Firestore} from "firebase-admin/firestore";
import {USER_FLAGS} from "./athlete-base-model";
import {listAllAuthUsers, rowOf, userDocs} from "./backoffice-athlete-base";
import {birthDayKey, phoneIdentityKey} from "./athlete-twin-accounts";
import {callerCanAccessBackoffice} from "./auth-roles";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {deliverNotificationToUser} from "./notification-delivery";
import {uidsWithApp} from "./raffle-everyone";
import {COUPONS, COUPON_CODES} from "./store-coupons";
import {
  BIRTHDAY_CONFIG_PATH,
  BIRTHDAY_GRANTS,
  BIRTHDAY_INDEX,
  BIRTHDAY_NOTIFICATION_TYPE,
  REMINDER_DAYS_BEFORE,
  addDays,
  ageOn,
  birthdayConfigErrors,
  birthdayCouponCode,
  celebrantsOn,
  couponExpiresOn,
  dayMonthLabel,
  firstNameOf,
  forecastMonthCents,
  giftLabel,
  planBirthdayGifts,
  renderBirthdayText,
  spDateKey,
  verdictsForDay,
  withBirthdayDefaults,
  type BirthdayCandidate,
  type BirthdayGiftConfig,
  type HoldReason,
  type PlannedKind,
  type Verdict,
} from "./birthday-gifts-model";

type Data = Record<string, unknown>;

const ORDERS = "storeOrders";
const IN_CHUNK = 30;
const BATCH_SIZE = 400;
const CODE_ATTEMPTS = 5;
const MISSING_BIRTHDATE_RENOTIFY_DAYS = 30;
const DAY_MS = 86_400_000;
const SYSTEM_ACTOR = {uid: "system", name: "Aniversários"};

export type GrantStatus = "sent" | "greeting" | "held";

export interface GrantGift {
  type: "store_coupon";
  percent: number;
  minOrderCents: number | null;
  couponId: string;
  code: string;
  expiresOn: string;
}

export interface GrantDoc {
  uid: string;
  year: number;
  month: string;
  birthday: string;
  status: GrantStatus;
  holdReason: HoldReason | null;
  gift: GrantGift | null;
  title: string | null;
  body: string | null;
  name: string;
  firstName: string;
  phoneKey: string;
}

function str(v: unknown): string | null {
  return typeof v === "string" && v.trim().length > 0 ? v.trim() : null;
}

function toMs(v: unknown): number | null {
  if (v instanceof Timestamp) return v.toMillis();
  if (v instanceof Date) return v.getTime();
  if (typeof v === "number" && Number.isFinite(v)) return v;
  return null;
}

export function grantId(year: number, uid: string): string {
  return `${year}_${uid}`;
}

// ---------------------------------------------------------------- leitura

export async function readBirthdayConfig(db: Firestore): Promise<BirthdayGiftConfig> {
  return withBirthdayDefaults((await db.doc(BIRTHDAY_CONFIG_PATH).get()).data());
}

/**
 * Data de nascimento vista antes × agora. A primeira vez que vemos o atleta não conta como
 * mudança; preencher a data que estava vazia conta (é o mesmo risco de trocar).
 */
export function birthIndexUpdate(
  prior: Data | undefined,
  birthDay: string,
  nowMs: number,
): {changedAtMs: number | null; write: boolean} {
  if (!prior) return {changedAtMs: null, write: true};
  const before = typeof prior["birthDay"] === "string" ? prior["birthDay"] : "";
  const changedAtMs = toMs(prior["changedAtMs"]);
  if (before === birthDay) return {changedAtMs, write: false};
  return {changedAtMs: nowMs, write: true};
}

/**
 * A base de atletas para a regra. Com `writeIndex`, grava em `birthdayGiftBirthdays` quem mudou
 * a data (a agendada faz isso todo dia; o resumo do backoffice só lê).
 */
export async function loadBirthdayCandidates(
  db: Firestore,
  nowMs: number,
  opts: {writeIndex: boolean; withApp: boolean},
): Promise<{candidates: BirthdayCandidate[]; index: Map<string, Data>}> {
  const users = await listAllAuthUsers();
  const [docs, flagsSnap, indexSnap, tokensSnap] = await Promise.all([
    userDocs(users.map((u) => u.uid)),
    db.collection(USER_FLAGS).get(),
    db.collection(BIRTHDAY_INDEX).get(),
    opts.withApp ? db.collectionGroup("tokens").select().get() : Promise.resolve(null),
  ]);
  const flags = new Map(flagsSnap.docs.map((d) => [d.id, d.data()]));
  const index = new Map<string, Data>(indexSnap.docs.map((d) => [d.id, d.data()]));
  const withApp = tokensSnap ? uidsWithApp(tokensSnap.docs.map((d) => d.ref.path)) : null;
  const writes: Array<[string, Data]> = [];
  const candidates: BirthdayCandidate[] = [];
  for (const user of users) {
    const doc = docs.get(user.uid);
    const row = rowOf(user, doc, flags.get(user.uid));
    if (!row.isAthlete || !doc) continue;
    const birthDay = birthDayKey(doc["birthDate"]);
    const prior = index.get(user.uid);
    const update = birthIndexUpdate(prior, birthDay, nowMs);
    if (update.write) {
      const next = {...(prior ?? {}), birthDay, changedAtMs: update.changedAtMs, seenAtMs: nowMs};
      writes.push([user.uid, next]);
      index.set(user.uid, next);
    }
    const name = row.fullName ?? row.displayName ?? row.nickname ?? "Atleta";
    candidates.push({
      uid: user.uid,
      firstName: firstNameOf(row.nickname, row.fullName, row.displayName),
      name,
      birthDay,
      phoneKey: phoneIdentityKey(doc["phoneNumber"]),
      status: row.status,
      isAthlete: row.isAthlete,
      profileComplete: row.profileComplete,
      lastSeenMs: row.lastSeenMs,
      createdAtMs: row.createdAtMs,
      hasApp: withApp ? withApp.has(user.uid) : true,
      birthDayChangedAtMs: update.changedAtMs,
    });
  }
  if (opts.writeIndex) {
    for (let i = 0; i < writes.length; i += BATCH_SIZE) {
      const batch = db.batch();
      for (const [uid, data] of writes.slice(i, i + BATCH_SIZE)) batch.set(db.collection(BIRTHDAY_INDEX).doc(uid), data);
      await batch.commit();
    }
  }
  return {candidates, index};
}

/** Presentes do mês (`AAAA-MM`). */
export async function monthGrants(db: Firestore, month: string): Promise<Array<{id: string; data: Data}>> {
  const snap = await db.collection(BIRTHDAY_GRANTS).where("month", "==", month).get();
  return snap.docs.map((d) => ({id: d.id, data: d.data()}));
}

/**
 * Quanto os cupons desses presentes já custaram: soma dos descontos dos pedidos pagos (e não
 * cancelados) que usaram cada cupom.
 */
export async function redemptionsOf(
  db: Firestore,
  grants: ReadonlyArray<{data: Data}>,
): Promise<{spentCents: number; redeemedCouponIds: Set<string>}> {
  const couponIds = grants
    .map((g) => str((g.data["gift"] as Data | null | undefined)?.["couponId"]))
    .filter((id): id is string => id !== null);
  let spentCents = 0;
  const redeemedCouponIds = new Set<string>();
  for (let i = 0; i < couponIds.length; i += IN_CHUNK) {
    const snap = await db.collection(ORDERS).where("couponId", "in", couponIds.slice(i, i + IN_CHUNK)).get();
    for (const d of snap.docs) {
      const o = d.data();
      if (!o["paidAt"] || o["status"] === "can") continue;
      spentCents += typeof o["couponDiscountCents"] === "number" ? o["couponDiscountCents"] : 0;
      const id = str(o["couponId"]);
      if (id) redeemedCouponIds.add(id);
    }
  }
  return {spentCents, redeemedCouponIds};
}

// ---------------------------------------------------------------- escrita do presente

function grantTexts(
  config: BirthdayGiftConfig,
  firstName: string,
  gift: GrantGift | null,
): {title: string; body: string} {
  const values = {
    firstName,
    gift: gift ? giftLabel(gift) : "",
    expires: gift ? dayMonthLabel(gift.expiresOn) : "",
  };
  return {
    title: renderBirthdayText(config.message.title, values),
    body: renderBirthdayText(gift ? config.message.body : config.message.greetingBody, values),
  };
}

function couponDoc(params: {
  code: string;
  config: BirthdayGiftConfig;
  uid: string;
  grant: string;
  today: string;
  expiresOn: string;
  now: Date;
}): Data {
  const {code, config, uid, grant, today, expiresOn, now} = params;
  return {
    code,
    type: "percent",
    value: config.gift.percent,
    maxDiscountCents: null,
    scope: {type: "store", ids: [], labels: []},
    minOrderCents: config.gift.minOrderCents,
    usageLimit: 1,
    onePerAthlete: true,
    stacksWithPix: true,
    appOnly: false,
    startDate: today,
    endDate: expiresOn,
    uses: 0,
    paused: false,
    endedAt: null,
    // Cupom pessoal: o checkout recusa para outra conta e a tela de Cupons não lista.
    origin: "birthday",
    ownerUid: uid,
    grantId: grant,
    createdAt: now,
    createdBy: SYSTEM_ACTOR,
    updatedAt: now,
    updatedBy: SYSTEM_ACTOR,
  };
}

/**
 * Dá o presente do ano a um atleta, numa transação: o id `{ano}_{uid}` garante um por ano.
 * Devolve `null` quando o atleta já tinha presente no ano.
 */
export async function createBirthdayGrantCore(
  db: Firestore,
  params: {
    candidate: BirthdayCandidate;
    kind: PlannedKind;
    holdReason: HoldReason | null;
    config: BirthdayGiftConfig;
    birthday: string;
    now: Date;
    random?: () => number;
  },
): Promise<GrantDoc | null> {
  const {candidate, kind, holdReason, config, birthday, now} = params;
  const random = params.random ?? Math.random;
  const year = Number(birthday.slice(0, 4));
  const id = grantId(year, candidate.uid);
  const grantRef = db.collection(BIRTHDAY_GRANTS).doc(id);
  const today = spDateKey(now);
  return db.runTransaction(async (tx) => {
    // ---------- leituras ----------
    if ((await tx.get(grantRef)).exists) return null;
    let code: string | null = null;
    if (kind === "gift") {
      for (let i = 0; i < CODE_ATTEMPTS && code === null; i++) {
        const tryCode = birthdayCouponCode(random);
        if (!(await tx.get(db.collection(COUPON_CODES).doc(tryCode))).exists) code = tryCode;
      }
      if (code === null) throw new Error("Não achei código de cupom livre.");
    }

    // ---------- escritas ----------
    let gift: GrantGift | null = null;
    if (code !== null) {
      const couponRef = db.collection(COUPONS).doc();
      const expiresOn = couponExpiresOn(today, config.gift.validityDays);
      tx.set(couponRef, couponDoc({code, config, uid: candidate.uid, grant: id, today, expiresOn, now}));
      tx.set(db.collection(COUPON_CODES).doc(code), {couponId: couponRef.id});
      gift = {
        type: "store_coupon", percent: config.gift.percent, minOrderCents: config.gift.minOrderCents,
        couponId: couponRef.id, code, expiresOn,
      };
    }
    const status: GrantStatus = kind === "gift" ? "sent" : kind === "greeting" ? "greeting" : "held";
    const texts = status === "held" ? null : grantTexts(config, candidate.firstName, gift);
    const grant: GrantDoc = {
      uid: candidate.uid,
      year,
      month: birthday.slice(0, 7),
      birthday,
      status,
      holdReason: status === "held" ? holdReason : null,
      gift,
      title: texts?.title ?? null,
      body: texts?.body ?? null,
      name: candidate.name,
      firstName: candidate.firstName,
      phoneKey: candidate.phoneKey,
    };
    tx.set(grantRef, {
      ...grant,
      createdAt: now,
      sentAt: status === "held" ? null : now,
      openedAt: null,
      reminderSentAt: null,
      releasedBy: null,
    });
    return grant;
  });
}

type Notify = typeof deliverNotificationToUser;

async function notifyGrant(notify: Notify, grant: GrantDoc): Promise<void> {
  if (grant.status === "held" || !grant.title || !grant.body) return;
  try {
    await notify({
      userId: grant.uid,
      title: grant.title,
      body: grant.body,
      type: BIRTHDAY_NOTIFICATION_TYPE,
      data: {url: `/athlete/aniversario/${grant.year}`, year: String(grant.year)},
      // O presente só existe no app; o portal não tem a tela.
      skipWebPush: true,
    });
  } catch (err) {
    logger.error("Aniversário: push não saiu", {uid: grant.uid, error: String(err)});
  }
}

// ---------------------------------------------------------------- rodada do dia

export interface DayRunResult {
  enabled: boolean;
  today: string;
  sent: number;
  greeting: number;
  held: number;
  reminders: number;
}

/** O núcleo da agendada (testável): candidatos já carregados, entrega injetada. */
export async function runBirthdayDayCore(
  db: Firestore,
  params: {
    candidates: readonly BirthdayCandidate[];
    config: BirthdayGiftConfig;
    now: Date;
    notify: Notify;
    random?: () => number;
  },
): Promise<DayRunResult> {
  const {candidates, config, now, notify} = params;
  const today = spDateKey(now);
  const result: DayRunResult = {enabled: config.enabled, today, sent: 0, greeting: 0, held: 0, reminders: 0};
  if (!config.enabled) return result;

  const year = Number(today.slice(0, 4));
  const yearSnap = await db.collection(BIRTHDAY_GRANTS).where("year", "==", year).get();
  const alreadyGranted = new Set(yearSnap.docs.map((d) => String(d.data()["uid"] ?? "")));
  const {spentCents} = await redemptionsOf(db, await monthGrants(db, today.slice(0, 7)));
  const plan = planBirthdayGifts({candidates, config, today, nowMs: now.getTime(), alreadyGranted, spentCents});
  const byUid = new Map(candidates.map((c) => [c.uid, c]));

  for (const p of plan) {
    const candidate = byUid.get(p.uid);
    if (!candidate) continue;
    try {
      const grant = await createBirthdayGrantCore(db, {
        candidate, kind: p.kind, holdReason: p.holdReason, config, birthday: today, now, random: params.random,
      });
      if (!grant) continue;
      if (grant.status === "sent") result.sent++;
      else if (grant.status === "greeting") result.greeting++;
      else result.held++;
      await notifyGrant(notify, grant);
    } catch (err) {
      logger.error("Aniversário: presente não foi criado", {uid: p.uid, error: String(err)});
    }
  }
  if (config.reminder) result.reminders = await sendRemindersCore(db, now, notify);
  return result;
}

/** Lembrete de quem tem cupom vencendo em `REMINDER_DAYS_BEFORE` dias e ainda não usou. */
export async function sendRemindersCore(db: Firestore, now: Date, notify: Notify): Promise<number> {
  const target = addDays(spDateKey(now), REMINDER_DAYS_BEFORE);
  const snap = await db.collection(BIRTHDAY_GRANTS).where("gift.expiresOn", "==", target).get();
  let sent = 0;
  for (const d of snap.docs) {
    const g = d.data();
    const gift = g["gift"] as Data | null;
    const couponId = str(gift?.["couponId"]);
    if (g["status"] !== "sent" || g["reminderSentAt"] || !couponId) continue;
    const coupon = await db.collection(COUPONS).doc(couponId).get();
    if (((coupon.data()?.["uses"] as number) ?? 0) > 0) continue;
    await d.ref.update({reminderSentAt: now});
    try {
      await notify({
        userId: String(g["uid"]),
        title: "Seu presente de aniversário vence em 3 dias",
        body: `Use ${giftLabel({percent: Number(gift?.["percent"] ?? 0)})} até ${dayMonthLabel(target)}.`,
        type: BIRTHDAY_NOTIFICATION_TYPE,
        data: {url: `/athlete/aniversario/${g["year"]}`, year: String(g["year"])},
        skipWebPush: true,
      });
      sent++;
    } catch (err) {
      logger.error("Aniversário: lembrete não saiu", {grantId: d.id, error: String(err)});
    }
  }
  return sent;
}

export const sendBirthdayGiftsDaily = onSchedule({
  schedule: "0 9 * * *",
  timeZone: "America/Sao_Paulo",
  timeoutSeconds: 540,
  memory: "512MiB",
}, async () => {
  const db = getFirestore();
  const now = new Date();
  const config = await readBirthdayConfig(db);
  // O índice das datas roda mesmo desligado: é ele que pega quem trocou a data antes de ligar.
  const {candidates} = await loadBirthdayCandidates(db, now.getTime(), {
    writeIndex: true, withApp: config.audience.requireApp,
  });
  const result = await runBirthdayDayCore(db, {candidates, config, now, notify: deliverNotificationToUser});
  logger.info("sendBirthdayGiftsDaily", result);
});

// ---------------------------------------------------------------- resumo do backoffice

export type RowStatus = GrantStatus | "scheduled" | "out";

export interface OverviewRow {
  uid: string;
  name: string;
  dateKey: string;
  age: number | null;
  status: RowStatus;
  reason: string | null;
  grantId: string | null;
}

export interface BirthdayOverview {
  generatedAtMs: number;
  today: string;
  month: string;
  config: BirthdayGiftConfig;
  version: number;
  kpis: {
    birthdaysMonth: number;
    birthdaysWeek: number;
    birthdaysToday: number;
    sent: number;
    opened: number;
    redeemed: number;
  };
  budget: {spentCents: number; capCents: number | null; forecastCents: number | null};
  audience: {
    monthCelebrants: number;
    monthEligible: number;
    excluded: Record<string, number>;
  };
  upcoming: OverviewRow[];
  held: OverviewRow[];
  missingBirthDate: number;
}

function verdictRow(c: BirthdayCandidate, dateKey: string, v: Verdict | undefined): OverviewRow {
  const base = {uid: c.uid, name: c.name, dateKey, age: ageOn(c.birthDay, dateKey), grantId: null};
  if (!v || v.kind === "eligible") return {...base, status: "scheduled", reason: null};
  if (v.kind === "held") return {...base, status: "held", reason: v.reason};
  return {...base, status: "out", reason: v.reason};
}

/** Monta o resumo da tela (pura; os dados vêm de `getBirthdayGiftsOverview`). */
export function buildBirthdayOverview(params: {
  candidates: readonly BirthdayCandidate[];
  config: BirthdayGiftConfig;
  version: number;
  now: Date;
  grants: ReadonlyArray<{id: string; data: Data}>;
  spentCents: number;
  redeemedCouponIds: ReadonlySet<string>;
}): BirthdayOverview {
  const {config, now, grants, spentCents, redeemedCouponIds} = params;
  const nowMs = now.getTime();
  const today = spDateKey(now);
  const month = today.slice(0, 7);
  const year = Number(today.slice(0, 4));
  const athletes = params.candidates.filter((c) => c.status === "active" && c.isAthlete);
  const grantByUid = new Map(grants.map((g) => [String(g.data["uid"] ?? ""), g]));

  // Mês inteiro, dia a dia (cada dia com a sua classificação, por causa das gêmeas).
  const lastDay = new Date(Date.UTC(year, Number(month.slice(5, 7)), 0)).getUTCDate();
  let monthCelebrants = 0;
  let monthEligible = 0;
  let remainingEligible = 0;
  const excluded: Record<string, number> = {};
  for (let day = 1; day <= lastDay; day++) {
    const dateKey = `${month}-${String(day).padStart(2, "0")}`;
    const celebrants = celebrantsOn(athletes, dateKey);
    const verdicts = verdictsForDay(celebrants, config, nowMs);
    for (const c of celebrants) {
      monthCelebrants++;
      const v = verdicts.get(c.uid);
      if (v?.kind === "out") {
        excluded[v.reason] = (excluded[v.reason] ?? 0) + 1;
        continue;
      }
      monthEligible++;
      if (dateKey > today) remainingEligible++;
    }
  }

  const upcoming: OverviewRow[] = [];
  let birthdaysWeek = 0;
  let birthdaysToday = 0;
  for (let i = 0; i < 7; i++) {
    const dateKey = addDays(today, i);
    const celebrants = celebrantsOn(athletes, dateKey);
    const verdicts = verdictsForDay(celebrants, config, nowMs);
    birthdaysWeek += celebrants.length;
    if (i === 0) birthdaysToday = celebrants.length;
    for (const c of celebrants) {
      const g = dateKey.slice(0, 4) === String(year) ? grantByUid.get(c.uid) : undefined;
      if (g) {
        const status = g.data["status"] as GrantStatus;
        upcoming.push({
          uid: c.uid, name: c.name, dateKey, age: ageOn(c.birthDay, dateKey), status,
          reason: str(g.data["holdReason"]), grantId: g.id,
        });
      } else {
        upcoming.push(verdictRow(c, dateKey, verdicts.get(c.uid)));
      }
    }
  }

  const delivered = grants.filter((g) => g.data["status"] === "sent" || g.data["status"] === "greeting");
  const redeemed = grants.filter((g) => {
    const id = str((g.data["gift"] as Data | null | undefined)?.["couponId"]);
    return id !== null && redeemedCouponIds.has(id);
  }).length;
  const held = grants
    .filter((g) => g.data["status"] === "held")
    .map((g): OverviewRow => ({
      uid: String(g.data["uid"] ?? ""),
      name: String(g.data["name"] ?? "Atleta"),
      dateKey: String(g.data["birthday"] ?? ""),
      age: null,
      status: "held",
      reason: str(g.data["holdReason"]),
      grantId: g.id,
    }));

  return {
    generatedAtMs: nowMs,
    today,
    month,
    config,
    version: params.version,
    kpis: {
      birthdaysMonth: monthCelebrants,
      birthdaysWeek,
      birthdaysToday,
      sent: delivered.length,
      opened: delivered.filter((g) => g.data["openedAt"]).length,
      redeemed,
    },
    budget: {
      spentCents,
      capCents: config.budget.monthlyCapCents,
      forecastCents: forecastMonthCents({
        spentCents, redeemed, sent: grants.filter((g) => g.data["status"] === "sent").length, remainingEligible,
      }),
    },
    audience: {monthCelebrants, monthEligible, excluded},
    upcoming,
    held,
    missingBirthDate: athletes.filter((c) => c.birthDay === "").length,
  };
}

// ---------------------------------------------------------------- callables

const CALLABLE = {region: CLIENT_FACING_REGIONS, invoker: "public" as const};

async function assertBackoffice(request: CallableRequest): Promise<{uid: string; name: string}> {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Faça login para continuar.");
  let caller;
  try {
    caller = await getAuth().getUser(uid);
  } catch (err: unknown) {
    if ((err as {code?: string})?.code === "auth/user-not-found") {
      throw new HttpsError("unauthenticated", "Sua sessão expirou. Entre novamente para continuar.");
    }
    throw err;
  }
  if (!callerCanAccessBackoffice(caller)) {
    throw new HttpsError("permission-denied", "Apenas a equipe nexaGO cuida dos brindes de aniversário.");
  }
  return {uid, name: caller.displayName ?? caller.email ?? uid};
}

export const getBirthdayGiftsOverview = onCall(
  {...CALLABLE, timeoutSeconds: 120, memory: "512MiB"},
  async (request) => {
    await assertBackoffice(request);
    const db = getFirestore();
    const now = new Date();
    try {
      const configSnap = await db.doc(BIRTHDAY_CONFIG_PATH).get();
      const config = withBirthdayDefaults(configSnap.data());
      const [{candidates}, grants] = await Promise.all([
        loadBirthdayCandidates(db, now.getTime(), {writeIndex: false, withApp: config.audience.requireApp}),
        monthGrants(db, spDateKey(now).slice(0, 7)),
      ]);
      const {spentCents, redeemedCouponIds} = await redemptionsOf(db, grants);
      return buildBirthdayOverview({
        candidates, config, version: Number(configSnap.data()?.["version"] ?? 0), now,
        grants, spentCents, redeemedCouponIds,
      });
    } catch (err) {
      logger.error("getBirthdayGiftsOverview failed", err);
      throw new HttpsError("internal", "Não foi possível ler os aniversários.");
    }
  },
);

export async function saveBirthdayConfigCore(
  db: Firestore,
  input: {config: unknown; expectedVersion: unknown},
  actor: {uid: string; name: string},
  now: Date,
): Promise<{version: number}> {
  const fields = birthdayConfigErrors(input?.config);
  if (fields.length > 0) throw new HttpsError("invalid-argument", "Dados inválidos.", {fields});
  const config = withBirthdayDefaults(input.config);
  const ref = db.doc(BIRTHDAY_CONFIG_PATH);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const version = Number(snap.data()?.["version"] ?? 0);
    if (typeof input.expectedVersion === "number" && input.expectedVersion !== version) {
      throw new HttpsError("aborted", "Alguém salvou a regra enquanto você editava. Recarregue a página.");
    }
    tx.set(ref, {...config, version: version + 1, updatedAt: now, updatedBy: actor});
    return {version: version + 1};
  });
}

export const saveBirthdayGiftConfig = onCall(CALLABLE, async (request) => {
  const actor = await assertBackoffice(request);
  const data = (request.data ?? {}) as {config?: unknown; expectedVersion?: unknown};
  return saveBirthdayConfigCore(
    getFirestore(), {config: data.config, expectedVersion: data.expectedVersion}, actor, new Date(),
  );
});

/**
 * Libera um presente segurado (data de nascimento mudou ou teto do mês). A validade conta a
 * partir da liberação; o teto não vale aqui (quem libera decidiu).
 */
export async function releaseBirthdayGrantCore(
  db: Firestore,
  params: {grantId: string; config: BirthdayGiftConfig; actor: {uid: string; name: string}; now: Date; random?: () => number},
): Promise<GrantDoc> {
  const {config, actor, now} = params;
  const random = params.random ?? Math.random;
  const ref = db.collection(BIRTHDAY_GRANTS).doc(params.grantId);
  const today = spDateKey(now);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Presente não encontrado.");
    const g = snap.data()!;
    if (g["status"] !== "held") throw new HttpsError("failed-precondition", "Esse presente já foi liberado.");
    let code: string | null = null;
    if (config.gift.type === "store_coupon") {
      for (let i = 0; i < CODE_ATTEMPTS && code === null; i++) {
        const tryCode = birthdayCouponCode(random);
        if (!(await tx.get(db.collection(COUPON_CODES).doc(tryCode))).exists) code = tryCode;
      }
      if (code === null) throw new HttpsError("internal", "Não foi possível gerar o código do cupom.");
    }
    let gift: GrantGift | null = null;
    if (code !== null) {
      const couponRef = db.collection(COUPONS).doc();
      const expiresOn = couponExpiresOn(today, config.gift.validityDays);
      tx.set(couponRef, couponDoc({code, config, uid: String(g["uid"]), grant: ref.id, today, expiresOn, now}));
      tx.set(db.collection(COUPON_CODES).doc(code), {couponId: couponRef.id});
      gift = {
        type: "store_coupon", percent: config.gift.percent, minOrderCents: config.gift.minOrderCents,
        couponId: couponRef.id, code, expiresOn,
      };
    }
    const firstName = String(g["firstName"] ?? "atleta");
    const texts = grantTexts(config, firstName, gift);
    const status: GrantStatus = gift ? "sent" : "greeting";
    tx.update(ref, {status, gift, title: texts.title, body: texts.body, sentAt: now, releasedBy: actor});
    return {
      uid: String(g["uid"]), year: Number(g["year"]), month: String(g["month"]), birthday: String(g["birthday"]),
      status, holdReason: null, gift, title: texts.title, body: texts.body,
      name: String(g["name"] ?? ""), firstName, phoneKey: String(g["phoneKey"] ?? ""),
    };
  });
}

export const releaseBirthdayGift = onCall(CALLABLE, async (request) => {
  const actor = await assertBackoffice(request);
  const id = str((request.data as {grantId?: unknown} | undefined)?.grantId);
  if (!id || !/^\d{4}_[A-Za-z0-9_-]{1,128}$/.test(id)) {
    throw new HttpsError("invalid-argument", "Informe o presente.");
  }
  const db = getFirestore();
  const grant = await releaseBirthdayGrantCore(db, {grantId: id, config: await readBirthdayConfig(db), actor, now: new Date()});
  await notifyGrant(deliverNotificationToUser, grant);
  return {status: grant.status};
});

/** Manda a mensagem da regra (com o nome de quem testa) só para quem pediu. Não cria cupom. */
export const sendBirthdayGiftTest = onCall(CALLABLE, async (request) => {
  const actor = await assertBackoffice(request);
  const raw = (request.data as {config?: unknown} | undefined)?.config;
  const config = raw === undefined ? await readBirthdayConfig(getFirestore()) : withBirthdayDefaults(raw);
  const user = (await getFirestore().doc(`users/${actor.uid}`).get()).data();
  const firstName = firstNameOf(str(user?.["nickname"]), str(user?.["fullName"]), actor.name);
  const today = spDateKey(new Date());
  const gift = config.gift.type === "store_coupon" ? {
    type: "store_coupon" as const, percent: config.gift.percent, minOrderCents: config.gift.minOrderCents,
    couponId: "", code: "", expiresOn: couponExpiresOn(today, config.gift.validityDays),
  } : null;
  const texts = grantTexts(config, firstName, gift);
  const out = await deliverNotificationToUser({
    userId: actor.uid,
    title: `[Teste] ${texts.title}`,
    body: texts.body,
    type: "birthday_gift_test",
    data: {},
    skipWebPush: true,
  });
  return {sent: out.sent};
});

/**
 * Pede a data de nascimento a quem tem cadastro completo e não informou. Cada atleta recebe no
 * máximo um aviso a cada `MISSING_BIRTHDATE_RENOTIFY_DAYS` dias.
 */
export const notifyMissingBirthDate = onCall({...CALLABLE, timeoutSeconds: 300, memory: "512MiB"}, async (request) => {
  await assertBackoffice(request);
  const db = getFirestore();
  const nowMs = Date.now();
  const {candidates, index} = await loadBirthdayCandidates(db, nowMs, {writeIndex: false, withApp: false});
  const targets = candidates.filter((c) => c.status === "active" && c.birthDay === "");
  let notified = 0;
  let skipped = 0;
  for (const c of targets) {
    const last = toMs(index.get(c.uid)?.["missingNotifiedAtMs"]);
    if (last !== null && nowMs - last < MISSING_BIRTHDATE_RENOTIFY_DAYS * DAY_MS) {
      skipped++;
      continue;
    }
    await db.collection(BIRTHDAY_INDEX).doc(c.uid).set({missingNotifiedAtMs: nowMs}, {merge: true});
    try {
      await deliverNotificationToUser({
        userId: c.uid,
        title: "Tem presente no seu aniversário",
        body: "Complete a sua data de nascimento no perfil para ganhar o presente da nexaGO no seu dia.",
        type: "profile_birth_date_missing",
        data: {url: "/athlete/profile/edit"},
        skipWebPush: true,
      });
      notified++;
    } catch (err) {
      logger.error("Aniversário: aviso de data faltando não saiu", {uid: c.uid, error: String(err)});
    }
  }
  return {notified, skipped};
});
