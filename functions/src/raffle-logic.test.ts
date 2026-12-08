import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import {parseJoinInput, parseRaffleInput, parseRefCode, parseRequirement, parseResolveWinnerInput} from "./raffle-input";
import {appendRaffleLog, entriesDigest, raffleGenesisHash, verifyRaffleLogChain} from "./raffle-log";
import {applyRaffleEdit, canDraw, joinGate, newRaffleDoc} from "./raffle-logic";

const DAY = 86_400_000;
const NOW = 1_800_000_000_000;
const now = Timestamp.fromMillis(NOW);
let counter = 0;
const newId = () => `id${++counter}`;

const baseInput = (over: Record<string, unknown> = {}) => ({
  title: "Raquete Drop Shot",
  description: "",
  closesAt: NOW + 10 * DAY,
  drawAt: NOW + 11 * DAY,
  prizes: [{name: "Raquete", quantity: 1}],
  requirements: [{kind: "profile_complete"}, {kind: "follow", handle: "@DropShot"}],
  referral: {enabled: true, ticketsPerReferral: 1, maxBonusTickets: 10},
  alternates: 3,
  ...over,
});

describe("parseRaffleInput", () => {
  it("normaliza e valida o básico", () => {
    const input = parseRaffleInput(baseInput());
    assert.equal(input.raffleId, null);
    assert.equal(input.prizes[0]!.quantity, 1);
    assert.equal(input.requirements[1]!.handle, "@dropshot");
    assert.equal(input.alternates, 3);
  });

  it("recusa sem prêmio e sorteio antes do fim das inscrições", () => {
    assert.throws(() => parseRaffleInput(baseInput({prizes: []})), /prêmio/);
    assert.throws(() => parseRaffleInput(baseInput({drawAt: NOW})), /depois do fim/);
  });

  it("cada tipo de requisito exige o seu campo", () => {
    assert.throws(() => parseRequirement({kind: "sport", sports: []}), /esporte/);
    assert.throws(() => parseRequirement({kind: "location", state: "Goiás"}), /UF/);
    assert.throws(() => parseRequirement({kind: "min_tournaments", min: 0}), /Mínimo/);
    assert.throws(() => parseRequirement({kind: "comment"}), /link do post/);
    assert.throws(() => parseRequirement({kind: "custom"}), /texto/);
    assert.throws(() => parseRequirement({kind: "magic"}), /Tipo/);
    assert.equal(parseRequirement({kind: "location", state: "go", city: "Goiânia"}).state, "GO");
    assert.equal(parseRequirement({kind: "account_before", beforeMs: NOW}).beforeMs, NOW);
    assert.throws(() => parseRequirement({kind: "gender"}), /gênero/);
    assert.throws(() => parseRequirement({kind: "gender", gender: "X"}), /gênero/);
    assert.equal(parseRequirement({kind: "gender", gender: "f"}).gender, "F");
    assert.equal(parseRequirement({kind: "sport", sports: ["beachTennis"]}).gender, null);
  });

  it("indicação desligada ignora os números", () => {
    assert.deepEqual(parseRaffleInput(baseInput({referral: {enabled: false}})).referral,
      {enabled: false, ticketsPerReferral: 1, maxBonusTickets: 10});
  });
});

describe("parseJoinInput / ref / resolve", () => {
  it("ref inválido vira null em vez de barrar a entrada", () => {
    assert.equal(parseRefCode("abc123"), "ABC123");
    assert.equal(parseRefCode("<script>"), null);
    const join = parseJoinInput({raffleId: "AbCdEfGh23", declaredRequirementIds: ["r1", "r1"], ref: "x"});
    assert.deepEqual(join.declaredRequirementIds, ["r1"]);
    assert.equal(join.ref, null);
  });

  it("desclassificar exige motivo", () => {
    assert.throws(() => parseResolveWinnerInput({raffleId: "AbCdEfGh23", slot: 0, outcome: "disqualified"}), /motivo/);
  });
});

describe("applyRaffleEdit", () => {
  const draftDoc = () => newRaffleDoc("AbCdEfGh23", parseRaffleInput(baseInput()), now, newId);

  it("rascunho aceita trocar tudo", () => {
    const r = applyRaffleEdit(draftDoc(), parseRaffleInput(baseInput({alternates: 0, prizes: [{name: "Bola", quantity: 2}]})), now, newId);
    assert.ok("doc" in r);
    assert.equal(r.doc.alternates, 0);
    assert.equal(r.doc.prizes[0]!.name, "Bola");
  });

  it("aberto com participante trava requisitos, mas aceita texto e prazo maior", () => {
    const open = {...draftDoc(), status: "open" as const, entrantCount: 5};
    const same = baseInput({
      title: "Novo título",
      closesAt: NOW + 12 * DAY,
      drawAt: NOW + 13 * DAY,
      prizes: [{id: open.prizes[0]!.id, name: "Raquete nova", quantity: 2}],
      requirements: open.requirements.map((r) => ({...r, before: undefined})),
    });
    const ok = applyRaffleEdit(open, parseRaffleInput(same), now, newId);
    assert.ok("doc" in ok, JSON.stringify(ok));
    assert.equal(ok.doc.title, "Novo título");
    assert.equal(ok.doc.prizes[0]!.quantity, 2);

    const reordered = {...open, referral: {maxBonusTickets: 10, enabled: true, ticketsPerReferral: 1}};
    assert.ok("doc" in applyRaffleEdit(reordered, parseRaffleInput(same), now, newId), "ordem das chaves não trava");
    const locked = applyRaffleEdit(open, parseRaffleInput({...same, alternates: 1}), now, newId);
    assert.ok("error" in locked);
    const shorter = applyRaffleEdit(open, parseRaffleInput({...same, closesAt: NOW + DAY, drawAt: null}), now, newId);
    assert.ok("error" in shorter);
    const fewer = applyRaffleEdit(open, parseRaffleInput({...same, prizes: [{id: "outro", name: "x", quantity: 1}]}), now, newId);
    assert.ok("error" in fewer);
  });

  it("sorteado não edita", () => {
    const r = applyRaffleEdit({...draftDoc(), status: "drawn"}, parseRaffleInput(baseInput()), now, newId);
    assert.ok("error" in r);
  });
});

describe("joinGate / canDraw", () => {
  const closesAt = Timestamp.fromMillis(NOW);
  it("aberto aceita até o prazo", () => {
    assert.deepEqual(joinGate({status: "open", closesAt}, NOW - 1), {ok: true});
    assert.deepEqual(joinGate({status: "open", closesAt}, NOW), {ok: false, reason: "closed"});
    assert.deepEqual(joinGate({status: "draft", closesAt}, NOW - 1), {ok: false, reason: "not_open"});
    assert.deepEqual(joinGate({status: "drawn", closesAt}, NOW - 1), {ok: false, reason: "closed"});
  });
  it("sorteia encerrado, ou aberto com prazo vencido", () => {
    assert.equal(canDraw({status: "open", closesAt}, NOW - 1), false);
    assert.equal(canDraw({status: "open", closesAt}, NOW), true);
    assert.equal(canDraw({status: "closed", closesAt}, NOW - DAY), true);
    assert.equal(canDraw({status: "drawn", closesAt}, NOW), false);
  });
});

describe("registro encadeado", () => {
  it("encadeia e acusa adulteração", () => {
    const genesis = raffleGenesisHash("AbCdEfGh23");
    const log = appendRaffleLog([], genesis, [
      {kind: "published", at: now, uid: null, prizeId: null, detail: null},
      {kind: "drawn", at: now, uid: "u1", prizeId: "p1", detail: "ganhador"},
    ]);
    assert.deepEqual(verifyRaffleLogChain(genesis, log), {ok: true});
    const tampered = log.map((e, i) => (i === 1 ? {...e, uid: "u2"} : e));
    assert.deepEqual(verifyRaffleLogChain(genesis, tampered), {ok: false, brokenAt: 2});
  });

  it("digest da lista não depende da ordem", () => {
    assert.equal(
      entriesDigest([{uid: "b", tickets: 2}, {uid: "a", tickets: 1}]),
      entriesDigest([{uid: "a", tickets: 1}, {uid: "b", tickets: 2}]),
    );
  });
});
