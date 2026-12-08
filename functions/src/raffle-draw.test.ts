import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import {pickByTicket, prizeSlots, resolveWinner, runWeightedDraw, type DrawCandidate} from "./raffle-draw";
import {publicNameOf, ticketsFor} from "./raffle-model";

const c = (uid: string, luckyNumber: number, tickets = 1): DrawCandidate => ({
  uid,
  publicName: uid,
  photoUrl: null,
  luckyNumber,
  tickets,
});

/** Acaso determinístico: devolve a sequência dada, em módulo `max`. */
const seq = (values: number[]) => {
  let i = 0;
  return (max: number) => values[i++ % values.length]! % max;
};

const prize = (id: string, quantity = 1) => ({id, name: id, quantity, sponsorName: null, imageUrl: null});

describe("pickByTicket", () => {
  it("acha o dono do bilhete pela soma acumulada", () => {
    const pool = [c("a", 1, 1), c("b", 2, 3), c("c", 3, 2)];
    assert.equal(pickByTicket(pool, 0), 0);
    assert.equal(pickByTicket(pool, 1), 1);
    assert.equal(pickByTicket(pool, 3), 1);
    assert.equal(pickByTicket(pool, 4), 2);
    assert.equal(pickByTicket(pool, 5), 2);
  });
});

describe("prizeSlots", () => {
  it("abre uma vaga por unidade, na ordem dos prêmios", () => {
    assert.deepEqual(prizeSlots([prize("p1", 2), prize("p2", 1)]), ["p1", "p1", "p2"]);
  });
});

describe("runWeightedDraw", () => {
  it("sorteia ganhadores e suplentes sem repetir ninguém", async () => {
    const out = await runWeightedDraw({
      candidates: [c("a", 1), c("b", 2), c("c", 3), c("d", 4)],
      prizes: [prize("p1", 2)],
      alternates: 1,
      randomIndex: seq([0, 0, 0]),
      isStillEligible: async () => true,
    });
    assert.deepEqual(out.winners.map((w) => [w.slot, w.prizeId, w.uid]), [[0, "p1", "a"], [1, "p1", "b"]]);
    assert.deepEqual(out.alternates.map((a) => a.uid), ["c"]);
    assert.equal(out.skipped.length, 0);
  });

  it("pondera pelas chances", async () => {
    // a tem 1 bilhete (0), b tem 3 (1..3): bilhete 2 cai em b.
    const out = await runWeightedDraw({
      candidates: [c("a", 1, 1), c("b", 2, 3)],
      prizes: [prize("p1")],
      alternates: 0,
      randomIndex: seq([2]),
      isStillEligible: async () => true,
    });
    assert.equal(out.winners[0]!.uid, "b");
  });

  it("pula quem perdeu requisito e segue sorteando", async () => {
    const out = await runWeightedDraw({
      candidates: [c("a", 1), c("b", 2), c("c", 3)],
      prizes: [prize("p1")],
      alternates: 1,
      randomIndex: seq([0]),
      isStillEligible: async (x) => x.uid !== "a",
    });
    assert.deepEqual(out.skipped.map((s) => s.uid), ["a"]);
    assert.equal(out.winners[0]!.uid, "b");
    assert.deepEqual(out.alternates.map((a) => a.uid), ["c"]);
  });

  it("com pouca gente, sobra vaga sem ganhador", async () => {
    const out = await runWeightedDraw({
      candidates: [c("a", 1)],
      prizes: [prize("p1", 3)],
      alternates: 2,
      randomIndex: seq([0]),
      isStillEligible: async () => true,
    });
    assert.equal(out.winners.length, 1);
    assert.equal(out.alternates.length, 0);
  });

  it("não depende da ordem de chegada dos candidatos", async () => {
    const run = (cands: DrawCandidate[]) => runWeightedDraw({
      candidates: cands,
      prizes: [prize("p1")],
      alternates: 1,
      randomIndex: seq([1, 0]),
      isStillEligible: async () => true,
    });
    const a = await run([c("a", 1), c("b", 2), c("c", 3)]);
    const b = await run([c("c", 3), c("a", 1), c("b", 2)]);
    assert.deepEqual(a, b);
  });
});

describe("resolveWinner", () => {
  const now = Timestamp.fromMillis(1_800_000_000_000);
  const winners = [{
    slot: 0, prizeId: "p1", uid: "a", publicName: "A", photoUrl: null, luckyNumber: 1, tickets: 1,
    status: "pending" as const, fromAlternate: false, reason: null, resolvedAt: null,
  }];
  const alternatesList = [
    {uid: "b", publicName: "B", photoUrl: null, luckyNumber: 2, tickets: 1, promoted: false},
    {uid: "c", publicName: "C", photoUrl: null, luckyNumber: 3, tickets: 1, promoted: false},
  ];

  it("entrega sem mexer nos suplentes", () => {
    const r = resolveWinner({winners, alternatesList, slot: 0, outcome: "delivered", reason: null, now});
    assert.ok(r.ok);
    assert.equal(r.winners[0]!.status, "delivered");
    assert.equal(r.promoted, null);
  });

  it("desclassificar promove o 1º suplente para o mesmo prêmio", () => {
    const r = resolveWinner({winners, alternatesList, slot: 0, outcome: "disqualified", reason: "não seguiu", now});
    assert.ok(r.ok);
    assert.equal(r.winners[0]!.status, "disqualified");
    assert.equal(r.winners[0]!.reason, "não seguiu");
    assert.equal(r.promoted?.uid, "b");
    assert.equal(r.promoted?.prizeId, "p1");
    assert.equal(r.promoted?.slot, 1);
    assert.equal(r.promoted?.fromAlternate, true);
    assert.deepEqual(r.alternatesList.map((a) => a.promoted), [true, false]);
  });

  it("recusa resolver duas vezes", () => {
    const first = resolveWinner({winners, alternatesList, slot: 0, outcome: "delivered", reason: null, now});
    assert.ok(first.ok);
    const again = resolveWinner({
      winners: first.winners, alternatesList, slot: 0, outcome: "delivered", reason: null, now,
    });
    assert.deepEqual(again, {ok: false, reason: "not_pending"});
  });

  it("sem suplente, a vaga fica sem ganhador", () => {
    const used = alternatesList.map((a) => ({...a, promoted: true}));
    const r = resolveWinner({winners, alternatesList: used, slot: 0, outcome: "disqualified", reason: "x", now});
    assert.ok(r.ok);
    assert.equal(r.promoted, null);
  });
});

describe("ticketsFor / publicNameOf", () => {
  it("soma o bônus de indicação com teto", () => {
    const ref = {enabled: true, ticketsPerReferral: 2, maxBonusTickets: 5};
    assert.equal(ticketsFor(ref, 0), 1);
    assert.equal(ticketsFor(ref, 2), 5);
    assert.equal(ticketsFor(ref, 10), 6);
    assert.equal(ticketsFor({...ref, enabled: false}, 10), 1);
  });

  it("mostra primeiro nome e inicial do último sobrenome", () => {
    assert.equal(publicNameOf("Mariana Souza Lima"), "Mariana L.");
    assert.equal(publicNameOf("Mariana"), "Mariana");
    assert.equal(publicNameOf("  "), "Atleta");
  });
});
