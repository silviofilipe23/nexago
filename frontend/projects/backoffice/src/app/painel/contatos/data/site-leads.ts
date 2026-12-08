/**
 * Contatos que chegam pelo site público (coleção de topo `leads`).
 *
 * Quem grava é o site, direto do navegador: o formulário B2B de `/arenas` e
 * `/organizadores` (`submitLead`) e o de `/contato` (`submitContactLead`, persona
 * `geral`, `org` vazio). Aqui só se lê: o formato é o do site e não muda.
 */

export type SiteLeadPersona = 'arena' | 'organizador' | 'geral';

export const SITE_LEAD_PERSONAS: readonly SiteLeadPersona[] = ['arena', 'organizador', 'geral'];

const PERSONA_LABEL: Record<SiteLeadPersona, string> = {
  arena: 'Arena',
  organizador: 'Organizador',
  geral: 'Contato geral',
};

export interface SiteLead {
  id: string;
  name: string;
  email: string;
  phone: string;
  org: string;
  message: string;
  /** `null` quando o documento traz um valor fora das três personas do site. */
  persona: SiteLeadPersona | null;
  createdAt: Date | null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

export function isSiteLeadPersona(value: unknown): value is SiteLeadPersona {
  return typeof value === 'string' && (SITE_LEAD_PERSONAS as readonly string[]).includes(value);
}

/** Converte o documento cru. `createdAt` chega como `Date` (já convertido do Timestamp) ou nulo. */
export function toSiteLead(id: string, data: Record<string, unknown>, createdAt: Date | null): SiteLead {
  return {
    id,
    name: text(data['name']) || 'Sem nome',
    email: text(data['email']).toLowerCase(),
    phone: text(data['phone']),
    org: text(data['org']),
    message: text(data['message']),
    persona: isSiteLeadPersona(data['persona']) ? data['persona'] : null,
    createdAt,
  };
}

export function personaLabel(persona: SiteLeadPersona | null): string {
  return persona == null ? 'Outro' : PERSONA_LABEL[persona];
}

const BR_LOCAL_DIGITS = new Set([10, 11]);
const BR_INTL_DIGITS = new Set([12, 13]);

/**
 * Link do WhatsApp para o telefone digitado no site, que chega livre
 * ("(62) 99999-0000", "+55 62 ..."). Só monta o link quando dá para ter certeza
 * de que é um número brasileiro com DDD; o resto fica só como texto.
 */
export function whatsappHref(phone: string): string | null {
  const digits = phone.replace(/\D/g, '');
  if (BR_LOCAL_DIGITS.has(digits.length) && !digits.startsWith('0')) {
    return `https://wa.me/55${digits}`;
  }
  if (BR_INTL_DIGITS.has(digits.length) && digits.startsWith('55')) {
    return `https://wa.me/${digits}`;
  }
  return null;
}

export function mailtoHref(email: string): string | null {
  return email.includes('@') ? `mailto:${email}` : null;
}

function normalize(value: string): string {
  return value
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase();
}

/** Busca por nome, e-mail ou organização, sem diferenciar acento nem caixa. */
export function matchesLeadSearch(lead: SiteLead, term: string): boolean {
  const needle = normalize(term.trim());
  if (!needle) {
    return true;
  }
  return [lead.name, lead.email, lead.org].some((field) => normalize(field).includes(needle));
}

/** Mensagem da tela para falhas de leitura do Firestore. */
export function siteLeadsErrorMessage(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  if (typeof code === 'string' && code.includes('permission-denied')) {
    return 'Sem permissão para ler os contatos. A tela precisa do papel admin e das rules de "leads" publicadas.';
  }
  if (typeof code === 'string' && code.includes('failed-precondition')) {
    return 'O filtro precisa do índice de "leads" (persona + data) publicado no Firestore.';
  }
  if (typeof code === 'string' && (code.includes('unavailable') || code.includes('deadline-exceeded'))) {
    return 'Sem resposta do servidor. Verifique a conexão e tente de novo.';
  }
  return 'Não foi possível carregar os contatos.';
}
