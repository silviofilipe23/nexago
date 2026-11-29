import assert from "node:assert/strict";
import {test} from "node:test";

import {advanceSlotDescription, canFillBracketSlot} from "./category-bracket-advance";
import {
  callToCourtFields,
  compareByMatchNumber,
  isMatchAutoSchedulable,
  isMatchEligibleForAutoSchedule,
  courtOnlyAssignment,
  scheduleCourtFields,
  scorerMayAssignCourt,
  selectAutoScheduleCourts,
  shouldPropagateMatchAdvance,
  shouldRefillKnockoutAfterGroupCorrection,
} from "./organizer-match-ops";

const COURTS = [
  {id: "Q1", name: "Quadra 1"},
  {id: "Q2", name: "Quadra Central"},
];

test("advanceSlotDescription nomeia a vaga pela partida de origem, não pela vaga antiga da dupla", () => {
  // Jogo 18: a dupla estava na vaga "Vencedor Jogo #10"; no destino ela é a vencedora do 18.
  const match = {matchNumber: 18, teamBDescription: "Vencedor Jogo #10"};
  assert.equal(advanceSlotDescription("WINNER", match), "Vencedor Jogo #18");
  assert.equal(advanceSlotDescription("LOSER", match), "Perdedor Jogo #18");
  assert.equal(advanceSlotDescription("WINNER", {}), undefined);
});

test("canFillBracketSlot preenche slot vazio de partida não iniciada", () => {
  assert.equal(
    canFillBracketSlot({status: "Scheduled", teamAId: ""}, "teamAId", "t1"),
    true,
  );
});

test("canFillBracketSlot é no-op quando o slot já tem o mesmo time", () => {
  assert.equal(
    canFillBracketSlot({status: "Scheduled", teamAId: "t1"}, "teamAId", "t1"),
    false,
  );
});

test("canFillBracketSlot corrige slot com time diferente se ainda não começou", () => {
  assert.equal(
    canFillBracketSlot({status: "Scheduled", teamAId: "t2"}, "teamAId", "t1"),
    true,
  );
});

test("canFillBracketSlot não sobrescreve partida em andamento", () => {
  assert.equal(
    canFillBracketSlot({status: "In Progress", teamAId: "t2"}, "teamAId", "t1"),
    false,
  );
  assert.equal(
    canFillBracketSlot({status: "in_progress", teamAId: ""}, "teamAId", "t1"),
    false,
  );
});

test("canFillBracketSlot não sobrescreve partida concluída", () => {
  assert.equal(
    canFillBracketSlot({status: "Completed", teamBId: "t2"}, "teamBId", "t1"),
    false,
  );
});

test("shouldPropagateMatchAdvance dispara ao concluir com vencedor", () => {
  assert.equal(
    shouldPropagateMatchAdvance(
      {status: "In Progress"},
      {status: "Completed", winnerId: "t1"},
    ),
    true,
  );
});

test("correção só de placar num jogo de grupo encerrado refaz as vagas do mata-mata", () => {
  const before = {status: "Completed", winnerId: "t1", isGroupMatch: true, sets: [{a: 21, b: 19}]};
  const after = {...before, sets: [{a: 21, b: 10}]};
  // Mesmo vencedor: o avanço normal não dispara…
  assert.equal(shouldPropagateMatchAdvance(before, after), false);
  // …mas o saldo mudou, e a classificação entre grupos depende dele.
  assert.equal(shouldRefillKnockoutAfterGroupCorrection(before, after), true);
});

test("shouldRefillKnockoutAfterGroupCorrection ignora o que não é correção de placar de grupo", () => {
  const group = {status: "Completed", winnerId: "t1", isGroupMatch: true, sets: [{a: 21, b: 19}]};
  // Nada mudou no placar (ex.: só `updatedAt`).
  assert.equal(shouldRefillKnockoutAfterGroupCorrection(group, {...group}), false);
  // Acabou de encerrar: é o avanço normal que cuida.
  assert.equal(shouldRefillKnockoutAfterGroupCorrection({...group, status: "In Progress"}, group), false);
  // Vencedor mudou: também é o avanço normal que cuida.
  assert.equal(
    shouldRefillKnockoutAfterGroupCorrection(group, {...group, winnerId: "t2", sets: [{a: 19, b: 21}]}),
    false,
  );
  // Jogo de mata-mata: a correção dele não muda classificação de grupo.
  const knockout = {status: "Completed", winnerId: "t1", matchType: "knockout", sets: [{a: 21, b: 19}]};
  assert.equal(shouldRefillKnockoutAfterGroupCorrection(knockout, {...knockout, sets: [{a: 21, b: 10}]}), false);
  // Placar só em resultA/resultB também conta.
  const legacy = {status: "Completed", winnerId: "t1", matchType: "group", resultA: "2", resultB: "0"};
  assert.equal(shouldRefillKnockoutAfterGroupCorrection(legacy, {...legacy, resultB: "1"}), true);
  assert.equal(shouldRefillKnockoutAfterGroupCorrection(undefined, group), false);
});

test("shouldPropagateMatchAdvance ignora rodada King of the Court", () => {
  // A rodada KOTC conclui COM `winnerId` (o 1º da tabela) — passaria por todas
  // as outras condições. Quem classifica sai da tabela, não da fiação da chave.
  assert.equal(
    shouldPropagateMatchAdvance(
      {status: "In Progress", matchType: "koc_final"},
      {status: "Completed", winnerId: "t1", matchType: "koc_final"},
    ),
    false,
  );
});

test("shouldPropagateMatchAdvance ignora partida sem vencedor", () => {
  assert.equal(
    shouldPropagateMatchAdvance(
      {status: "In Progress"},
      {status: "Completed", winnerId: ""},
    ),
    false,
  );
});

test("shouldPropagateMatchAdvance é idempotente quando nada relevante muda", () => {
  assert.equal(
    shouldPropagateMatchAdvance(
      {status: "Completed", winnerId: "t1"},
      {status: "Completed", winnerId: "t1"},
    ),
    false,
  );
});

test("shouldPropagateMatchAdvance redispara quando o vencedor é corrigido", () => {
  assert.equal(
    shouldPropagateMatchAdvance(
      {status: "Completed", winnerId: "t1"},
      {status: "Completed", winnerId: "t2"},
    ),
    true,
  );
});

test("isMatchAutoSchedulable ignora dependência quando respectBracketDeps é false", () => {
  assert.equal(
    isMatchAutoSchedulable({teamAId: "", teamBId: ""}, false),
    true,
  );
});

test("isMatchAutoSchedulable pula placeholder de chave (time ainda não decidido)", () => {
  assert.equal(
    isMatchAutoSchedulable({teamAId: "", teamBId: ""}, true),
    false,
  );
  assert.equal(
    isMatchAutoSchedulable({teamAId: "t1", teamBId: ""}, true),
    false,
  );
});

test("isMatchAutoSchedulable libera partida com as duas duplas já decididas", () => {
  assert.equal(
    isMatchAutoSchedulable({teamAId: "t1", teamBId: "t2"}, true),
    true,
  );
});

// A rodada KOTC nasce com os dois lados VAZIOS: pela regra do duelo ela nunca
// seria agendável, e o auto-agendamento pulava a categoria inteira em silêncio.
test("isMatchAutoSchedulable libera rodada KOTC com elenco definido", () => {
  assert.equal(
    isMatchAutoSchedulable(
      {
        teamAId: "",
        teamBId: "",
        matchType: "koc_round",
        kocTeamIds: ["t1", "t2", "t3", "t4"],
      },
      true,
    ),
    true,
  );
});

test("isMatchAutoSchedulable pula rodada KOTC sem elenco e sem vagas", () => {
  for (const kocTeamIds of [[], ["", "  "], undefined]) {
    assert.equal(
      isMatchAutoSchedulable(
        {teamAId: "", teamBId: "", matchType: "koc_semifinal", kocTeamIds},
        true,
      ),
      false,
    );
  }
});

// As vagas são o análogo do "Vencedor Jogo #7": descrevem uma rodada que vai
// acontecer, então dá pra pré-reservar quadra e horário antes de saber quem
// joga — é o que a etapa de uma quadra só exige.
test("isMatchAutoSchedulable pré-reserva rodada KOTC pelas vagas", () => {
  assert.equal(
    isMatchAutoSchedulable(
      {
        teamAId: "",
        teamBId: "",
        matchType: "koc_semifinal",
        kocTeamIds: [],
        kocQualifiers: [
          {fromMatchNumber: 1, fromRoundLabel: 1, place: 1, description: "1º Rodada 1"},
          {fromMatchNumber: 1, fromRoundLabel: 1, place: 2, description: "2º Rodada 1"},
        ],
      },
      true,
    ),
    true,
  );
});

test("compareByMatchNumber ordena pela numeração global, não por round por trilha", () => {
  // Em dupla eliminação, WB, LB, 3º lugar e final reiniciam `round` em 1 cada
  // um na sua própria trilha. Se a auto-programação ordenasse por round antes
  // do matchNumber, 3º lugar e final (round 1 nas suas trilhas) entrariam
  // antes da WB round 2 — regressão que esta função corrige.
  const matches = [
    {id: "final", matchNumber: 6, round: 1},
    {id: "wb-r2", matchNumber: 3, round: 2},
    {id: "third-place", matchNumber: 5, round: 1},
    {id: "wb-r1-b", matchNumber: 2, round: 1},
    {id: "lb-r1", matchNumber: 4, round: 1},
    {id: "wb-r1-a", matchNumber: 1, round: 1},
  ];

  const sorted = [...matches].sort(compareByMatchNumber);

  assert.deepEqual(
    sorted.map((m) => m.id),
    ["wb-r1-a", "wb-r1-b", "wb-r2", "lb-r1", "third-place", "final"],
  );
});

test("compareByMatchNumber coloca a final por último mesmo entrando em primeiro", () => {
  const matches = [
    {id: "final", matchNumber: 10},
    {id: "wb-r1", matchNumber: 1},
  ];

  const [first, last] = [...matches].sort(compareByMatchNumber);

  assert.equal(first.id, "wb-r1");
  assert.equal(last.id, "final");
});

test("compareByMatchNumber trata matchNumber ausente como 0", () => {
  const matches: Array<{id: string; matchNumber?: number}> = [
    {id: "a", matchNumber: 5},
    {id: "b"},
  ];

  const sorted = [...matches].sort(compareByMatchNumber);

  assert.deepEqual(sorted.map((m) => m.id), ["b", "a"]);
});

test("callToCourtFields regrava o nome ao chamar para outra quadra", () => {
  // Regressão: gravava só o `courtId` novo e o push repetia o `courtName`
  // antigo do doc, mandando o atleta para a quadra errada.
  assert.deepEqual(
    callToCourtFields(COURTS, "Q2", {courtId: "Q1", courtName: "Quadra 1"}),
    {
      patch: {courtId: "Q2", courtName: "Quadra Central"},
      label: "Quadra Central",
    },
  );
});

test("callToCourtFields mantém a quadra agendada sem courtId no request", () => {
  assert.deepEqual(
    callToCourtFields(undefined, undefined, {
      courtId: "Q1",
      courtName: "Quadra 1",
    }),
    {patch: null, label: "Quadra 1"},
  );
  assert.deepEqual(
    callToCourtFields(COURTS, "   ", {courtId: "Q1", courtName: "Quadra 1"}),
    {patch: null, label: "Quadra 1"},
  );
});

test("callToCourtFields resolve o nome pelo id quando o doc não tem courtName", () => {
  assert.deepEqual(
    callToCourtFields(COURTS, "", {courtId: "Q1"}),
    {patch: null, label: "Quadra 1"},
  );
});

test("callToCourtFields cai pro id quando a quadra chamada não está no torneio", () => {
  assert.deepEqual(
    callToCourtFields(COURTS, "Q9", {courtId: "Q1", courtName: "Quadra 1"}),
    {patch: {courtId: "Q9", courtName: "Q9"}, label: "Q9"},
  );
  assert.deepEqual(
    callToCourtFields(undefined, "Q2", {}),
    {patch: {courtId: "Q2", courtName: "Q2"}, label: "Q2"},
  );
});

test("callToCourtFields cai pro rótulo genérico sem quadra nenhuma", () => {
  assert.deepEqual(
    callToCourtFields(COURTS, "", {}),
    {patch: null, label: "quadra"},
  );
});

test("scheduleCourtFields grava o nome da quadra junto do id", () => {
  assert.deepEqual(
    scheduleCourtFields(
      [{id: "Q1", name: "Quadra 1"}, {id: "Q2", name: "Quadra Central"}],
      "Q2",
    ),
    {courtId: "Q2", courtName: "Quadra Central"},
  );
});

test("scheduleCourtFields cai pro id quando a quadra não está no torneio", () => {
  assert.deepEqual(
    scheduleCourtFields([{id: "Q1", name: "Quadra 1"}], "Q9"),
    {courtId: "Q9", courtName: "Q9"},
  );
  assert.deepEqual(
    scheduleCourtFields(undefined, "Q1"),
    {courtId: "Q1", courtName: "Q1"},
  );
});

test("scheduleCourtFields ignora nome em branco ou não-texto", () => {
  assert.deepEqual(
    scheduleCourtFields([{id: "Q1", name: "   "}], "Q1"),
    {courtId: "Q1", courtName: "Q1"},
  );
  assert.deepEqual(
    scheduleCourtFields([{id: "Q1", name: 7}], "Q1"),
    {courtId: "Q1", courtName: "Q1"},
  );
});

const ALL_COURTS = [
  {id: "Q1", order: 1},
  {id: "Q2", order: 2},
  {id: "Q3", order: 3},
];

test("selectAutoScheduleCourts sem seleção usa todas as quadras", () => {
  assert.deepEqual(selectAutoScheduleCourts(ALL_COURTS, undefined), ALL_COURTS);
  assert.deepEqual(selectAutoScheduleCourts(ALL_COURTS, []), ALL_COURTS);
  assert.deepEqual(selectAutoScheduleCourts(ALL_COURTS, ["  ", ""]), ALL_COURTS);
});

test("selectAutoScheduleCourts filtra preservando a ordem do torneio", () => {
  assert.deepEqual(
    selectAutoScheduleCourts(ALL_COURTS, ["Q3", "Q1"]).map((c) => c.id),
    ["Q1", "Q3"],
  );
});

test("selectAutoScheduleCourts ignora ids desconhecidos", () => {
  assert.deepEqual(
    selectAutoScheduleCourts(ALL_COURTS, ["Q2", "Q9"]).map((c) => c.id),
    ["Q2"],
  );
  assert.deepEqual(selectAutoScheduleCourts(ALL_COURTS, ["Q9"]), []);
});

const ELIGIBLE_OPTS = {
  respectBracketDeps: true,
  dayKey: "2026-10-24",
  categoryId: "",
};
const READY = {teamAId: "t1", teamBId: "t2"};

test("isMatchEligibleForAutoSchedule aceita partida do dia ou sem dia", () => {
  assert.equal(
    isMatchEligibleForAutoSchedule({...READY, dayKey: "2026-10-24"}, ELIGIBLE_OPTS),
    true,
  );
  assert.equal(isMatchEligibleForAutoSchedule({...READY}, ELIGIBLE_OPTS), true);
  assert.equal(
    isMatchEligibleForAutoSchedule({...READY, dayKey: "2026-10-25"}, ELIGIBLE_OPTS),
    false,
  );
});

test("isMatchEligibleForAutoSchedule sem categoria aceita todas", () => {
  assert.equal(
    isMatchEligibleForAutoSchedule({...READY, categoryId: "femB"}, ELIGIBLE_OPTS),
    true,
  );
});

test("isMatchEligibleForAutoSchedule restringe à categoria pedida", () => {
  const opts = {...ELIGIBLE_OPTS, categoryId: "femB"};
  assert.equal(
    isMatchEligibleForAutoSchedule({...READY, categoryId: "femB"}, opts),
    true,
  );
  assert.equal(
    isMatchEligibleForAutoSchedule({...READY, categoryId: "mascA"}, opts),
    false,
  );
  // Partida sem categoria não entra numa rodada restrita a uma categoria.
  assert.equal(isMatchEligibleForAutoSchedule({...READY}, opts), false);
});

test("isMatchEligibleForAutoSchedule respeita dependências da chave", () => {
  assert.equal(
    isMatchEligibleForAutoSchedule({teamAId: "t1", teamBId: ""}, ELIGIBLE_OPTS),
    false,
  );
  assert.equal(
    isMatchEligibleForAutoSchedule(
      {teamAId: "t1", teamBId: ""},
      {...ELIGIBLE_OPTS, respectBracketDeps: false},
    ),
    true,
  );
});

test("scorerMayAssignCourt: mesário define a quadra de partida sem quadra nem horário", () => {
  assert.equal(scorerMayAssignCourt({status: "Scheduled"}), true);
  assert.equal(scorerMayAssignCourt({courtId: "  ", status: "Scheduled"}), true);
});

test("scorerMayAssignCourt: agenda já montada continua só do gestor", () => {
  assert.equal(scorerMayAssignCourt({courtId: "Q2", status: "Scheduled"}), false);
  assert.equal(
    scorerMayAssignCourt({scheduleTime: new Date(), status: "Scheduled"}),
    false,
  );
});

test("scorerMayAssignCourt: partida encerrada ou cancelada não ganha quadra", () => {
  assert.equal(scorerMayAssignCourt({status: "Completed"}), false);
  assert.equal(scorerMayAssignCourt({status: "Canceled"}), false);
});

test("courtOnlyAssignment define a quadra de partida sem horário, com o nome", () => {
  assert.deepEqual(
    courtOnlyAssignment({status: "scheduled"}, [{id: "Q1", name: "Quadra 1"}], " Q1 "),
    {courtId: "Q1", courtName: "Quadra 1"},
  );
});

test("courtOnlyAssignment com quadra vazia tira a quadra", () => {
  assert.deepEqual(
    courtOnlyAssignment({status: "scheduled"}, [{id: "Q1", name: "Quadra 1"}], ""),
    {clear: true},
  );
});

test("courtOnlyAssignment recusa quadra que não é do torneio", () => {
  const result = courtOnlyAssignment({status: "scheduled"}, [{id: "Q1", name: "Quadra 1"}], "Q9");
  assert.ok("error" in result);
});

test("courtOnlyAssignment recusa partida com horário, em andamento ou encerrada", () => {
  const courts = [{id: "Q1", name: "Quadra 1"}];
  for (const match of [
    {status: "scheduled", scheduleTime: new Date()},
    {status: "in_progress", courtId: "Q2"},
    {status: "scheduled", queueStatus: "on_court", courtId: "Q2"},
    {status: "completed"},
    {status: "canceled"},
  ]) {
    assert.ok("error" in courtOnlyAssignment(match, courts, "Q1"), JSON.stringify(match));
  }
});

test("courtOnlyAssignment deixa dizer a quadra da partida em andamento que nasceu sem quadra", () => {
  assert.deepEqual(
    courtOnlyAssignment({status: "in_progress"}, [{id: "Q1", name: "Quadra 1"}], "Q1"),
    {courtId: "Q1", courtName: "Quadra 1"},
  );
});
