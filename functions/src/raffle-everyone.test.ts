import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import {runWeightedDraw} from "./raffle-draw";
import {everyoneCandidates, uidsWithApp, type PoolMember} from "./raffle-everyone";
import {parseRaffleInput} from "./raffle-input";
import {applyRaffleEdit, joinGate, newRaffleDoc} from "./raffle-logic";
import {entryModeOf, type RaffleRequirement} from "./raffle-model";

const NOW = 1_800_000_000_000;
const DAY = 86_400_000;
let n = 0;
const newId = () => `id${++n}`;

const readyDoc = {
  fullName: "Ana Paula Souza",
  onboardingCompleted: true,
  phoneNumber: "62999990000",
  city: "Goiânia",
  state: "GO",
  sportOnboarding: {levelsBySport: {beachTennis: "C"}},
};

const member = (uid: string, over: Partial<PoolMember> = {}): PoolMember => ({
  uid,
  hasApp: true,
  doc: readyDoc,
  status: "active",
  isAthlete: true,
  createdAtMs: NOW - 100 * DAY,
  ...over,
});

const req = (over: Partial<RaffleRequirement>): RaffleRequirement => ({
  id: "r1", kind: "profile_complete", sports: null, state: null, city: null, min: null,
  before: null, handle: null, url: null, text: null, ...over,
});

describe("everyoneCandidates", () => {
  it("só entra atleta ativo com o app instalado, 1 chance e sem número da sorte", () => {
    const out = everyoneCandidates([
      member("a"),
      member("semApp", {hasApp: false}),
      member("inativo", {status: "inactive"}),
      member("nunca", {status: "never_signed_in"}),
      member("robo", {status: "review_bot"}),
      member("organizador", {isAthlete: false}),
    ], []);
    assert.deepEqual(out, [{uid: "a", publicName: "Ana S.", photoUrl: null, luckyNumber: null, tickets: 1}]);
  });

  it("filtra antes do sorteio pelos requisitos de perfil e conta", () => {
    const rio = member("rio", {doc: {...readyDoc, city: "Rio de Janeiro", state: "RJ"}});
    const nova = member("nova", {createdAtMs: NOW});
    const out = everyoneCandidates([member("a"), rio, nova], [
      req({kind: "location", state: "GO"}),
      req({id: "r2", kind: "account_before", before: Timestamp.fromMillis(NOW - DAY)}),
    ]);
    assert.deepEqual(out.map((c) => c.uid), ["a"]);
  });

  it("gênero filtra antes do sorteio", () => {
    const ana = member("ana", {doc: {...readyDoc, gender: "Feminino"}});
    const bruno = member("bruno", {doc: {...readyDoc, gender: "Masculino"}});
    const out = everyoneCandidates([ana, bruno, member("sem")], [req({kind: "gender", gender: "F"})]);
    assert.deepEqual(out.map((c) => c.uid), ["ana"]);
  });

  it("torneios e reservas não filtram aqui (ficam para quem for sorteado)", () => {
    const out = everyoneCandidates([member("a")], [req({kind: "min_tournaments", min: 3})]);
    assert.deepEqual(out.map((c) => c.uid), ["a"]);
  });

  it("sorteio sem número da sorte é estável pelo uid", async () => {
    const cands = everyoneCandidates([member("c"), member("a"), member("b")], []);
    const draw = (list: typeof cands) => runWeightedDraw({
      candidates: list, prizes: [{id: "p", name: "p", quantity: 1, sponsorName: null, imageUrl: null}],
      alternates: 1, randomIndex: () => 0, isStillEligible: async () => true,
    });
    const a = await draw(cands);
    const b = await draw([...cands].reverse());
    assert.deepEqual(a, b);
    assert.equal(a.winners[0]!.uid, "a");
    assert.equal(a.winners[0]!.luckyNumber, null);
  });
});

describe("uidsWithApp", () => {
  it("lê o uid só de users/{uid}/tokens/{id}", () => {
    const out = uidsWithApp([
      "users/u1/tokens/inst1",
      "users/u1/tokens/inst2",
      "users/u2/tokens/x",
      "arenas/a1/tokens/x",
      "users/u3/tokens",
    ]);
    assert.deepEqual([...out].sort(), ["u1", "u2"]);
  });
});

describe("modalidade de participação", () => {
  const base = {
    title: "Kit verão", closesAt: NOW + 10 * DAY, prizes: [{name: "Kit", quantity: 1}],
    requirements: [{kind: "profile_complete"}],
  };

  it("sem o campo continua sendo inscrição (sorteios antigos)", () => {
    assert.equal(parseRaffleInput(base).entryMode, "signup");
    assert.equal(entryModeOf({}), "signup");
    assert.equal(entryModeOf({entryMode: "everyone"}), "everyone");
  });

  it("todo mundo recusa requisito declarado e desliga a indicação", () => {
    assert.throws(
      () => parseRaffleInput({...base, entryMode: "everyone", requirements: [{kind: "follow", handle: "@x"}]}),
      /não aceita requisitos que o atleta declara/,
    );
    const input = parseRaffleInput({
      ...base, entryMode: "everyone", referral: {enabled: true, ticketsPerReferral: 2, maxBonusTickets: 5},
    });
    assert.equal(input.referral.enabled, false);
    assert.throws(() => parseRaffleInput({...base, entryMode: "todos"}), /Modalidade/);
  });

  it("a modalidade só muda no rascunho", () => {
    const now = Timestamp.fromMillis(NOW);
    const draft = newRaffleDoc("AbCdEfGh23", parseRaffleInput(base), now, newId);
    assert.equal(draft.entryMode, "signup");
    const toEveryone = applyRaffleEdit(draft, parseRaffleInput({...base, entryMode: "everyone"}), now, newId);
    assert.ok("doc" in toEveryone);
    assert.equal(toEveryone.doc.entryMode, "everyone");
    const open = {...toEveryone.doc, status: "open" as const};
    const back = applyRaffleEdit(open, parseRaffleInput({
      ...base, requirements: open.requirements.map((r) => ({...r, before: undefined})),
    }), now, newId);
    assert.ok("error" in back);
  });

  it("todo mundo não aceita inscrição", () => {
    const closesAt = Timestamp.fromMillis(NOW + DAY);
    assert.deepEqual(joinGate({status: "open", closesAt, entryMode: "everyone"}, NOW), {
      ok: false, reason: "no_signup_needed",
    });
    assert.deepEqual(joinGate({status: "open", closesAt}, NOW), {ok: true});
  });
});
