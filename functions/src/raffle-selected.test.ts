import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import {parseParticipantUids, parseRaffleInput} from "./raffle-input";
import {applyRaffleEdit, joinGate, newRaffleDoc} from "./raffle-logic";
import {entryModeOf, isNoSignupMode} from "./raffle-model";
import {firstFreeLuckyNumber, orderByName, selectedEntry, selectionDiff} from "./raffle-selected";

const DAY = 86_400_000;
const NOW = 1_800_000_000_000;
const now = Timestamp.fromMillis(NOW);
let counter = 0;
const newId = () => `id${++counter}`;

const base = {
  title: "Kit Bolo de Cenoura",
  closesAt: NOW + 10 * DAY,
  prizes: [{name: "Kit", quantity: 1}],
  requirements: [{kind: "profile_complete"}],
};

describe("modalidade atletas escolhidos (selected)", () => {
  it("é lida como selected e não tem inscrição", () => {
    assert.equal(entryModeOf({entryMode: "selected"}), "selected");
    assert.equal(isNoSignupMode("selected"), true);
    assert.equal(isNoSignupMode("everyone"), true);
    assert.equal(isNoSignupMode("signup"), false);
  });

  it("parse leva a lista sem repetição e só no selected", () => {
    const input = parseRaffleInput({...base, entryMode: "selected", participantUids: ["u1", "u2", "u1", " "]});
    assert.deepEqual(input.participantUids, ["u1", "u2"]);
    assert.equal(parseRaffleInput({...base, participantUids: ["u1"]}).participantUids, null);
    assert.deepEqual(parseRaffleInput({...base, entryMode: "selected"}).participantUids, []);
  });

  it("recusa declarados, desliga a indicação e valida os uids", () => {
    assert.throws(
      () => parseRaffleInput({...base, entryMode: "selected", requirements: [{kind: "custom", text: "x"}]}),
      /atletas escolhidos não aceita requisitos que o atleta declara/,
    );
    const input = parseRaffleInput({
      ...base, entryMode: "selected", referral: {enabled: true, ticketsPerReferral: 2, maxBonusTickets: 5},
    });
    assert.equal(input.referral.enabled, false);
    assert.throws(() => parseParticipantUids("u1"), /Lista de atletas/);
    assert.throws(() => parseParticipantUids(["users/u1"]), /Atleta inválido/);
    assert.throws(() => parseParticipantUids(Array.from({length: 2001}, (_, i) => `u${i}`)), /No máximo 2000/);
  });

  it("inscrição pelo atleta é recusada", () => {
    const closesAt = Timestamp.fromMillis(NOW + DAY);
    assert.deepEqual(joinGate({status: "open", closesAt, entryMode: "selected"}, NOW), {
      ok: false, reason: "invite_only",
    });
  });

  it("editar o rascunho preserva os contadores das entradas escolhidas", () => {
    const input = parseRaffleInput({...base, entryMode: "selected", participantUids: ["u1"]});
    const draft = {...newRaffleDoc("AbCdEfGh23", input, now, newId), entrantCount: 3, ticketCount: 3, nextLuckyNumber: 4};
    const result = applyRaffleEdit(draft, parseRaffleInput({...base, entryMode: "selected", title: "Kit novo"}), now, newId);
    assert.ok("doc" in result);
    assert.equal(result.doc.title, "Kit novo");
    assert.equal(result.doc.entrantCount, 3);
    assert.equal(result.doc.ticketCount, 3);
    assert.equal(result.doc.nextLuckyNumber, 4);
  });
});

describe("selectionDiff / números da sorte", () => {
  it("separa quem entra e quem sai", () => {
    assert.deepEqual(selectionDiff(["a", "b", "c"], ["b", "d", "a"]), {add: ["d"], remove: ["c"]});
    assert.deepEqual(selectionDiff([], ["a"]), {add: ["a"], remove: []});
    assert.deepEqual(selectionDiff(["a"], []), {add: [], remove: ["a"]});
  });

  it("primeiro número livre não repete um já usado", () => {
    assert.equal(firstFreeLuckyNumber(1, []), 1);
    assert.equal(firstFreeLuckyNumber(1, [1, 2, 7]), 8);
    assert.equal(firstFreeLuckyNumber(10, [3]), 10);
  });

  it("novos escolhidos numerados em ordem alfabética", () => {
    const users = new Map<string, Record<string, unknown>>([
      ["u1", {fullName: "Zuleica Prado"}],
      ["u2", {fullName: "Ana Lima"}],
      ["u3", {fullName: "Érica Souza"}],
    ]);
    assert.deepEqual(orderByName(["u1", "u2", "u3"], users), ["u2", "u3", "u1"]);
  });

  it("entrada do escolhido tem 1 chance e quem escolheu", () => {
    const entry = selectedEntry({
      uid: "u1",
      user: {fullName: "Mariana Souza Lima", profilePhotoUrl: "https://x/p.jpg", instagramHandle: "@mari"},
      luckyNumber: 7,
      refCode: "ABC234",
      addedBy: "admin1",
      now,
    });
    assert.equal(entry.publicName, "Mariana L.");
    assert.equal(entry.photoUrl, "https://x/p.jpg");
    assert.equal(entry.tickets, 1);
    assert.equal(entry.luckyNumber, 7);
    assert.equal(entry.instagramHandle, "@mari");
    assert.equal(entry.addedBy, "admin1");
    assert.deepEqual(entry.declarations, {});
    assert.equal(entry.referredBy, null);
  });
});
