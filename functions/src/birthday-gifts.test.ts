import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {
  DEFAULT_BIRTHDAY_CONFIG,
  type BirthdayCandidate,
  type BirthdayGiftConfig,
} from "./birthday-gifts-model";
import {
  birthIndexUpdate,
  buildBirthdayOverview,
  createBirthdayGrantCore,
  releaseBirthdayGrantCore,
  runBirthdayDayCore,
  saveBirthdayConfigCore,
  sendRemindersCore,
} from "./birthday-gifts";

const DAY = 86_400_000;
// 10/12/2026 às 09:00 em São Paulo.
const NOW = new Date("2026-12-10T12:00:00Z");
const NOW_MS = NOW.getTime();
const ACTOR = {uid: "admin1", name: "Equipe"};

function makeDb(): {fake: FakeFirestore; db: Firestore} {
  const fake = new FakeFirestore();
  return {fake, db: fake as unknown as Firestore};
}

function config(over: Partial<BirthdayGiftConfig> = {}): BirthdayGiftConfig {
  return {...DEFAULT_BIRTHDAY_CONFIG, enabled: true, ...over};
}

function athlete(over: Partial<BirthdayCandidate> = {}): BirthdayCandidate {
  return {
    uid: "a1",
    firstName: "Marina",
    name: "Marina Costa",
    birthDay: "1995-12-10",
    phoneKey: "62999990001",
    status: "active",
    isAthlete: true,
    profileComplete: true,
    lastSeenMs: NOW_MS - 2 * DAY,
    createdAtMs: NOW_MS - 400 * DAY,
    hasApp: true,
    birthDayChangedAtMs: null,
    ...over,
  };
}

type Sent = {userId: string; title: string; body: string; type: string; data: Record<string, string>; skipWebPush?: boolean};

function recorder(): {sent: Sent[]; notify: (p: Sent) => Promise<{sent: number; failed: number}>} {
  const sent: Sent[] = [];
  return {sent, notify: async (p) => {
    sent.push(p);
    return {sent: 1, failed: 0};
  }};
}

function docsUnder(fake: FakeFirestore, prefix: string): Array<[string, Record<string, unknown>]> {
  return [...fake.store.entries()].filter(([path]) => path.startsWith(`${prefix}/`) && path.split("/").length === 2);
}

describe("createBirthdayGrantCore", () => {
  it("cria o presente e um cupom pessoal de um uso, com a validade da regra", async () => {
    const {fake, db} = makeDb();
    const grant = await createBirthdayGrantCore(db, {
      candidate: athlete(), kind: "gift", holdReason: null, config: config(), birthday: "2026-12-10", now: NOW,
    });
    assert.ok(grant?.gift);
    assert.equal(grant.status, "sent");
    assert.equal(grant.title, "Parabéns, Marina!");
    assert.equal(grant.body, "Seu presente de aniversário chegou: 15% na Loja nexaGO. Vale até 08/01.");

    const coupon = fake.store.get(`storeCoupons/${grant.gift.couponId}`)!;
    assert.equal(coupon["ownerUid"], "a1");
    assert.equal(coupon["origin"], "birthday");
    assert.equal(coupon["usageLimit"], 1);
    assert.equal(coupon["value"], 15);
    assert.equal(coupon["endDate"], "2027-01-08");
    assert.deepEqual(fake.store.get(`storeCouponCodes/${grant.gift.code}`), {couponId: grant.gift.couponId});
    assert.equal(fake.store.get("birthdayGiftGrants/2026_a1")?.["status"], "sent");
  });

  it("um presente por ano: a segunda chamada não cria nada", async () => {
    const {fake, db} = makeDb();
    const params = {candidate: athlete(), kind: "gift" as const, holdReason: null, config: config(), birthday: "2026-12-10", now: NOW};
    await createBirthdayGrantCore(db, params);
    assert.equal(await createBirthdayGrantCore(db, params), null);
    assert.equal(docsUnder(fake, "storeCoupons").length, 1);
  });

  it("código já usado por outro cupom: tenta outro", async () => {
    const {fake, db} = makeDb();
    fake.seedDoc("storeCouponCodes/NIVERAAAAAA", {couponId: "outro"});
    const values = [0, 0, 0, 0, 0, 0, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5];
    const grant = await createBirthdayGrantCore(db, {
      candidate: athlete(), kind: "gift", holdReason: null, config: config(), birthday: "2026-12-10", now: NOW,
      random: () => values.shift() ?? 0.5,
    });
    assert.notEqual(grant?.gift?.code, "NIVERAAAAAA");
  });

  it("segurado não ganha cupom nem texto", async () => {
    const {fake, db} = makeDb();
    const grant = await createBirthdayGrantCore(db, {
      candidate: athlete(), kind: "held", holdReason: "birth_date_changed", config: config(), birthday: "2026-12-10", now: NOW,
    });
    assert.equal(grant?.status, "held");
    assert.equal(grant?.gift, null);
    assert.equal(grant?.title, null);
    assert.equal(docsUnder(fake, "storeCoupons").length, 0);
  });
});

describe("runBirthdayDayCore", () => {
  it("desligado: não faz nada", async () => {
    const {fake, db} = makeDb();
    const {sent, notify} = recorder();
    const r = await runBirthdayDayCore(db, {candidates: [athlete()], config: config({enabled: false}), now: NOW, notify});
    assert.equal(r.sent, 0);
    assert.equal(sent.length, 0);
    assert.equal(docsUnder(fake, "birthdayGiftGrants").length, 0);
  });

  it("dá o presente aos aniversariantes do dia e avisa com a rota do presente", async () => {
    const {db} = makeDb();
    const {sent, notify} = recorder();
    const candidates = [athlete(), athlete({uid: "a2", birthDay: "1990-12-11", phoneKey: "1"})];
    const r = await runBirthdayDayCore(db, {candidates, config: config(), now: NOW, notify});
    assert.deepEqual({sent: r.sent, greeting: r.greeting, held: r.held}, {sent: 1, greeting: 0, held: 0});
    assert.equal(sent.length, 1);
    assert.equal(sent[0].userId, "a1");
    assert.equal(sent[0].type, "birthday_gift");
    assert.equal(sent[0].data.url, "/athlete/aniversario/2026");
    // O portal não tem a tela do presente.
    assert.equal(sent[0].skipWebPush, true);
  });

  it("rodar de novo no mesmo dia não duplica", async () => {
    const {fake, db} = makeDb();
    const {sent, notify} = recorder();
    await runBirthdayDayCore(db, {candidates: [athlete()], config: config(), now: NOW, notify});
    await runBirthdayDayCore(db, {candidates: [athlete()], config: config(), now: NOW, notify});
    assert.equal(sent.length, 1);
    assert.equal(docsUnder(fake, "birthdayGiftGrants").length, 1);
  });

  it("teto batido com pedidos pagos do mês: só parabéns", async () => {
    const {fake, db} = makeDb();
    fake.seedDoc("birthdayGiftGrants/2026_old", {
      uid: "old", year: 2026, month: "2026-12", status: "sent", gift: {couponId: "c-old"},
    });
    fake.seedDoc("storeOrders/o1", {couponId: "c-old", couponDiscountCents: 130000, paidAt: NOW, status: "sep"});
    const {sent, notify} = recorder();
    const r = await runBirthdayDayCore(db, {candidates: [athlete()], config: config(), now: NOW, notify});
    assert.equal(r.greeting, 1);
    assert.equal(sent[0].body, DEFAULT_BIRTHDAY_CONFIG.message.greetingBody);
  });
});

describe("sendRemindersCore", () => {
  it("lembra só quem tem cupom vencendo em 3 dias e ainda não usou, uma vez", async () => {
    const {fake, db} = makeDb();
    const grant = (uid: string, couponId: string) => ({
      uid, year: 2026, month: "2026-11", status: "sent", reminderSentAt: null,
      gift: {couponId, percent: 15, expiresOn: "2026-12-13"},
    });
    fake.seedDoc("birthdayGiftGrants/2026_u1", grant("u1", "c1"));
    fake.seedDoc("birthdayGiftGrants/2026_u2", grant("u2", "c2"));
    fake.seedDoc("storeCoupons/c1", {uses: 0});
    fake.seedDoc("storeCoupons/c2", {uses: 1});
    const {sent, notify} = recorder();
    assert.equal(await sendRemindersCore(db, NOW, notify), 1);
    assert.equal(sent[0].userId, "u1");
    assert.equal(await sendRemindersCore(db, NOW, notify), 0);
  });
});

describe("releaseBirthdayGrantCore", () => {
  it("libera o segurado com cupom novo e registra quem liberou", async () => {
    const {fake, db} = makeDb();
    fake.seedDoc("birthdayGiftGrants/2026_a1", {
      uid: "a1", year: 2026, month: "2026-12", birthday: "2026-12-08", status: "held",
      holdReason: "birth_date_changed", firstName: "Marina", name: "Marina Costa", gift: null,
    });
    const grant = await releaseBirthdayGrantCore(db, {grantId: "2026_a1", config: config(), actor: ACTOR, now: NOW});
    assert.equal(grant.status, "sent");
    const saved = fake.store.get("birthdayGiftGrants/2026_a1")!;
    assert.equal(saved["status"], "sent");
    assert.deepEqual(saved["releasedBy"], ACTOR);
    await assert.rejects(
      releaseBirthdayGrantCore(db, {grantId: "2026_a1", config: config(), actor: ACTOR, now: NOW}),
      /já foi liberado/,
    );
  });
});

describe("saveBirthdayConfigCore", () => {
  it("valida, grava e sobe a versão; versão velha é recusada", async () => {
    const {fake, db} = makeDb();
    const r = await saveBirthdayConfigCore(db, {config: config(), expectedVersion: 0}, ACTOR, NOW);
    assert.equal(r.version, 1);
    assert.equal(fake.store.get("appAdminConfig/birthdayGifts")?.["enabled"], true);
    await assert.rejects(saveBirthdayConfigCore(db, {config: config(), expectedVersion: 0}, ACTOR, NOW), /Recarregue/);
    await assert.rejects(
      saveBirthdayConfigCore(db, {config: {...config(), gift: {percent: 90}}, expectedVersion: 1}, ACTOR, NOW),
      /Dados inválidos/,
    );
  });
});

describe("birthIndexUpdate", () => {
  it("primeira vista não conta como mudança; troca de data conta", () => {
    assert.deepEqual(birthIndexUpdate(undefined, "1995-12-10", NOW_MS), {changedAtMs: null, write: true});
    assert.deepEqual(birthIndexUpdate({birthDay: "1995-12-10", changedAtMs: null}, "1995-12-10", NOW_MS),
      {changedAtMs: null, write: false});
    assert.deepEqual(birthIndexUpdate({birthDay: "", changedAtMs: null}, "1995-12-10", NOW_MS),
      {changedAtMs: NOW_MS, write: true});
  });
});

describe("buildBirthdayOverview", () => {
  it("números do mês, próximos 7 dias e quem está sem data", () => {
    const candidates = [
      athlete({uid: "hoje"}),
      athlete({uid: "sabado", birthDay: "1990-12-12", phoneKey: "2"}),
      athlete({uid: "nova", birthDay: "2000-12-14", phoneKey: "3", createdAtMs: NOW_MS - DAY}),
      athlete({uid: "fim", birthDay: "1980-12-28", phoneKey: "4"}),
      athlete({uid: "sem", birthDay: "", phoneKey: "5"}),
    ];
    const grants = [{id: "2026_hoje", data: {uid: "hoje", status: "sent", openedAt: NOW, gift: {couponId: "c1"}}}];
    const o = buildBirthdayOverview({
      candidates, config: config(), version: 3, now: NOW, grants, spentCents: 2000, redeemedCouponIds: new Set(["c1"]),
    });
    assert.deepEqual(o.kpis, {birthdaysMonth: 4, birthdaysWeek: 3, birthdaysToday: 1, sent: 1, opened: 1, redeemed: 1});
    assert.deepEqual(o.upcoming.map((r) => [r.uid, r.status]), [["hoje", "sent"], ["sabado", "scheduled"], ["nova", "out"]]);
    assert.equal(o.upcoming[1].age, 36);
    assert.equal(o.audience.excluded["new_account"], 1);
    assert.equal(o.missingBirthDate, 1);
    assert.equal(o.budget.spentCents, 2000);
    assert.equal(o.version, 3);
  });
});
