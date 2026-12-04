/**
 * Mensagem amigável para erro de callable do Sorteio de brindes.
 *
 * Nunca mostra o erro cru: callable não deployada devolve "NOT FOUND", erro interno vem
 * como "INTERNAL". Só a mensagem escrita pelo servidor para o organizador (precondição,
 * argumento inválido) passa adiante, e mesmo assim só se parecer frase de gente.
 */

const GENERIC = 'Não foi possível concluir a ação. Tente de novo em instantes.';

const BY_CODE: Record<string, string> = {
  unauthenticated: 'Sua sessão expirou. Entre de novo no painel.',
  'permission-denied': 'Você não tem permissão para gerenciar este torneio.',
  unavailable: 'Sem conexão com o servidor. Confira a internet e tente de novo.',
  'deadline-exceeded': 'O servidor demorou para responder. Confira se a ação aconteceu antes de repetir.',
};

/** Códigos em que o servidor escreve a mensagem pensando no organizador. */
const SERVER_WORDED = new Set(['failed-precondition', 'invalid-argument', 'already-exists', 'out-of-range', 'resource-exhausted']);

function isHumanMessage(message: string): boolean {
  const m = message.trim();
  return m.length >= 8 && m.includes(' ') && /[a-zà-ú]/.test(m) && !/^[A-Z_\s]+$/.test(m);
}

export function friendlyPrizeDrawError(error: unknown, fallback: string = GENERIC): string {
  const err = (error ?? {}) as { code?: unknown; message?: unknown };
  const code = typeof err.code === 'string' ? err.code.replace(/^functions\//, '') : '';
  const message = typeof err.message === 'string' ? err.message : '';
  const mapped = BY_CODE[code];
  if (mapped) return mapped;
  if (SERVER_WORDED.has(code) && isHumanMessage(message)) return message.trim();
  if (/network|offline|failed to fetch/i.test(message)) return BY_CODE['unavailable']!;
  return fallback;
}
