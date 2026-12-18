/**
 * Links do Ranking Escada no portal do atleta.
 *
 * `/ranking-escada/**` fica fora dos prefixos que o app reivindica como App Link / Universal
 * Link (`/convite/`, `/torneios`, `/torneios-convite`, `/convite-dupla`, `/reservar/`): o link
 * abre sempre no navegador, que é onde o convite é aceito. O app publicado não conhece essas
 * telas, então um prefixo reivindicado levaria o atleta para o fallback do app.
 */

export const LADDER_PATH = 'ranking-escada';

/** Token de convite: `randomBytes(16).toString('base64url')` do servidor (22 caracteres). */
const INVITE_TOKEN = /^[A-Za-z0-9_-]{16,64}$/;
/** Id de doc do Firestore gerado automaticamente (20 caracteres), com folga para ids manuais. */
const DOC_ID = /^[A-Za-z0-9_-]{1,64}$/;

export function isValidLadderId(id: string): boolean {
  return DOC_ID.test(id);
}

export function isValidInviteToken(token: string): boolean {
  return INVITE_TOKEN.test(token);
}

/** Entrada criada para o convidado: `inv_` + os 12 primeiros caracteres do token
 *  (`importEntriesCore` do servidor). Só serve para mostrar o nome no convite. */
export function invitedEntryIdOf(token: string): string {
  return `inv_${token.slice(0, 12)}`;
}

export function ladderPublicPath(ladderId: string): string {
  return `/${LADDER_PATH}/${ladderId}`;
}

export function ladderInvitePath(ladderId: string, token: string): string {
  return `/${LADDER_PATH}/${ladderId}/convite/${token}`;
}

function trimBase(base: string): string {
  return base.replace(/\/+$/, '');
}

export function ladderPublicUrl(athleteBaseUrl: string, ladderId: string): string {
  return `${trimBase(athleteBaseUrl)}${ladderPublicPath(ladderId)}`;
}

export function ladderInviteUrl(athleteBaseUrl: string, ladderId: string, token: string): string {
  return `${trimBase(athleteBaseUrl)}${ladderInvitePath(ladderId, token)}`;
}

/** Mensagem pronta para o organizador mandar no WhatsApp. */
export function ladderInviteMessage(athleteName: string, ladderName: string, url: string): string {
  const firstName = athleteName.trim().split(/\s+/)[0] ?? '';
  const greeting = firstName ? `Oi, ${firstName}!` : 'Oi!';
  return `${greeting} Você está na lista do ${ladderName}. Para garantir a sua posição, crie a sua conta no nexaGO e aceite o convite: ${url}`;
}

/** `wa.me` sem número: o organizador escolhe o contato no próprio WhatsApp. */
export function whatsAppShareUrl(message: string): string {
  return `https://wa.me/?text=${encodeURIComponent(message)}`;
}
