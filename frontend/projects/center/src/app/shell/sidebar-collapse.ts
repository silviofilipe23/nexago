/** Preferência por navegador: o sidenav do painel fica recolhido (só ícones) entre visitas. */
export const SIDEBAR_COLLAPSED_KEY = 'nexago.center.sidebarCollapsed';

/** `localStorage` pode lançar (aba anônima, dados bloqueados): sem leitura, abre expandido. */
export function readSidebarCollapsed(storage: Pick<Storage, 'getItem'> | null = safeStorage()): boolean {
  try {
    return storage?.getItem(SIDEBAR_COLLAPSED_KEY) === '1';
  } catch {
    return false;
  }
}

export function storeSidebarCollapsed(collapsed: boolean, storage: Pick<Storage, 'setItem' | 'removeItem'> | null = safeStorage()): void {
  try {
    if (collapsed) {
      storage?.setItem(SIDEBAR_COLLAPSED_KEY, '1');
    } else {
      storage?.removeItem(SIDEBAR_COLLAPSED_KEY);
    }
  } catch {
    /* sem persistência: vale só nesta sessão */
  }
}

function safeStorage(): Storage | null {
  try {
    return typeof localStorage === 'undefined' ? null : localStorage;
  } catch {
    return null;
  }
}
