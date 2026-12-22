import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  buildNextMatchMessage,
  buildNextMatchState,
  nextMatchChangeTeamIds,
  nextMatchLiteFromData,
  nextMatchScoreChanged,
  pickNextMatch,
  scoreOnlyState,
  nextMatchStateKey,
} from "./next-match-live-activity-state";
import type {NextMatchLite} from "./next-match-live-activity-state";

const DAY = "2026-11-21";
const ME = new Set(["me"]);
const at = (time: string) => new Date(`2026-11-21T${time}:00-03:00`);

const NAMES: Record<string, string> = {
  me: "Ana Lima", fabi: "Fabi Souza", bia: "Bia Costa", duda: "Duda Reis", gabi: "Gabi Melo", ana2: "Ana Prado",
};
const nameOf = (ids: string[]) => ids.map((id) => NAMES[id]).join(" / ");
const keyOf = (ids: string[]) => `kobside_${[...ids].sort().join("_")}`;

/** Uma partida como o servidor grava. Lados vazios = vaga. */
function doc(sideA: string[], sideB: string[], over: Record<string, unknown> = {}): Record<string, unknown> {
  const vacant = sideA.length === 0;
  return {
    tournamentId: "t1",
    categoryId: "c1",
    matchType: "kob_round",
    kobStage: 1,
    kobGroupId: "A",
    round: 1,
    matchNumber: 1,
    status: "Scheduled",
    scheduleTime: at("15:00"),
    dayKey: DAY,
    courtName: "2",
    teamAId: vacant ? "" : keyOf(sideA),
    teamBId: vacant ? "" : keyOf(sideB),
    teamADescription: vacant ? "1º classificado / 4º classificado" : nameOf(sideA),
    teamBDescription: vacant ? "2º classificado / 3º classificado" : nameOf(sideB),
    kobSideA: sideA,
    kobSideB: sideB,
    kobTeamIds: [...sideA, ...sideB],
    ...over,
  };
}

function lite(id: string, data: Record<string, unknown>): NextMatchLite {
  return nextMatchLiteFromData(id, data);
}

function stateOf(categoryMatches: NextMatchLite[], teamIds: ReadonlySet<string> = ME) {
  return buildNextMatchState({
    matches: categoryMatches, categoryMatches, teamIds, dayKey: DAY, teamNames: new Map(),
  });
}

const won = (sideA: string[], sideB: string[], winner: string[], over = {}) =>
  doc(sideA, sideB, {
    status: "Completed", winnerId: keyOf(winner), scheduleTime: at("13:00"), sets: [{a: 21, b: 15}], ...over,
  });

describe("card da próxima partida no Rei/Rainha da Praia", () => {
  it("acha o atleta pelo elenco e diz com quem ele joga, contra quem e a rodada", () => {
    const state = stateOf([lite("m1", doc(["bia", "duda"], ["me", "fabi"], {round: 2}))]);
    assert.equal(state?.phase, "scheduled");
    assert.equal(state?.opponent, "Bia Costa / Duda Reis");
    assert.equal(state?.phaseLabel, "Com Fabi · Grupo A · Rodada 2");
  });

  it("partida em que o atleta folga não é dele", () => {
    const off = lite("m1", doc(["bia", "duda"], ["gabi", "fabi"], {kobSitsOut: ["me"]}));
    assert.equal(pickNextMatch([off], ME, DAY), null);
  });

  it("dois primeiros nomes iguais no jogo: o parceiro vai pelo nome todo", () => {
    const state = stateOf([lite("m1", doc(["me", "ana2"], ["bia", "duda"]))]);
    assert.equal(state?.phaseLabel, "Com Ana Prado · Grupo A · Rodada 1");
  });

  it("fases seguintes: rodada no grupo único, letra quando há vários; final sem número", () => {
    const labelOf = (over: Record<string, unknown>) =>
      stateOf([lite("m1", doc(["me", "fabi"], ["bia", "duda"], over))])?.phaseLabel;
    assert.equal(labelOf({kobStage: 2, kobGroupId: "2", round: 3}), "Com Fabi · 2ª fase · Rodada 3");
    assert.equal(labelOf({kobStage: 2, kobGroupId: "B", round: 3}), "Com Fabi · 2ª fase · Grupo B");
    assert.equal(labelOf({matchType: "kob_final", kobStage: null, kobGroupId: "F"}), "Com Fabi · Final");
  });

  it("vitória e derrota saem do lado do atleta, com parceiros diferentes", () => {
    const state = stateOf([
      lite("m1", won(["me", "fabi"], ["bia", "duda"], ["me", "fabi"])),
      lite("m2", won(["me", "bia"], ["fabi", "duda"], ["fabi", "duda"], {
        scheduleTime: at("14:00"), sets: [{a: 18, b: 21}],
      })),
      lite("m3", doc(["me", "duda"], ["fabi", "bia"], {round: 3})),
    ]);
    assert.deepEqual(state?.day, [
      {kind: "win", label: "V 1–0"},
      {kind: "loss", label: "D 0–1"},
      {kind: "next", label: "15:00"},
    ]);
  });

  it("em jogo: placar e saque na ótica do atleta, sem o parceiro na linha do set", () => {
    const data = doc(["bia", "duda"], ["me", "fabi"], {
      status: "In Progress",
      bestOf: 1,
      sets: [{a: 9, b: 12}],
      currentSetIndex: 0,
      servingTeamId: keyOf(["me", "fabi"]),
    });
    const state = stateOf([lite("m1", data)]);
    assert.equal(state?.phase, "playing");
    assert.equal(state?.phaseLabel, "Grupo A · Rodada 1");
    assert.deepEqual([state?.score?.myPoints, state?.score?.theirPoints], [12, 9]);
    assert.equal(state?.score?.serving, "me");
  });

  it("ponto marcado: o atalho troca só o placar, na ótica certa", () => {
    const data = doc(["bia", "duda"], ["me", "fabi"], {
      status: "In Progress", bestOf: 1, sets: [{a: 9, b: 12}], currentSetIndex: 0,
    });
    const key = nextMatchStateKey(stateOf([lite("m1", data)])!);
    const fast = scoreOnlyState(key, lite("m1", {...data, sets: [{a: 9, b: 13}]}), ME);
    assert.equal(fast?.score?.myPoints, 13);
  });

  it("chamada para a quadra avisa contra quem é", () => {
    const state = stateOf([lite("m1", doc(["me", "fabi"], ["bia", "duda"], {queueStatus: "on_court"}))])!;
    const message = buildNextMatchMessage({
      fcmToken: "t", liveActivityToken: "l", state, previousPhase: "scheduled", nowMs: at("14:50").getTime(),
    });
    const aps = message.apns?.payload?.aps as unknown as {alert: {body: string}};
    assert.equal(aps.alert.body, "Vá para a Quadra 2 · vs Bia Costa / Duda Reis");
  });

  describe("aguardando a próxima fase", () => {
    const mineDone = lite("m1", won(["me", "fabi"], ["bia", "duda"], ["me", "fabi"]));
    const later = (over: Record<string, unknown>, sideA: string[] = [], sideB: string[] = []) =>
      lite(`v${JSON.stringify(over)}`, doc(sideA, sideB, {scheduleTime: at("17:00"), ...over}));
    const stage2 = {kobStage: 2, kobGroupId: "2"};
    const stage3 = {kobStage: 3, kobGroupId: "3"};
    const final = {matchType: "kob_final", kobStage: null, kobGroupId: "F"};

    it("a fase seguinte ainda é vaga: o card espera", () => {
      assert.equal(stateOf([mineDone, later(stage2), later(final)])?.phase, "waiting");
    });

    it("a fase foi montada sem o atleta: fim do dia, mesmo com fases posteriores em aberto", () => {
      const built = later(stage2, ["fabi", "bia"], ["duda", "gabi"]);
      const state = stateOf([mineDone, built, later(stage3), later(final)]);
      assert.equal(state?.phase, "dayOver");
      assert.equal(state?.summary, "1 vitória");
    });

    it("quem jogou a última fase de grupos espera a final; quem parou antes, não", () => {
      const played = lite("m2", won(["me", "bia"], ["fabi", "duda"], ["me", "bia"], stage2));
      assert.equal(stateOf([mineDone, played, later(final)])?.phase, "waiting");
      const without = lite("m2", won(["gabi", "bia"], ["fabi", "duda"], ["fabi", "duda"], stage2));
      assert.equal(stateOf([mineDone, without, later(final)])?.phase, "dayOver");
    });

    it("sem segunda fase, o grupo vai direto à final", () => {
      assert.equal(stateOf([mineDone, later(final)])?.phase, "waiting");
    });

    it("escolhido como parceiro da final, o eliminado volta a ter próximo jogo", () => {
      const state = stateOf([mineDone, later(final, ["gabi", "me"], ["bia", "duda"])]);
      assert.equal(state?.phase, "scheduled");
      assert.equal(state?.phaseLabel, "Com Gabi · Final");
    });
  });
});

describe("quem o gatilho acorda no Rei/Rainha da Praia", () => {
  const before = doc(["me", "fabi"], ["bia", "duda"]);

  it("mudança na partida acorda os quatro atletas, nunca a chave de lado", () => {
    assert.deepEqual(
      nextMatchChangeTeamIds(before, {...before, courtName: "3"}).sort(),
      ["bia", "duda", "fabi", "me"],
    );
  });

  it("vaga preenchida acorda quem entrou; fase desfeita, quem saiu", () => {
    const vacant = doc([], []);
    assert.deepEqual(nextMatchChangeTeamIds(vacant, before).sort(), ["bia", "duda", "fabi", "me"]);
    assert.deepEqual(nextMatchChangeTeamIds(before, vacant).sort(), ["bia", "duda", "fabi", "me"]);
  });

  it("ponto marcado acorda os quatro", () => {
    const live = {...before, status: "In Progress", bestOf: 1, sets: [{a: 1, b: 0}], currentSetIndex: 0};
    assert.deepEqual(
      nextMatchScoreChanged(live, {...live, sets: [{a: 2, b: 0}]}).sort(),
      ["bia", "duda", "fabi", "me"],
    );
  });
});
