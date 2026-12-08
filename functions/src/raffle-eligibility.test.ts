import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import {
  countPaidTournaments,
  countValidBookings,
  evaluateRequirement,
  unmetAutomatic,
  type AthleteFacts,
} from "./raffle-eligibility";
import type {RaffleRequirement} from "./raffle-model";

const req = (over: Partial<RaffleRequirement>): RaffleRequirement => ({
  id: "r1",
  kind: "profile_complete",
  sports: null,
  state: null,
  city: null,
  min: null,
  before: null,
  handle: null,
  url: null,
  text: null,
  ...over,
});

const readyUser = {
  onboardingCompleted: true,
  phoneNumber: "62999990000",
  city: "Goiânia",
  state: "GO",
  phoneVerified: true,
  sportOnboarding: {levelsBySport: {beachTennis: "C"}, primarySportId: "beachTennis"},
};

const facts = (over: Partial<AthleteFacts> = {}): AthleteFacts => ({
  user: readyUser,
  accountCreatedMs: 1_700_000_000_000,
  paidTournaments: 0,
  bookings: 0,
  ...over,
});

describe("evaluateRequirement", () => {
  it("gênero segue o cadastro (\"Masculino\", \"M\"...); sem gênero não passa", () => {
    const male = req({kind: "gender", gender: "M"});
    const female = req({kind: "gender", gender: "F"});
    assert.equal(evaluateRequirement(male, facts({user: {...readyUser, gender: "Masculino"}})).met, true);
    assert.equal(evaluateRequirement(male, facts({user: {...readyUser, gender: "M"}})).met, true);
    assert.equal(evaluateRequirement(male, facts({user: {...readyUser, gender: "Feminino"}})).met, false);
    assert.equal(evaluateRequirement(female, facts({user: {...readyUser, gender: "Feminino"}})).met, true);
    assert.equal(evaluateRequirement(female, facts({user: readyUser})).met, false);
    assert.equal(evaluateRequirement(female, facts({user: null})).met, false);
  });

  it("cadastro completo segue a régua da inscrição em torneio", () => {
    assert.equal(evaluateRequirement(req({}), facts()).met, true);
    assert.equal(evaluateRequirement(req({}), facts({user: {onboardingCompleted: true}})).met, false);
    assert.equal(evaluateRequirement(req({}), facts({user: null})).met, false);
  });

  it("telefone verificado exige o selo do SMS", () => {
    const r = req({kind: "phone_verified"});
    assert.equal(evaluateRequirement(r, facts()).met, true);
    assert.equal(evaluateRequirement(r, facts({user: {...readyUser, phoneVerified: false}})).met, false);
  });

  it("esporte casa com qualquer um da lista", () => {
    assert.equal(evaluateRequirement(req({kind: "sport", sports: ["footvolley", "beachTennis"]}), facts()).met, true);
    assert.equal(evaluateRequirement(req({kind: "sport", sports: ["beachVolleyball"]}), facts()).met, false);
  });

  it("local confere UF e, se houver, a cidade sem acento", () => {
    assert.equal(evaluateRequirement(req({kind: "location", state: "GO"}), facts()).met, true);
    assert.equal(evaluateRequirement(req({kind: "location", state: "GO", city: "goiania"}), facts()).met, true);
    assert.equal(evaluateRequirement(req({kind: "location", state: "GO", city: "Anápolis"}), facts()).met, false);
    assert.equal(evaluateRequirement(req({kind: "location", state: "SP"}), facts()).met, false);
  });

  it("local entende o formato legado 'Cidade · UF'", () => {
    const legacy = facts({user: {city: "Goiânia · GO"}});
    assert.equal(evaluateRequirement(req({kind: "location", state: "GO", city: "Goiânia"}), legacy).met, true);
  });

  it("mínimos mostram o progresso", () => {
    const r = evaluateRequirement(req({kind: "min_tournaments", min: 2}), facts({paidTournaments: 1}));
    assert.equal(r.met, false);
    assert.equal(r.progress, "1 de 2 torneios");
    const b = evaluateRequirement(req({kind: "min_bookings", min: 1}), facts({bookings: 4}));
    assert.equal(b.met, true);
    assert.equal(b.progress, "1 de 1 reserva");
  });

  it("conta criada até a data", () => {
    const r = req({kind: "account_before", before: Timestamp.fromMillis(1_750_000_000_000)});
    assert.equal(evaluateRequirement(r, facts()).met, true);
    assert.equal(evaluateRequirement(r, facts({accountCreatedMs: 1_760_000_000_000})).met, false);
    assert.equal(evaluateRequirement(r, facts({accountCreatedMs: null})).met, false);
  });

  it("declarados voltam null (quem responde é o atleta)", () => {
    const r = evaluateRequirement(req({kind: "follow", handle: "@nexago.app"}), facts());
    assert.equal(r.met, null);
    assert.deepEqual(unmetAutomatic([r]), []);
  });
});

describe("contagens", () => {
  it("torneios distintos com inscrição paga e fora da espera", () => {
    const n = countPaidTournaments([
      {tournamentId: "t1", isPaid: true},
      {tournamentId: "t1", isPaid: true},
      {tournamentId: "t2", isPaid: true, waitlist: true},
      {tournamentId: "t3", isPaid: false},
      {tournamentId: "t4", isPaid: true},
    ]);
    assert.equal(n, 2);
  });

  it("reservas sem as que não valeram", () => {
    const n = countValidBookings([
      {status: "confirmed"},
      {status: "completed"},
      {status: "cancelled"},
      {status: "pending_payment"},
      {status: "expired"},
    ]);
    assert.equal(n, 2);
  });
});
