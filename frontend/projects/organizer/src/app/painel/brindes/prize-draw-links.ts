/**
 * Links do Sorteio de brindes, num módulo só (mesma razão de `draw-links.ts`): a URL
 * aparece no botão de copiar, no QR, no "abrir telão" e no comprovante.
 */

function trimBase(url: string): string {
  return url.replace(/\/+$/, '');
}

/** Telão público (TV da arena / OBS). */
export function prizeTelaoUrl(origin: string, tournamentId: string): string {
  return `${trimBase(origin)}/brindes/${tournamentId}`;
}

/** Comprovante público: registro com horários e hashes. */
export function prizeReceiptUrl(origin: string, tournamentId: string): string {
  return `${prizeTelaoUrl(origin, tournamentId)}/comprovante`;
}

/**
 * Link de divulgação: `/torneios/{id}/brindes` no domínio do portal do atleta, que o app
 * reivindica (App Links / Universal Links) — no celular com o app, abre direto a tela.
 */
export function prizeAppUrl(athleteBaseUrl: string, tournamentId: string): string {
  return `${trimBase(athleteBaseUrl)}/torneios/${tournamentId}/brindes`;
}
