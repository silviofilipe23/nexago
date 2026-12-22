import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {scoringProfileFromRaw, type ScoringProfile} from "../sports/scoring";
import {SPORT_CATALOG} from "../sports/catalog";
import {cutIntoGroups, groupLayout, rotationFor} from "./ladder-groups";
import {gameWinner, rankGroup, tallyGroup, validateLadderGame, type LadderGame} from "./ladder-standings";
import {closeDivision, MAX_CONSECUTIVE_WALKOVERS, type ClosingEntry, type ClosingGroup} from "./ladder-close";
import {addDays, isMonday, localDateKey, roundWindow, shortDayLabel, zonedTimeMs} from "./ladder-calendar";
import {evaluateDeadlines, serverPick, type GroupScheduleState} from "./ladder-schedule";

const padel = SPORT_CATALOG.find((s) => s.code === "padel")!.scoringProfile!;
const PROFILE: ScoringProfile = {...scoringProfileFromRaw(padel)!, bestOf: 1};

function pairsOf(size: number): Map<string, number> {
  const count = new Map<string, number>();
  for (const g of rotationFor(size)) {
    for (const side of [g.sideA, g.sideB]) {
      const key = [...side].sort().join("-");
      count.set(key, (count.get(key) ?? 0) + 1);
    }
  }
  return count;
}

describe("ladder · grupos e rodízio", () => {
  it("corta a lista em grupos de 4 e põe os de 5 no fim (P2)", () => {
    assert.deepEqual(groupLayout(16), {sizes: [4, 4, 4, 4], idle: 0});
    assert.deepEqual(groupLayout(17), {sizes: [4, 4, 4, 5], idle: 0});
    assert.deepEqual(groupLayout(19), {sizes: [4, 5, 5, 5], idle: 0});
    assert.deepEqual(groupLayout(5), {sizes: [5], idle: 0});
  });

  it("lista curta demais: os que sobram folgam", () => {
    assert.deepEqual(groupLayout(7), {sizes: [4], idle: 3});
    assert.deepEqual(groupLayout(3), {sizes: [], idle: 3});
    assert.deepEqual(cutIntoGroups(["a", "b", "c", "d", "e", "f"]), {groups: [["a", "b", "c", "d"]], idle: ["e", "f"]});
  });

  it("grupo de 4: 3 jogos e cada par faz dupla uma vez", () => {
    const pairs = pairsOf(4);
    assert.equal(rotationFor(4).length, 3);
    assert.equal(pairs.size, 6);
    assert.ok([...pairs.values()].every((n) => n === 1));
    assert.deepEqual(rotationFor(4)[0], {sideA: [0, 3], sideB: [1, 2], sitsOut: null});
  });

  it("grupo de 5: 5 jogos, cada um folga uma vez e faz dupla uma vez com cada outro", () => {
    const games = rotationFor(5);
    assert.equal(games.length, 5);
    assert.deepEqual(games.map((g) => g.sitsOut), [0, 1, 2, 3, 4]);
    const pairs = pairsOf(5);
    assert.equal(pairs.size, 10);
    assert.ok([...pairs.values()].every((n) => n === 1));
    assert.deepEqual(games[0], {sideA: [1, 4], sideB: [2, 3], sitsOut: 0});
  });
});

function game(sideA: [string, string], sideB: [string, string], a: number, b: number, extra: Partial<LadderGame> = {}): LadderGame {
  return {sideA, sideB, sets: [{a, b, tb: a + b === 13 ? (a > b ? {a: 7, b: 4} : {a: 4, b: 7}) : null}], ...extra};
}

describe("ladder · placar e classificação", () => {
  it("set único do padel valida pelo perfil do catálogo com bestOf 1", () => {
    assert.deepEqual(validateLadderGame(game(["a", "b"], ["c", "d"], 6, 4), PROFILE), []);
    assert.deepEqual(validateLadderGame(game(["a", "b"], ["c", "d"], 7, 6), PROFILE), []);
    assert.notDeepEqual(validateLadderGame(game(["a", "b"], ["c", "d"], 6, 5), PROFILE), []);
    assert.notDeepEqual(validateLadderGame({sideA: ["a", "b"], sideB: ["c", "d"], sets: [{a: 6, b: 4}, {a: 6, b: 2}]}, PROFILE), []);
  });

  it("jogo interrompido: mais games vence, empate não dá vitória e os games contam no saldo", () => {
    const lead = game(["a", "b"], ["c", "d"], 4, 2, {interrupted: true});
    const tie = game(["a", "b"], ["c", "d"], 3, 3, {interrupted: true});
    assert.equal(gameWinner(lead, PROFILE), "A");
    assert.equal(gameWinner(tie, PROFILE), null);
    assert.deepEqual(validateLadderGame(tie, PROFILE), []);
    const t = tallyGroup(["a", "b", "c", "d"], [lead, tie], PROFILE);
    assert.deepEqual(t.map((x) => [x.wins, x.balance]), [[1, 2], [1, 2], [0, -2], [0, -2]]);
  });

  it("ordena por vitórias, saldo, desempate registrado e posição de início", () => {
    const ids = ["p1", "p2", "p3", "p4"];
    // p4 vence os 3 jogos; p1, p2 e p3 ficam com 1 vitória cada.
    const games = [
      game(["p1", "p4"], ["p2", "p3"], 6, 2),
      game(["p1", "p2"], ["p3", "p4"], 3, 6),
      game(["p1", "p3"], ["p2", "p4"], 4, 6),
    ];
    const ranked = rankGroup({athleteIds: ids, games, profile: PROFILE});
    assert.equal(ranked[0], "p4");
    const tally = new Map(tallyGroup(ids, games, PROFILE).map((t) => [t.uid, t]));
    const rest = ranked.slice(1);
    for (let i = 1; i < rest.length; i++) {
      const prev = tally.get(rest[i - 1]!)!;
      const cur = tally.get(rest[i]!)!;
      assert.ok(prev.wins > cur.wins || (prev.wins === cur.wins && prev.balance >= cur.balance));
    }
  });

  it("empate total: desempate registrado decide; sem ele, vale a posição no início da rodada", () => {
    const ids = ["p1", "p2", "p3", "p4"];
    const even = [
      game(["p1", "p4"], ["p2", "p3"], 6, 4),
      game(["p1", "p2"], ["p3", "p4"], 4, 6),
      game(["p1", "p3"], ["p2", "p4"], 6, 4),
    ];
    // p1, p3 e p4: 2 vitórias e saldo +2 cada; p2: nenhuma vitória.
    const noTb = rankGroup({athleteIds: ids, games: even, profile: PROFILE});
    assert.deepEqual(noTb, ["p1", "p3", "p4", "p2"]);
    const withTb = rankGroup({athleteIds: ids, games: even, profile: PROFILE, tiebreak: ["p4", "p1", "p3"]});
    assert.deepEqual(withTb, ["p4", "p1", "p3", "p2"]);
  });

  it("ordem manual do organizador vence o placar", () => {
    const ids = ["p1", "p2", "p3", "p4"];
    const manual = ["p3", "p1", "p4", "p2"];
    assert.deepEqual(rankGroup({athleteIds: ids, games: [], profile: PROFILE, manualOrder: manual}), manual);
  });
});

function playedGroup(ids: string[]): ClosingGroup {
  // Ordem final = ordem de entrada (imposta), para isolar o sobe e desce.
  return {athleteIds: ids, games: [], walkovers: [], hasResult: true, manualOrder: ids};
}

function entriesOf(ids: string[], category = "C", walkovers = 0): Map<string, ClosingEntry> {
  return new Map(ids.map((uid) => [uid, {category, consecutiveWalkovers: walkovers}]));
}

describe("ladder · sobe e desce (tabela do regulamento)", () => {
  const groups = ["A", "B", "C", "D"].map((g) => [1, 2, 3, 4].map((p) => `${p}${g}`));
  const all = groups.flat();

  it("reproduz os Grupos A a D do regulamento e o espelho no fim da lista", () => {
    const result = closeDivision({
      round: 1,
      profile: PROFILE,
      categories: ["A", "B", "C"],
      groups: groups.map(playedGroup),
      idle: [],
      entries: entriesOf(all),
    });
    assert.deepEqual(result.nextGroups.map((g) => [...g].sort()), [
      ["1A", "1B", "1C", "2A"],
      ["1D", "2B", "2C", "3A"],
      ["2D", "3B", "3C", "4A"],
      ["3D", "4B", "4C", "4D"],
    ]);
    // Dentro do grupo, quem veio de grupo mais alto fica na frente.
    assert.deepEqual(result.nextGroups[0], ["1A", "2A", "1B", "1C"]);
    assert.deepEqual(result.nextGroups[1], ["3A", "2B", "2C", "1D"]);
    assert.equal(result.nextOrder.length, 16);
  });

  it("quem termina no Grupo 1 vira categoria A; ninguém cai de categoria", () => {
    const entries = new Map(all.map((uid) => [uid, {category: uid.endsWith("A") ? "A" : "C", consecutiveWalkovers: 0}]));
    const result = closeDivision({
      round: 1, profile: PROFILE, categories: ["A", "B", "C"],
      groups: groups.map(playedGroup), idle: [], entries,
    });
    assert.deepEqual([...result.promoted].sort(), ["1B", "1C"]);
    const byUid = new Map(result.updates.map((u) => [u.uid, u]));
    assert.equal(byUid.get("1B")!.category, "A");
    assert.equal(byUid.get("4A")!.category, "A");
  });

  it("W.O.: quem faltou desce 2, os outros ficam e o grupo não conta como jogado", () => {
    const woGroup: ClosingGroup = {athleteIds: groups[1]!, games: [], walkovers: ["2B"], hasResult: false};
    const result = closeDivision({
      round: 3, profile: PROFILE, categories: ["A", "B", "C"],
      groups: [playedGroup(groups[0]!), woGroup, playedGroup(groups[2]!), playedGroup(groups[3]!)],
      idle: [], entries: entriesOf(all),
    });
    const outcome = result.outcomes[1]!;
    assert.equal(outcome.kind, "walkover");
    assert.deepEqual(outcome.athletes.map((a) => a.delta), [0, 2, 0, 0]);
    const byUid = new Map(result.updates.map((u) => [u.uid, u]));
    assert.equal(byUid.get("2B")!.consecutiveWalkovers, 1);
    assert.equal(byUid.get("2B")!.history!.walkover, true);
    assert.ok(result.nextGroups[3]!.includes("2B"));
  });

  it("3º W.O. seguido exclui o atleta e a lista sobe", () => {
    const entries = entriesOf(all);
    entries.set("2B", {category: "C", consecutiveWalkovers: MAX_CONSECUTIVE_WALKOVERS - 1});
    const woGroup: ClosingGroup = {athleteIds: groups[1]!, games: [], walkovers: ["2B"], hasResult: false};
    const result = closeDivision({
      round: 3, profile: PROFILE, categories: ["A", "B", "C"],
      groups: [playedGroup(groups[0]!), woGroup, playedGroup(groups[2]!), playedGroup(groups[3]!)],
      idle: [], entries, newcomers: ["novo"],
    });
    assert.deepEqual(result.excluded, ["2B"]);
    assert.ok(!result.nextOrder.includes("2B"));
    assert.equal(result.nextOrder.length, 16);
    assert.equal(result.nextOrder[15], "novo");
    const byUid = new Map(result.updates.map((u) => [u.uid, u]));
    assert.equal(byUid.get("2B")!.position, null);
    assert.equal(byUid.get("novo")!.position, 16);
  });

  it("grupo sem placar fica não jogado: ninguém se move por ele nem leva W.O.", () => {
    const pending: ClosingGroup = {athleteIds: groups[3]!, games: [], walkovers: [], hasResult: false};
    const entries = entriesOf(all, "C", 2);
    const result = closeDivision({
      round: 2, profile: PROFILE, categories: ["A", "B", "C"],
      groups: [playedGroup(groups[0]!), playedGroup(groups[1]!), playedGroup(groups[2]!), pending],
      idle: [], entries,
    });
    assert.equal(result.outcomes[3]!.kind, "not_played");
    const byUid = new Map(result.updates.map((u) => [u.uid, u]));
    assert.equal(byUid.get("1D")!.consecutiveWalkovers, 2);
    assert.equal(byUid.get("1A")!.consecutiveWalkovers, 0);
  });
});

describe("ladder · calendário no fuso", () => {
  it("rodada de 21 dias começa na segunda às 00:00 de São Paulo e fecha às 12:00 da segunda seguinte", () => {
    assert.ok(isMonday("2027-02-01"));
    const w = roundWindow("2027-02-01", 21, "America/Sao_Paulo");
    assert.equal(new Date(w.startsAtMs).toISOString(), "2027-02-01T03:00:00.000Z");
    assert.equal(new Date(w.endsAtMs).toISOString(), "2027-02-22T03:00:00.000Z");
    assert.equal(new Date(w.closesAtMs).toISOString(), "2027-02-22T15:00:00.000Z");
    assert.equal(new Date(w.reminderAtMs).toISOString(), "2027-02-03T03:00:00.000Z");
    assert.equal(new Date(w.proposalDeadlineMs).toISOString(), "2027-02-06T03:00:00.000Z");
    assert.equal(new Date(w.scheduleDeadlineMs).toISOString(), "2027-02-08T03:00:00.000Z");
    assert.equal(new Date(w.pendingNoticeAtMs).toISOString(), "2027-02-21T23:00:00.000Z");
  });

  it("rejeita início fora de segunda e converte datas locais", () => {
    assert.throws(() => roundWindow("2027-02-02", 21, "America/Sao_Paulo"));
    assert.equal(addDays("2027-02-22", 21), "2027-03-15");
    assert.equal(localDateKey(zonedTimeMs("2027-03-15", 0, "America/Sao_Paulo"), "America/Sao_Paulo"), "2027-03-15");
  });

  it("rótulo curto do dia em português", () => {
    assert.equal(shortDayLabel("2027-01-08"), "sex, 08/01");
    assert.equal(shortDayLabel("2027-02-28"), "dom, 28/02");
    assert.throws(() => shortDayLabel("2027-02-30"), /Data inválida/);
  });
});

describe("ladder · prazos e W.O. automático", () => {
  const w = roundWindow("2027-02-01", 21, "America/Sao_Paulo");
  const ids = ["p1", "p2", "p3", "p4"];
  const base: GroupScheduleState = {athleteIds: ids, proposals: [], fixed: null, walkovers: {}, deadlines: {}, hasResult: false};
  const at = (ms: number) => ms + 60_000;

  it("dia 3 lembra o responsável (o último do grupo)", () => {
    const r = evaluateDeadlines(base, w, at(w.reminderAtMs));
    assert.equal(r.remindUid, "p4");
    assert.equal(r.flags.reminderSent, true);
    assert.equal(evaluateDeadlines({...base, deadlines: r.flags}, w, at(w.reminderAtMs)).remindUid, null);
  });

  it("fim do dia 5 sem proposta: o responsável leva W.O.", () => {
    const r = evaluateDeadlines({...base, deadlines: {reminderSent: true}}, w, at(w.proposalDeadlineMs));
    assert.deepEqual(r.walkovers, [{uid: "p4", reason: "no_proposal"}]);
  });

  it("fim do dia 7: quem não respondeu a nenhuma proposta leva W.O. (dúvida 1, leitura a)", () => {
    const state: GroupScheduleState = {
      ...base,
      deadlines: {reminderSent: true, proposalDeadlineApplied: true},
      proposals: [{id: "x", by: "p4", startsAtMs: w.scheduleDeadlineMs + 3600_000, place: "Arena", answers: {p1: "yes", p2: "no"}}],
    };
    const r = evaluateDeadlines(state, w, at(w.scheduleDeadlineMs));
    assert.deepEqual(r.walkovers, [{uid: "p3", reason: "no_answer"}]);
    assert.equal(r.fix, null);
  });

  it("início do dia 8: o servidor fixa a proposta com mais aceites e quem recusou leva W.O.", () => {
    const state: GroupScheduleState = {
      ...base,
      deadlines: {reminderSent: true, proposalDeadlineApplied: true},
      proposals: [
        {id: "x", by: "p4", startsAtMs: 1, place: "", answers: {p1: "no", p2: "no", p3: "yes"}},
        {id: "y", by: "p3", startsAtMs: 2, place: "", answers: {p1: "yes", p2: "yes", p4: "no"}},
      ],
    };
    assert.equal(serverPick(state)!.id, "y");
    const r = evaluateDeadlines(state, w, at(w.scheduleDeadlineMs));
    assert.deepEqual(r.fix, {proposalId: "y", by: "server"});
    assert.deepEqual(r.walkovers, [{uid: "p4", reason: "refused_fixed_date"}]);
  });

  it("depois de um W.O. ou do placar lançado, os prazos param", () => {
    const withWo = {...base, walkovers: {p4: "no_proposal" as const}};
    assert.deepEqual(evaluateDeadlines(withWo, w, at(w.scheduleDeadlineMs)).walkovers, []);
    assert.deepEqual(evaluateDeadlines({...base, hasResult: true}, w, at(w.scheduleDeadlineMs)).walkovers, []);
  });
});
