import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore, type DocData} from "../fake-firestore.test-helper";
import {ORGANIZER_ACTIONS, dispatchLadderAction} from "./ladder-callables";
import {ladderLeagueDoc, syncLadderLeague} from "./ladder-league";

const LADDER: DocData = {
  managerId: "org",
  name: "Liga Padel 2027",
  sport: "padel",
  timezone: "America/Sao_Paulo",
  status: "running",
  divisions: [
    {id: "masculino", label: "Masculino", categories: ["A", "B"]},
    {id: "feminino", label: "Feminino", categories: ["A"]},
  ],
  roundDurationDays: 21,
  firstRoundStartsOn: "2027-02-01",
  currentRound: 2,
  finalRound: 4,
  scoringProfile: {},
  acceptsNewcomers: true,
};

function league(patch: DocData = {}): DocData {
  const doc = ladderLeagueDoc("l1", {...LADDER, ...patch});
  assert.ok(doc);
  return doc as DocData;
}

function states(doc: DocData): unknown[] {
  return (doc.stages as DocData[]).map((s) => s.state);
}

describe("ladder · liga em escada (espelho em leagues)", () => {
  it("cada rodada vira uma etapa, com datas e situação próprias", () => {
    const doc = league();
    assert.equal(doc.format, "ladder");
    assert.equal(doc.ladderId, "l1");
    assert.deepEqual(states(doc), ["done", "current", "upcoming", "upcoming"]);
    const second = (doc.stages as DocData[])[1]!;
    assert.equal(second.name, "Rodada 2");
    assert.equal(second.dateLabel, "22/02 – 14/03");
    assert.deepEqual(second.tournamentIds, []);
    assert.equal(doc.completedStagesCount, 1);
    assert.equal(doc.plannedStagesCount, 4);
    assert.equal(doc.seasonLabel, "fev – abr 2027");
    assert.deepEqual((doc.categories as DocData[]).map((c) => c.genderType), ["male", "female"]);
  });

  it("entra na busca pelo nome e pela cidade", () => {
    const keywords = league({city: "Goiânia"}).keywords as string[];
    assert.ok(keywords.includes("padel"));
    assert.ok(keywords.includes("goiania"));
  });

  it("sem fim definido mostra a rodada atual e a próxima, sem data final", () => {
    const doc = league({finalRound: null});
    assert.deepEqual(states(doc), ["done", "current", "upcoming"]);
    assert.equal(doc.seasonEndAt, null);
    assert.equal(doc.seasonLabel, "a partir de fev 2027");
  });

  it("encerrada: só as rodadas jogadas, todas concluídas", () => {
    const doc = league({status: "closed", finalRound: null});
    assert.deepEqual(states(doc), ["done", "done"]);
    assert.equal(doc.listingStatus, "closed");
  });

  it("rascunho fica escondido até o organizador mostrar; rodando aparece, salvo se esconder", () => {
    const draft = {status: "draft", currentRound: 0};
    assert.equal(league(draft).listingStatus, "draft");
    assert.equal(league({...draft, listed: true}).listingStatus, "open");
    assert.deepEqual(states(league({...draft, listed: true})), ["upcoming", "upcoming", "upcoming", "upcoming"]);
    assert.equal(league().listingStatus, "open");
    assert.equal(league({listed: false}).listingStatus, "draft");
    assert.equal(league({listed: false}).ladderStatus, "running");
    assert.equal(league({status: "cancelled", listed: false}).listingStatus, "cancelled");
  });

  it("criar guarda cidade, organização e descrição; o espelho acompanha a edição e a exclusão", async () => {
    const fake = new FakeFirestore();
    const db = fake as unknown as Firestore;
    const act = (action: string, input: DocData) => dispatchLadderAction(
      ORGANIZER_ACTIONS, db, "org", {roles: ["organizer"]}, {action, ...input}, Date.UTC(2027, 0, 20, 15));
    const created = await act("create", {
      name: "Liga Teste", sport: "padel", firstRoundStartsOn: "2027-02-01", finalRound: 3,
      divisions: [{label: "Misto", categories: ["A"]}],
      city: " Goiânia ", state: "GO", organizationName: "Clube", description: "", listed: true,
    });
    const ladderId = String(created.result.ladderId);
    assert.equal(await syncLadderLeague(db, ladderId), "written");
    const doc = fake.store.get(`leagues/${ladderId}`)!;
    assert.equal(doc.city, "Goiânia");
    assert.equal(doc.organizationName, "Clube");
    assert.equal(doc.description, null);
    assert.equal(doc.listingStatus, "open");

    await act("update", {ladderId, city: "", listed: false});
    await syncLadderLeague(db, ladderId);
    assert.equal(fake.store.get(`leagues/${ladderId}`)!.city, null);
    assert.equal(fake.store.get(`leagues/${ladderId}`)!.listingStatus, "draft");

    fake.store.delete(`ladders/${ladderId}`);
    assert.equal(await syncLadderLeague(db, ladderId), "deleted");
    assert.equal(fake.store.has(`leagues/${ladderId}`), false);
  });
});
