import {after, before, beforeEach, describe, it} from "node:test";
import assert from "node:assert/strict";
import * as adminAuth from "firebase-admin/auth";
import * as adminFirestore from "firebase-admin/firestore";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore, type DocData} from "./fake-firestore.test-helper";
import {artifactsMatchesPath, getFirebaseProjectId} from "./firebase-paths";
import {buildKobCategoryDocs} from "./king-of-beach-builder";
import {recalculateCourtSchedule} from "./match-dynamic-reschedule";
import {matchRosterTeamIds, matchTeamIds} from "./match-schedule-allocation";
import {autoScheduleTournamentDay, detectRestConflict} from "./organizer-match-ops";
import {legacyScoringProfile} from "./sports/scoring";

/**
 * Agenda do Rei/Rainha da Praia: rodízio contínuo (sem descanso entre jogos da
 * própria categoria), sem ninguém em dois jogos ao mesmo tempo, e cada fase só
 * depois da anterior. As vagas usam os rótulos como elenco virtual.
 */

const PROJECT_ID = getFirebaseProjectId();
const MATCHES = artifactsMatchesPath(PROJECT_ID);
const DAY = "2027-01-10";
const MINUTE = 60_000;
const DAY_START = new Date(`${DAY}T08:00:00-03:00`);
const at = (minutes: number): Date => new Date(DAY_START.getTime() + minutes * MINUTE);

const originalGetFirestore = adminFirestore.getFirestore;
const originalGetAuth = adminAuth.getAuth;
let fake: FakeFirestore;

before(() => {
  (adminFirestore as unknown as {getFirestore: unknown}).getFirestore = () => fake;
  (adminAuth as unknown as {getAuth: unknown}).getAuth = () => ({getUser: async () => ({customClaims: {}})});
});
after(() => {
  (adminFirestore as unknown as {getFirestore: unknown}).getFirestore = originalGetFirestore;
  (adminAuth as unknown as {getAuth: unknown}).getAuth = originalGetAuth;
});
beforeEach(() => {
  fake = new FakeFirestore();
  fake.seedDoc("tournaments/t1", {
    managerId: "org",
    courts: [{id: "Q1", name: "Quadra 1", order: 1}, {id: "Q2", name: "Quadra 2", order: 2}],
    matchOps: {defaultMatchDurationMin: 30, minRestBetweenMatchesMin: 30, dayStart: "08:00"},
  });
});

/** Semeia a categoria inteira (8 atletas por padrão); ids `rei-1`, `rei-2`… pelo número do jogo. */
function seedCategory(options: {groupCount?: number; qualifiers?: number; athletes?: number} = {}): DocData[] {
  const {groupCount = 2, qualifiers = 4, athletes = 8} = options;
  const {docs} = buildKobCategoryDocs({
    teamIds: Array.from({length: athletes}, (_, i) => `s${i + 1}`),
    names: new Map(),
    groupsPreview: [],
    bracketConfig: {groupCount, qualifiers},
    categoryMeta: undefined,
    tournamentId: "t1",
    categoryId: "rei",
    bestOf: 1,
    scoringProfile: legacyScoringProfile(1),
  });
  docs.forEach((doc) => fake.seedDoc(`${MATCHES}/rei-${doc.matchNumber}`, doc));
  return docs;
}

const patchMatch = (id: string, patch: DocData): void => {
  fake.seedDoc(`${MATCHES}/${id}`, {...fake.store.get(`${MATCHES}/${id}`), ...patch});
};
const scheduled = (startMin: number, courtId: string, dayKey = DAY): DocData => ({
  courtId,
  dayKey,
  scheduleTime: Timestamp.fromDate(at(startMin)),
  scheduleEndTime: Timestamp.fromDate(at(startMin + 30)),
});

interface Slot {id: string; courtId: string; start: number; end: number; data: DocData}
interface AutoResult {
  slots: Array<{matchId: string; courtId: string; start: string; end: string}>;
  skipped: Array<{matchId: string; reason: string}>;
  applied: number;
}

async function autoSchedule(data: Record<string, unknown> = {}): Promise<{slots: Slot[]; result: AutoResult}> {
  const result = await autoScheduleTournamentDay.run({
    auth: {uid: "org"},
    data: {tournamentId: "t1", dayKey: DAY, preview: false, ...data},
  } as unknown as Parameters<typeof autoScheduleTournamentDay.run>[0]) as unknown as AutoResult;
  const minutes = (iso: string): number => (new Date(iso).getTime() - DAY_START.getTime()) / MINUTE;
  return {
    result,
    slots: result.slots.map((s) => ({
      id: s.matchId, courtId: s.courtId, start: minutes(s.start), end: minutes(s.end),
      data: fake.store.get(`${MATCHES}/${s.matchId}`)!,
    })),
  };
}

const phaseOf = (slot: Slot): number => slot.data.matchType === "kob_final" ? 3 : Number(slot.data.kobStage);
const firstStart = (slots: Slot[]): number => Math.min(...slots.map((s) => s.start));
const lastEnd = (slots: Slot[]): number => Math.max(...slots.map((s) => s.end));

/** Atletas do jogo, ou os rótulos da vaga (sem o "parceiro"). */
function peopleOf(data: DocData): string[] {
  const roster = data.kobTeamIds as string[];
  if (roster.length > 0) return roster;
  const slots = data.kobSlots as {A: string[]; B: string[]};
  return [...slots.A, ...slots.B].filter((label) => label !== "parceiro");
}

function assertNoClash(slots: Slot[]): void {
  slots.forEach((a, i) => slots.slice(i + 1).forEach((b) => {
    if (a.start >= b.end || b.start >= a.end) return;
    assert.notEqual(a.courtId, b.courtId, `${a.id} e ${b.id} na mesma quadra`);
    const shared = peopleOf(a.data).filter((p) => peopleOf(b.data).includes(p));
    assert.deepEqual(shared, [], `${a.id} e ${b.id} no mesmo horário`);
  }));
}

describe("elenco virtual da vaga", () => {
  it("só a agenda enxerga; quem avisa pessoas recebe vazio", () => {
    const docs = seedCategory();
    const vacancy = docs.find((d) => d.kobStage === 2)!;
    const ids = matchTeamIds(vacancy);
    assert.equal(ids.length, 4);
    assert.ok(ids.every((id) => id.startsWith("kobslot:rei:2:")));
    assert.deepEqual(matchRosterTeamIds(vacancy), []);
  });

  it("o parceiro da final não entra", () => {
    const final = seedCategory().slice(-1)[0]!;
    assert.equal(final.matchType, "kob_final");
    assert.equal(matchTeamIds(final).length, 2);
    assert.deepEqual(matchRosterTeamIds(final), []);
  });

  it("partida preenchida usa os atletas, mesmo com rótulos sobrando no doc", () => {
    const filled = {
      matchType: "kob_round", kobTeamIds: ["a", "b", "c", "d"], kobSlots: {A: ["1º", "4º"], B: ["2º", "3º"]},
    };
    assert.deepEqual(matchTeamIds(filled), ["a", "b", "c", "d"]);
  });
});

describe("auto-agendamento da categoria inteira", () => {
  it("8 atletas, 2 grupos, 2 quadras: sem choque, fase 2 depois da 1, final por último", async () => {
    seedCategory();
    const {slots, result} = await autoSchedule();
    const phase = (n: number) => slots.filter((s) => phaseOf(s) === n);

    assert.equal(slots.length, 10);
    assert.equal(result.applied, 10);
    assert.deepEqual(result.skipped, []);
    assertNoClash(slots);
    assert.ok(firstStart(phase(2)) >= lastEnd(phase(1)));
    assert.ok(firstStart(phase(3)) >= lastEnd(phase(2)));
    // Rodízio contínuo: 3 rodadas em 2 quadras, 3 jogos da fase 2 e a final.
    assert.deepEqual(slots.map((s) => s.start), [0, 0, 30, 30, 60, 60, 90, 120, 150, 180]);
  });

  it("sem segunda fase, a final espera a classificatória", async () => {
    seedCategory({groupCount: 1, qualifiers: 0, athletes: 5});
    const {slots} = await autoSchedule();
    const final = slots.filter((s) => phaseOf(s) === 3);
    assertNoClash(slots);
    assert.equal(final.length, 1);
    assert.ok(final[0]!.start >= lastEnd(slots.filter((s) => phaseOf(s) === 1)));
  });

  it("fase 2 já preenchida também espera jogo da fase 1 agendado antes", async () => {
    const docs = seedCategory();
    docs.filter((d) => d.kobStage === 1).forEach((d, i) => patchMatch(`rei-${d.matchNumber}`, scheduled(i * 30, "Q1")));
    patchMatch("rei-7", {
      kobTeamIds: ["z1", "z2", "z3", "z4"], teamAId: "kobside_z1_z2", teamBId: "kobside_z3_z4",
    });
    // Só a Q2, que está livre desde cedo: quem segura é a fase, não a quadra.
    const {slots} = await autoSchedule({courtIds: ["Q2"]});
    assert.ok(firstStart(slots) >= 180, `começou em ${firstStart(slots)}`);
  });

  it("fase anterior marcada para outro dia: não agenda a seguinte hoje e explica", async () => {
    const docs = seedCategory();
    docs.filter((d) => d.kobStage === 1).forEach((d, i) =>
      patchMatch(`rei-${d.matchNumber}`, scheduled(24 * 60 + i * 30, "Q1", "2027-01-11")));
    const {slots, result} = await autoSchedule();
    assert.deepEqual(slots, []);
    assert.equal(result.skipped.length, 4);
    assert.match(result.skipped[0]!.reason, /fase anterior/);
  });

  it("entre a partida de Rei e a de outra categoria, o descanso continua valendo", async () => {
    seedCategory({groupCount: 1, qualifiers: 0, athletes: 4});
    fake.seedDoc(`${MATCHES}/dupla`, {
      tournamentId: "t1", categoryId: "duplas", matchType: "Final", status: "Scheduled",
      teamAId: "s1", teamBId: "outra", matchNumber: 1, ...scheduled(0, "Q2"),
    });
    const {slots} = await autoSchedule({courtIds: ["Q1"]});
    // Duelo 0–30 + 30 de descanso; daí em diante o rodízio é contínuo.
    assert.deepEqual(slots.map((s) => s.start), [60, 90, 120, 150]);

    // No outro sentido: o duelo espera o fim do último jogo de Rei + 30.
    patchMatch("dupla", {scheduleTime: null, scheduleEndTime: null, courtId: ""});
    const second = await autoSchedule({categoryId: "duplas", courtIds: ["Q2"]});
    assert.deepEqual(second.slots.map((s) => s.start), [lastEndOfS1() + 30]);
  });
});

/** Fim do último jogo em que "s1" aparece de verdade (a final ainda é vaga). */
function lastEndOfS1(): number {
  const ends = [...fake.store.values()]
    .filter((d) => Array.isArray(d.kobTeamIds) && d.kobTeamIds.includes("s1") && d.scheduleEndTime)
    .map((d) => ((d.scheduleEndTime as Timestamp).toMillis() - DAY_START.getTime()) / MINUTE);
  return Math.max(...ends);
}

describe("aviso de descanso ao agendar à mão", () => {
  const game = (id: string, patch: DocData) => ({
    id,
    data: () => ({
      categoryId: "rei", matchType: "kob_round", kobStage: 1, kobTeamIds: ["a", "b", "c", "d"], ...patch,
    }),
  }) as unknown as FirebaseFirestore.QueryDocumentSnapshot;
  const conflicts = (startMin: number, other: DocData) => detectRestConflict(
    game("alvo", {}).data(), at(startMin), at(startMin + 30), [game("outro", {...scheduled(0, "Q2"), ...other})], 30, "alvo",
  );

  it("jogos de Rei colados na mesma categoria não avisam; sobrepostos, sim", () => {
    assert.deepEqual(conflicts(30, {}), []);
    assert.deepEqual(conflicts(15, {}).map((c) => c.type), ["overlap"]);
  });

  it("contra outra categoria o descanso curto segue avisando", () => {
    const other = {categoryId: "duplas", matchType: "Final", kobTeamIds: undefined, teamAId: "a", teamBId: "z"};
    assert.deepEqual(conflicts(30, other).map((c) => c.type), ["rest"]);
    assert.deepEqual(conflicts(30, {categoryId: "rainha"}).map((c) => c.type), ["rest"]);
  });
});

describe("cascata de horários", () => {
  it("não antecipa a fase 2 para antes do fim da fase 1 em outra quadra, e não avisa vaga", async () => {
    const docs = seedCategory();
    docs.forEach((d, i) => patchMatch(`rei-${d.matchNumber}`, scheduled(i * 30, "Q1")));
    // Fase 1 termina na Q2 em +150; o gatilho libera a Q1 em +30.
    docs.filter((d) => d.kobStage === 1).forEach((d, i) =>
      patchMatch(`rei-${d.matchNumber}`, scheduled(i * 25, "Q2")));
    fake.seedDoc(`${MATCHES}/gatilho`, {
      tournamentId: "t1", categoryId: "x", matchType: "Final", status: "Completed", matchNumber: 1,
      teamAId: "x1", teamBId: "x2", ...scheduled(0, "Q1"), matchEndedAt: Timestamp.fromDate(at(30)),
    });

    const shifts = await recalculateCourtSchedule(fake as unknown as Firestore, PROJECT_ID, {
      tournamentId: "t1", dayKey: DAY, courtId: "Q1", anchor: at(30), triggerMatchId: "gatilho", matchNumber: 1,
    }, {durationMin: 30, minRestMin: 30, now: at(30)});

    assert.deepEqual(
      shifts.map((s) => (s.newStart.getTime() - DAY_START.getTime()) / MINUTE), [155, 185, 215, 245],
    );
    assert.ok(shifts.every((s) => s.teamIds.length === 0));
  });
});

/** A grade inteira como está gravada, em ordem de número do jogo. */
function storedGrid(category = "rei"): Slot[] {
  const minutes = (value: unknown): number => ((value as Timestamp).toMillis() - DAY_START.getTime()) / MINUTE;
  return [...fake.store.entries()]
    .filter(([path, d]) => path.startsWith(`${MATCHES}/`) && d.categoryId === category)
    .map(([path, d]) => ({
      id: path.slice(MATCHES.length + 1), courtId: String(d.courtId),
      start: minutes(d.scheduleTime), end: minutes(d.scheduleEndTime), data: d,
    }))
    .sort((a, b) => Number(a.data.matchNumber) - Number(b.data.matchNumber));
}
const times = (slots: Slot[]): string[] => slots.map((s) => `${s.id} ${s.courtId} ${s.start}-${s.end}`);

/** Encerra a partida em `endMin` e roda a cascata da quadra dela; devolve só quem mudou de horário. */
async function finishAndCascade(id: string, endMin: number): Promise<string[]> {
  patchMatch(id, {status: "Completed", matchEndedAt: Timestamp.fromDate(at(endMin))});
  const match = fake.store.get(`${MATCHES}/${id}`)!;
  const shifts = await recalculateCourtSchedule(fake as unknown as Firestore, PROJECT_ID, {
    tournamentId: "t1", dayKey: DAY, courtId: String(match.courtId), anchor: at(endMin),
    triggerMatchId: id, matchNumber: Number(match.matchNumber),
  }, {durationMin: 30, minRestMin: 30, now: at(endMin)});
  return shifts.filter((s) => s.oldStart?.getTime() !== s.newStart.getTime()).map((s) => s.matchId);
}

describe("cascata com atletas alternando entre quadras", () => {
  for (const athletes of [12, 15]) {
    it(`3 grupos de ${athletes / 3}: o dia inteiro no horário não muda nenhuma partida`, async () => {
      seedCategory({groupCount: 3, qualifiers: 4, athletes});
      await autoSchedule();
      const published = storedGrid();
      assert.deepEqual(new Set(published.map((s) => s.courtId)), new Set(["Q1", "Q2"]));

      const inOrder = [...published].sort((a, b) => a.end - b.end || a.courtId.localeCompare(b.courtId));
      for (const game of inOrder) {
        assert.deepEqual(await finishAndCascade(game.id, game.end), [], `ao encerrar ${game.id}`);
        assert.deepEqual(times(storedGrid()), times(published), `ao encerrar ${game.id}`);
      }
    });
  }

  for (const athletes of [12, 15]) {
    it(`3 grupos de ${athletes / 3}, jogo 1 atrasa 20 min: só anda o necessário, sem choque`, async () => {
      seedCategory({groupCount: 3, qualifiers: 4, athletes});
      await autoSchedule();
      const published = storedGrid();
      const court = published[0]!.courtId;
      await finishAndCascade("rei-1", 50);
      const grid = storedGrid();

      assertNoClash(grid);
      const others = (slots: Slot[]) => times(slots.filter((s) => s.courtId !== court || s.id === "rei-1"));
      assert.deepEqual(others(grid), others(published));

      let courtFree = 50;
      for (const [i, game] of grid.entries()) {
        if (game.courtId !== court || game.id === "rei-1") continue;
        assert.ok(game.start >= published[i]!.start, `${game.id} adiantou`);
        const earlierPhases = grid.filter((g) => phaseOf(g) < phaseOf(game));
        const floor = Math.max(courtFree, published[i]!.start, ...earlierPhases.map((g) => g.end));
        assert.ok(game.start >= floor, `${game.id} antes do possível`);
        // Todo início mais cedo que o escolhido bateria com um atleta em outra quadra.
        for (let start = floor; start < game.start; start += 5) {
          const blocked = grid.some((g) => g.courtId !== court && g.start < start + 30 && start < g.end &&
            peopleOf(g.data).some((p) => peopleOf(game.data).includes(p)));
          assert.ok(blocked, `${game.id} foi para ${game.start} e cabia em ${start}`);
        }
        courtFree = game.end;
      }
    });
  }

  it("jogo de Rei de outra categoria exige descanso antes e depois", async () => {
    const other = {
      tournamentId: "t1", categoryId: "rainha", matchType: "kob_round", kobStage: 1, status: "Scheduled",
      kobTeamIds: ["s1", "w", "y", "z"], matchNumber: 1,
    };
    seedCategory({groupCount: 1, qualifiers: 0, athletes: 4});
    fake.seedDoc(`${MATCHES}/outra`, {...other, ...scheduled(75, "Q2")});
    const {slots} = await autoSchedule({courtIds: ["Q1"], categoryId: "rei"});
    // 0–30 termina 45 min antes do outro jogo; o seguinte só cabe em 105 + 30.
    assert.deepEqual(slots.map((s) => s.start), [0, 135, 165, 195]);
  });
});

describe("partidas que não são de Rei", () => {
  /**
   * Valores medidos no código anterior aos intervalos. O salto do duelo-3 é o
   * defeito antigo de `teamBusyUntil`, conhecido e fora deste ajuste.
   */
  it("mantêm os mesmos horários no auto-agendamento e na cascata", async () => {
    const pairs = [["a", "b"], ["c", "d"], ["a", "c"], ["b", "d"], ["a", "d"], ["b", "c"]];
    pairs.forEach(([teamAId, teamBId], i) => fake.seedDoc(`${MATCHES}/duelo-${i + 1}`, {
      tournamentId: "t1", categoryId: "duplas", matchType: "Group", status: "Scheduled",
      teamAId, teamBId, matchNumber: i + 1,
    }));
    await autoSchedule();
    assert.deepEqual(times(storedGrid("duplas")), [
      "duelo-1 Q1 0-30", "duelo-2 Q2 0-30", "duelo-3 Q1 60-90",
      "duelo-4 Q2 60-90", "duelo-5 Q1 120-150", "duelo-6 Q2 120-150",
    ]);
    await finishAndCascade("duelo-1", 30);
    assert.deepEqual(times(storedGrid("duplas")), [
      "duelo-1 Q1 0-30", "duelo-2 Q2 0-30", "duelo-3 Q1 180-210",
      "duelo-4 Q2 60-90", "duelo-5 Q1 240-270", "duelo-6 Q2 120-150",
    ]);
  });
});
