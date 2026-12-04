import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {HttpsError} from "firebase-functions/v2/https";
import {
  normalizeInstagramHandle,
  parseDrawAt,
  parseJoinInput,
  parsePrizeInput,
  parseResolveInput,
} from "./prize-draw-input";
import {paidUidsFromInscriptions} from "./prize-draw-eligibility";

describe("normalizeInstagramHandle", () => {
  it("normaliza para @minúsculo e trata vazio como null", () => {
    assert.equal(normalizeInstagramHandle("Ana.Silva"), "@ana.silva");
    assert.equal(normalizeInstagramHandle(" @ana_1 "), "@ana_1");
    assert.equal(normalizeInstagramHandle(""), null);
    assert.equal(normalizeInstagramHandle(undefined), null);
  });

  it("recusa link e caracteres inválidos", () => {
    assert.throws(() => normalizeInstagramHandle("https://instagram.com/ana"), HttpsError);
    assert.throws(() => normalizeInstagramHandle("ana silva"), HttpsError);
  });
});

describe("parsePrizeInput", () => {
  const ok = {name: "Camiseta", quantity: 2, eligibility: "registered", status: "draft", requirements: []};

  it("aceita o mínimo", () => {
    const p = parsePrizeInput(ok);
    assert.equal(p.id, null);
    assert.equal(p.sponsorName, null);
  });

  it("valida quantidade, elegibilidade, máx. 5 requisitos e texto do custom", () => {
    assert.throws(() => parsePrizeInput({...ok, quantity: 0}), HttpsError);
    assert.throws(() => parsePrizeInput({...ok, eligibility: "vip"}), HttpsError);
    const req = {type: "follow", handle: "@loja"};
    assert.throws(() => parsePrizeInput({...ok, requirements: Array(6).fill(req)}), HttpsError);
    assert.throws(() => parsePrizeInput({...ok, requirements: [{type: "custom"}]}), HttpsError);
    assert.throws(() => parsePrizeInput({...ok, imageUrl: "http://x"}), HttpsError);
  });
});

describe("parseJoinInput / parseResolveInput / parseDrawAt", () => {
  it("join exige brindes e normaliza o instagram", () => {
    assert.throws(() => parseJoinInput({tournamentId: "t1", prizeIds: []}), HttpsError);
    const j = parseJoinInput({tournamentId: "t1", prizeIds: ["p1", "p1"], declaredRequirementIds: {p1: ["r1"]}, instagramHandle: "Ana"});
    assert.deepEqual(j.prizeIds, ["p1"]);
    assert.deepEqual(j.declared, {p1: ["r1"]});
    assert.equal(j.instagramHandle, "@ana");
  });

  it("resolve valida o outcome", () => {
    assert.throws(() => parseResolveInput({tournamentId: "t1", prizeId: "p1", awardIndex: 0, outcome: "x"}), HttpsError);
    assert.equal(parseResolveInput({tournamentId: "t1", prizeId: "p1", awardIndex: 0, outcome: "absent"}).outcome, "absent");
  });

  it("drawAt: ausente, nulo, ISO", () => {
    assert.equal(parseDrawAt(undefined), undefined);
    assert.equal(parseDrawAt(null), null);
    assert.equal(parseDrawAt("2026-12-05T18:00:00Z"), Date.parse("2026-12-05T18:00:00Z"));
    assert.throws(() => parseDrawAt("amanhã"), HttpsError);
  });
});

describe("paidUidsFromInscriptions", () => {
  it("só pagas, fora da lista de espera e do torneio pedido", () => {
    const uids = paidUidsFromInscriptions([
      {tournamentId: "t1", isPaid: true, participantUids: ["a", "b"]},
      {tournamentId: "t1", isPaid: true, waitlist: true, participantUids: ["c"]},
      {tournamentId: "t1", isPaid: false, participantUids: ["d"]},
      {tournamentId: "t2", isPaid: true, participantUids: ["e"]},
    ], "t1");
    assert.deepEqual([...uids].sort(), ["a", "b"]);
  });
});
