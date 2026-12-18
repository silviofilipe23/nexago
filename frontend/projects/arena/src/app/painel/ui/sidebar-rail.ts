import { EnvironmentInjector, InjectionToken, Injector, inject, type Provider } from '@angular/core';
import { SidebarRailService, provideSidebarRail } from '@nexago/sidebar-rail';

/** A escolha é de quem opera, não da arena: fica no navegador. `'1'` = menu recolhido.
 *  É a mesma chave do recolher antigo do painel (`PanelNavStateService`), então quem já tinha
 *  recolhido continua recolhido. O comportamento mora em `@nexago/sidebar-rail`, igual nos portais. */
export const SIDEBAR_RAIL_STORAGE_KEY = 'ar.nav.collapsed';

/** Uma instância só para o app inteiro, criada quando o primeiro shell pede.
 *
 *  O organizador e o CT põem `provideSidebarRail` no shell, que lá vive enquanto se navega dentro
 *  do painel. Aqui não há rota de layout: cada uma das telas monta o próprio `<ar-panel-shell>`, e
 *  um serviço por shell nasceria e morreria a cada clique. Na raiz ele atravessa a navegação, e o
 *  `providedIn: 'root'` dispensa registrar algo em `app.config.ts` (e em cada spec de tela). */
const ARENA_SIDEBAR_RAIL = new InjectionToken<SidebarRailService>('ARENA_SIDEBAR_RAIL', {
  providedIn: 'root',
  factory: () =>
    Injector.create({
      name: 'ArenaSidebarRail',
      parent: inject(EnvironmentInjector),
      providers: provideSidebarRail(SIDEBAR_RAIL_STORAGE_KEY),
    }).get(SidebarRailService),
});

/** Vai nos `providers` do shell: entrega o serviço da raiz à `nxRailTip` e ao `<nx-rail-tip />`. */
export function provideArenaSidebarRail(): Provider {
  return { provide: SidebarRailService, useFactory: () => inject(ARENA_SIDEBAR_RAIL) };
}
