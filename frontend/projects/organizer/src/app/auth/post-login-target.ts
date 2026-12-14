/** Destino padrão de quem entra no portal. */
export const PANEL_HOME = '/painel';

/**
 * Para onde mandar quem acabou de entrar (ou já estava logado ao abrir `/entrar`).
 * Só aceita caminho interno: `//evil.com` e URLs absolutas viram `/painel`, senão o
 * `?redirect=` da tela de login vira um open redirect.
 */
export function postLoginTarget(redirect: string | null | undefined): string {
  if (redirect && redirect.startsWith('/') && !redirect.startsWith('//')) {
    return redirect;
  }
  return PANEL_HOME;
}
