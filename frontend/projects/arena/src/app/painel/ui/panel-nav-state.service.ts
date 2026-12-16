import { Injectable, signal } from '@angular/core';
import { ARENA_NAV_GROUPS, type ArenaNavGroup } from './panel-nav.model';

/** `null` = nada guardado ainda (o usuário nunca escolheu); `'none'` = o
 *  usuário fechou tudo de propósito; nome de grupo = esse grupo aberto.
 *  Precisa dos três porque `null` fazendo dupla função ("nunca escolheu" E
 *  "fechou tudo") era o bug: fechar o grupo da rota ativa gravava `null`, o
 *  shell caía de novo no fallback de rota ativa e o grupo reabria sozinho. */
export type StoredOpenGroup = ArenaNavGroup | 'none' | null;

interface StoredNavState {
  openGroup: StoredOpenGroup;
  scrollTop: number;
}

const EMPTY: StoredNavState = { openGroup: null, scrollTop: 0 };

const COLLAPSED_KEY = 'ar.nav.collapsed';

function readCollapsed(): boolean {
  try {
    return localStorage.getItem(COLLAPSED_KEY) === '1';
  } catch {
    return false;
  }
}

function isGroup(value: unknown): value is ArenaNavGroup {
  return typeof value === 'string' && (ARENA_NAV_GROUPS as readonly string[]).includes(value);
}

function isStoredOpenGroup(value: unknown): value is ArenaNavGroup | 'none' {
  return value === 'none' || isGroup(value);
}

/** Grupo aberto e rolagem do menu, por arena.
 *
 *  Existe porque as 38 telas instanciam `<ar-panel-shell>` cada uma e
 *  `app.routes.ts` não tem rota de layout: o shell é destruído e recriado a cada
 *  navegação. Sem isto, o menu voltaria ao estado inicial a cada clique.
 *
 *  Todo acesso ao `localStorage` é protegido: em aba anônima ou com storage
 *  bloqueado ele lança, e uma preferência de menu não pode derrubar o painel. */
@Injectable({ providedIn: 'root' })
export class PanelNavStateService {
  private readonly cache = new Map<string, StoredNavState>();

  /** Sidebar recolhida (só ícones) no desktop. É preferência da pessoa, não da arena: trocar de
   *  arena não devolve o menu largo. Signal porque o shell é recriado a cada navegação e a
   *  próxima instância precisa nascer já no estado certo, sem piscar largo → estreito. */
  readonly collapsed = signal(readCollapsed());

  setCollapsed(value: boolean): void {
    this.collapsed.set(value);
    try {
      localStorage.setItem(COLLAPSED_KEY, value ? '1' : '0');
    } catch {
      // storage indisponível: vale só para a sessão atual
    }
  }

  openGroup(arenaId: string | null): StoredOpenGroup {
    return this.read(arenaId).openGroup;
  }

  setOpenGroup(arenaId: string | null, group: StoredOpenGroup): void {
    this.write(arenaId, { ...this.read(arenaId), openGroup: group });
  }

  scrollTop(arenaId: string | null): number {
    return this.read(arenaId).scrollTop;
  }

  setScrollTop(arenaId: string | null, value: number): void {
    this.write(arenaId, { ...this.read(arenaId), scrollTop: value });
  }

  private key(arenaId: string): string {
    return `ar.nav.${arenaId}`;
  }

  private read(arenaId: string | null): StoredNavState {
    if (!arenaId) return EMPTY;
    const cached = this.cache.get(arenaId);
    if (cached) return cached;

    let parsed: StoredNavState = EMPTY;
    try {
      const raw = localStorage.getItem(this.key(arenaId));
      if (raw) {
        const value = JSON.parse(raw) as Partial<StoredNavState>;
        parsed = {
          openGroup: isStoredOpenGroup(value.openGroup) ? value.openGroup : null,
          scrollTop: typeof value.scrollTop === 'number' ? value.scrollTop : 0,
        };
      }
    } catch {
      parsed = EMPTY;
    }

    this.cache.set(arenaId, parsed);
    return parsed;
  }

  private write(arenaId: string | null, state: StoredNavState): void {
    if (!arenaId) return;
    this.cache.set(arenaId, state);
    try {
      localStorage.setItem(this.key(arenaId), JSON.stringify(state));
    } catch {
      // storage indisponível: o cache em memória segura a sessão atual
    }
  }
}
