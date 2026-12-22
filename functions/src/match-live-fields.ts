/**
 * O que uma partida acumula ao ser jogada: placar, saque, tempo médico,
 * vencedor e horários reais. Devolver a partida a "agendada" é apagar todos.
 * Lista única para quem tira do ao vivo e para quem conserta uma vaga.
 */
export const LIVE_MATCH_FIELDS: readonly string[] = [
  "matchStartedAt",
  "matchEndedAt",
  "liveScore",
  "sets",
  "currentGame",
  "currentSetIndex",
  "servingTeamId",
  "servingPlayerSlot",
  "servingPlayerSlots",
  "medicalTimeout",
  "medicalTimeoutPlayers",
  "resultA",
  "resultB",
  "winnerId",
  "queueStatus",
];
