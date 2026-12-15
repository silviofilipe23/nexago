/** Rótulos da tela de Comunicação — funções puras pra o template só exibir. */

export const MESSAGE_MAX_LENGTH = 500;

/** A partir daqui o contador mostra o teto e fica laranja. */
const MESSAGE_NEAR_LIMIT = 400;

export function charCountLabel(length: number): string {
  const base = `${length} ${length === 1 ? 'caractere' : 'caracteres'}`;
  return isNearMessageLimit(length) ? `${base} de ${MESSAGE_MAX_LENGTH}` : base;
}

export function isNearMessageLimit(length: number): boolean {
  return length >= MESSAGE_NEAR_LIMIT;
}

/** O histórico é paginado: com mais páginas por carregar, o total é "pelo menos N". */
export function historyCountLabel(loaded: number, hasMore: boolean): string {
  const count = hasMore ? `${loaded}+` : `${loaded}`;
  return `${count} ${loaded === 1 && !hasMore ? 'enviado' : 'enviados'}`;
}

const TIME = new Intl.DateTimeFormat('pt-BR', { hour: '2-digit', minute: '2-digit' });
const DAY = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit' });

/** Hora pura nos avisos de hoje; data + hora nos de outros dias (senão "08:00" fica ambíguo). */
export function sentAtLabel(sentAt: Date, now: Date = new Date()): string {
  const sameDay =
    sentAt.getFullYear() === now.getFullYear() &&
    sentAt.getMonth() === now.getMonth() &&
    sentAt.getDate() === now.getDate();
  return sameDay ? TIME.format(sentAt) : `${DAY.format(sentAt)} · ${TIME.format(sentAt)}`;
}

export function pushDeliveredLabel(count: number): string {
  return `${count} push ${count === 1 ? 'entregue' : 'entregues'}`;
}
