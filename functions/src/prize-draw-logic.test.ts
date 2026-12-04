import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {
  applyPrizeUpsert,
  applyResolution,
  computeNextAward,
  eligibleEntrants,
  evaluateJoin,
  newPrizeDrawDoc,
  pickupCode,
  removePrize,
  type DrawEntrant,
} from "./prize-draw-logic";
import {verifyPrizeLogChain} from "./prize-draw-log";
import type {Prize, PrizeAward, PrizeDrawDoc} from "./prize-draw-model";
import type {PrizeInput} from "./prize-draw-input";

const NOW = Timestamp.fromMillis(1_800_000_000_000);
const first = () => 0;

function prize(over: Partial<Prize> = {}): Prize {
  return {
    id: "p1",
    name: "Camiseta",
    quantity: 1,
    sponsorName: null,
    imageUrl: null,
    eligibility: "all",
    requirements: [],
    status: "published",
    awards: [],
    ...over,
  };
}

function award(over: Partial<PrizeAward> = {}): PrizeAward {
  return {
    index: 0,
    uid: "u1",
    displayName: "Ana",
    photoUrl: null,
    luckyNumber: 1,
    drawnAt: NOW,
    status: "pending",
    resolvedAt: null,
    unmetRequirementId: null,
    checkedRequirementIds: [],
    ...over,
  };
}

function doc(prizes: Prize[], over: Partial<PrizeDrawDoc> = {}): PrizeDrawDoc {
  return {...newPrizeDrawDoc("t1", NOW), status: "live", prizes, ...over};
}

const entrant = (uid: string, lucky: number, prizeIds = ["p1"]): DrawEntrant => ({
  uid,
  displayName: uid.toUpperCase(),
  photoUrl: null,
  luckyNumber: lucky,
  prizeIds,
});

const entrants = [entrant("u1", 1), entrant("u2", 2), entrant("u3", 3, ["p1", "p2"])];

describe("eligibleEntrants", () => {
  it("só quem está na lista do brinde, ordenado pelo número da sorte", () => {
    const list = eligibleEntrants(doc([prize(), prize({id: "p2"})]), "p2", entrants, null);
    assert.deepEqual(list.map((e) => e.uid), ["u3"]);
  });

  it("exclui quem já tem award no brinde, em qualquer status", () => {
    const d = doc([prize({quantity: 3, awards: [award({uid: "u1", status: "absent"})]})]);
    assert.deepEqual(eligibleEntrants(d, "p1", entrants, null).map((e) => e.uid), ["u2", "u3"]);
  });

  it("onePrizePerAthlete exclui quem ganhou (pending|delivered) em outro brinde", () => {
    const d = doc([
      prize({quantity: 3}),
      prize({id: "p2", awards: [award({uid: "u2", status: "delivered"}), award({index: 1, uid: "u3", status: "unmet"})]}),
    ]);
    assert.deepEqual(eligibleEntrants(d, "p1", entrants, null).map((e) => e.uid), ["u1", "u3"]);
    const off = {...d, rules: {...d.rules, onePrizePerAthlete: false}};
    assert.deepEqual(eligibleEntrants(off, "p1", entrants, null).map((e) => e.uid), ["u1", "u2", "u3"]);
  });

  it("brinde `registered` reconfere a inscrição paga na hora", () => {
    const d = doc([prize({eligibility: "registered"})]);
    assert.deepEqual(eligibleEntrants(d, "p1", entrants, new Set(["u2"])).map((e) => e.uid), ["u2"]);
  });
});

describe("computeNextAward", () => {
  const base = (d: PrizeDrawDoc, over: Partial<Parameters<typeof computeNextAward>[0]> = {}) =>
    computeNextAward({doc: d, prizeId: "p1", expectedAwardIndex: d.prizes[0]!.awards.length, entrants, paidUids: null, random: first, now: NOW, ...over});

  it("sorteia com o acaso injetado, grava award, log e código", () => {
    const d = doc([prize({quantity: 2})]);
    const out = base(d, {random: (max) => max - 1});
    assert.equal(out.kind, "drawn");
    if (out.kind !== "drawn") return;
    assert.equal(out.award.uid, "u3");
    assert.equal(out.award.index, 0);
    assert.equal(out.award.status, "pending");
    assert.equal(out.award.luckyNumber, 3);
    assert.equal(out.doc.prizes[0]!.awards.length, 1);
    assert.equal(d.prizes[0]!.awards.length, 0, "não muta o doc de entrada");
    const entry = out.doc.log[out.doc.log.length - 1]!;
    assert.equal(entry.kind, "drawn");
    assert.equal(entry.eligibleCount, 3);
    assert.equal(out.doc.headHash, entry.hash);
    assert.deepEqual(verifyPrizeLogChain(out.doc.genesisHash, out.doc.log), {ok: true});
    assert.match(out.pickupCode, /^BR-[A-Z2-9]{4}$/);
  });

  it("é idempotente pelo índice: índice velho volta `stale` sem sortear", () => {
    const d = doc([prize({quantity: 2, awards: [award()]})]);
    const out = base(d, {expectedAwardIndex: 0});
    assert.deepEqual(out, {kind: "stale", currentIndex: 1});
  });

  it("`exhausted` quando não sobra unidade", () => {
    assert.deepEqual(base(doc([prize({awards: [award()]})])), {kind: "exhausted"});
  });

  it("`absent` e `unmet` liberam a unidade para novo sorteio", () => {
    const d = doc([prize({awards: [award({status: "absent"}), award({index: 1, uid: "u2", status: "unmet"})]})]);
    const out = base(d);
    assert.equal(out.kind, "drawn");
    if (out.kind === "drawn") {
      assert.equal(out.award.uid, "u3");
      assert.equal(out.award.index, 2);
    }
  });

  it("`no_eligible` quando ninguém sobra", () => {
    assert.deepEqual(base(doc([prize()]), {entrants: []}), {kind: "no_eligible"});
  });

  it("recusa sortear fora do ar ou brinde não publicado", () => {
    assert.throws(() => base(doc([prize()], {status: "open"})), HttpsError);
    assert.throws(() => base(doc([prize({status: "draft"})])), HttpsError);
  });
});

describe("applyResolution", () => {
  const withReq = prize({
    quantity: 1,
    requirements: [{id: "r1", type: "follow", handle: "@loja", url: null, text: null}],
    awards: [award()],
  });

  it("entrega a partir de pending e registra no log", () => {
    const out = applyResolution(doc([withReq]), {prizeId: "p1", awardIndex: 0, outcome: "delivered", unmetRequirementId: null, checkedRequirementIds: ["r1"]}, NOW);
    const a = out.prizes[0]!.awards[0]!;
    assert.equal(a.status, "delivered");
    assert.deepEqual(a.checkedRequirementIds, ["r1"]);
    assert.equal(out.log[out.log.length - 1]!.kind, "delivered");
    assert.equal(out.headHash, out.log[out.log.length - 1]!.hash);
  });

  it("unmet exige um requisito do brinde", () => {
    const d = doc([withReq]);
    assert.throws(() => applyResolution(d, {prizeId: "p1", awardIndex: 0, outcome: "unmet", unmetRequirementId: null, checkedRequirementIds: []}, NOW), HttpsError);
    assert.throws(() => applyResolution(d, {prizeId: "p1", awardIndex: 0, outcome: "unmet", unmetRequirementId: "rx", checkedRequirementIds: []}, NOW), HttpsError);
    const ok = applyResolution(d, {prizeId: "p1", awardIndex: 0, outcome: "unmet", unmetRequirementId: "r1", checkedRequirementIds: []}, NOW);
    assert.equal(ok.prizes[0]!.awards[0]!.unmetRequirementId, "r1");
  });

  it("não resolve duas vezes (sem desfazer)", () => {
    const d = doc([{...withReq, awards: [award({status: "absent"})]}]);
    assert.throws(() => applyResolution(d, {prizeId: "p1", awardIndex: 0, outcome: "delivered", unmetRequirementId: null, checkedRequirementIds: []}, NOW), HttpsError);
  });
});

describe("evaluateJoin", () => {
  const reqPrize = prize({id: "p2", requirements: [{id: "r1", type: "follow", handle: "@loja", url: null, text: null}, {id: "r2", type: "custom", handle: null, url: null, text: "Postar"}]});
  const d = doc([prize({eligibility: "registered"}), reqPrize, prize({id: "p3", status: "draft"})], {status: "open"});
  const run = (over: Partial<Parameters<typeof evaluateJoin>[0]> = {}) =>
    evaluateJoin({doc: d, prizeIds: ["p1", "p2", "p3"], declared: {p2: ["r1", "r2"]}, instagramHandle: "@ana", isRegistered: true, ...over});

  it("aceita o que cumpre tudo", () => {
    assert.deepEqual(run(), {joined: ["p1", "p2"], rejected: [{prizeId: "p3", reason: "not_published"}]});
  });

  it("recusa não inscrito em brinde `registered`", () => {
    assert.deepEqual(run({isRegistered: false, prizeIds: ["p1"]}).rejected, [{prizeId: "p1", reason: "not_registered"}]);
  });

  it("recusa sem declarar todos os requisitos", () => {
    assert.deepEqual(run({declared: {p2: ["r1"]}, prizeIds: ["p2"]}).rejected, [{prizeId: "p2", reason: "missing_requirements"}]);
  });

  it("recusa brinde com requisito sem instagram", () => {
    assert.deepEqual(run({instagramHandle: null, prizeIds: ["p2"]}).rejected, [{prizeId: "p2", reason: "missing_instagram"}]);
  });

  it("recusa tudo com o sorteio encerrado e brinde desconhecido como não publicado", () => {
    assert.deepEqual(run({doc: {...d, status: "closed"}, prizeIds: ["p1"]}).rejected, [{prizeId: "p1", reason: "closed"}]);
    assert.deepEqual(run({prizeIds: ["nope"]}).rejected, [{prizeId: "nope", reason: "not_published"}]);
  });
});

describe("applyPrizeUpsert / removePrize", () => {
  const input = (over: Partial<PrizeInput> = {}): PrizeInput => ({
    id: null,
    name: "Viseira",
    quantity: 2,
    sponsorName: "Loja",
    imageUrl: null,
    eligibility: "all",
    requirements: [{id: null, type: "follow", handle: "@loja", url: null, text: null}],
    status: "published",
    ...over,
  });
  let n = 0;
  const newId = () => `id${++n}`;

  it("cria brinde com ids gerados e abre o sorteio", () => {
    const out = applyPrizeUpsert(doc([], {status: "draft"}), input(), newId);
    assert.equal(out.prizes.length, 1);
    assert.equal(out.status, "open");
    assert.ok(out.prizes[0]!.requirements[0]!.id);
    assert.equal(out.prizeId, out.prizes[0]!.id);
  });

  it("com awards só muda nome/foto/apoiador e aumenta quantidade", () => {
    const d = doc([prize({quantity: 2, awards: [award()]})]);
    const ok = applyPrizeUpsert(d, input({id: "p1", name: "Nova", quantity: 3, requirements: [], eligibility: "all"}), newId);
    assert.equal(ok.prizes[0]!.name, "Nova");
    assert.equal(ok.prizes[0]!.quantity, 3);
    assert.throws(() => applyPrizeUpsert(d, input({id: "p1", quantity: 1, requirements: []}), newId), HttpsError);
    assert.throws(() => applyPrizeUpsert(d, input({id: "p1", quantity: 2}), newId), HttpsError);
    assert.throws(() => applyPrizeUpsert(d, input({id: "p1", eligibility: "registered", requirements: []}), newId), HttpsError);
  });

  it("remove só sem awards", () => {
    assert.equal(removePrize(doc([prize()], {status: "open"}), "p1").status, "draft");
    assert.throws(() => removePrize(doc([prize({awards: [award()]})]), "p1"), HttpsError);
  });
});

describe("pickupCode", () => {
  it("formato BR-XXXX sem caracteres ambíguos", () => {
    const code = pickupCode(first);
    assert.match(code, /^BR-[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{4}$/);
    assert.doesNotMatch(pickupCode((max) => max - 1), /[01IOL]/);
  });
});
