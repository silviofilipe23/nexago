/**
 * Clubinho — jogo aberto recorrente de arena (lista pública + PIX por sessão).
 * Constantes compartilhadas entre callables, materializador e webhook Asaas.
 */

export const ARENA_CLUBS = "arenaClubs";
export const ARENA_CLUB_SESSIONS = "arenaClubSessions";
/** Subcoleção de `arenaClubSessions/{sessionId}` — docId = uid do atleta. */
export const CLUB_PARTICIPANTS = "clubParticipants";

/** Horizonte rolante de materialização (dias) — igual ao mensalista. */
export const CLUB_HORIZON_DAYS = 35;

/**
 * Prefixo de `externalReference` das cobranças PIX de vaga no clubinho:
 * `arenaClubSession:{sessionId}:{athleteUid}`.
 */
export const ARENA_CLUB_SESSION_PAYMENT_REF_PREFIX = "arenaClubSession:";

export function clubSessionPaymentRef(sessionId: string, athleteUid: string): string {
  return `${ARENA_CLUB_SESSION_PAYMENT_REF_PREFIX}${sessionId}:${athleteUid}`;
}

/** Ids de sessão (`club_{clubId}_{date}`) e uid não contêm `:`. */
export function parseClubSessionPaymentRef(
  ref: string,
): {sessionId: string; athleteUid: string} | null {
  if (!ref.startsWith(ARENA_CLUB_SESSION_PAYMENT_REF_PREFIX)) return null;
  const rest = ref.slice(ARENA_CLUB_SESSION_PAYMENT_REF_PREFIX.length);
  const sep = rest.lastIndexOf(":");
  if (sep <= 0 || sep === rest.length - 1) return null;
  return {sessionId: rest.slice(0, sep), athleteUid: rest.slice(sep + 1)};
}

function hmToMinutes(hm: string): number | null {
  const m = /^(\d{2}):(\d{2})$/.exec(hm.trim());
  if (!m) return null;
  return Number(m[1]) * 60 + Number(m[2]);
}

export interface ClubSessionWindow {
  startTime: string;
  endTime: string;
  startAtMs: number | null;
}

/**
 * Fim da sessão em ms: `startAt` + duração do intervalo (`endTime` igual ou antes do
 * início = virada do dia, ex. `00:00`). Sem `endTime` válido, o fim é o próprio
 * `startAt` (comportamento antigo: fecha no início). Sem `startAt`, null.
 */
export function clubSessionEndMs(session: ClubSessionWindow): number | null {
  if (session.startAtMs == null) return null;
  const startMin = hmToMinutes(session.startTime);
  const endMin = hmToMinutes(session.endTime);
  if (startMin == null || endMin == null) return session.startAtMs;
  const durationMin = endMin > startMin ? endMin - startMin : endMin + 24 * 60 - startMin;
  return session.startAtMs + durationMin * 60 * 1000;
}

/**
 * A lista fica aberta até o FIM da sessão: dá para entrar com o jogo rolando
 * (decisão do dono, 12/12/2026). Devolve a mensagem de recusa ou null.
 */
export function clubSessionJoinClosedReason(session: ClubSessionWindow, nowMs: number): string | null {
  const endMs = clubSessionEndMs(session);
  if (endMs == null || nowMs < endMs) return null;
  return "Esta sessão já terminou.";
}
