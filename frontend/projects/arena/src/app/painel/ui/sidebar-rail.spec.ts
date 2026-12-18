import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { SidebarRailService, provideSidebarRail } from '@nexago/sidebar-rail';
import { SIDEBAR_RAIL_STORAGE_KEY } from './sidebar-rail';

/** O comportamento do trilho é testado no painel do organizador (mesmo serviço compartilhado);
 *  aqui fica só o que é da arena: a chave e a compatibilidade com o recolher antigo do painel. */
describe('menu recolhido da arena', () => {
  function create(): SidebarRailService {
    TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection(), provideSidebarRail(SIDEBAR_RAIL_STORAGE_KEY)] });
    return TestBed.inject(SidebarRailService);
  }

  beforeEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));
  afterEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));

  it('mantém a chave do recolher antigo do painel', () => {
    expect(SIDEBAR_RAIL_STORAGE_KEY).toBe('ar.nav.collapsed');
  });

  it('quem já tinha recolhido o menu continua com ele recolhido', () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    expect(create().active()).toBeTrue();
  });

  it('quem tinha expandido de volta (o antigo gravava "0") continua expandido', () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '0');
    expect(create().active()).toBeFalse();
  });

  it('alternar guarda a escolha na chave da arena', () => {
    const rail = create();

    rail.toggle();
    expect(localStorage.getItem(SIDEBAR_RAIL_STORAGE_KEY)).toBe('1');

    rail.toggle();
    expect(localStorage.getItem(SIDEBAR_RAIL_STORAGE_KEY)).toBe('0');
    expect(rail.active()).toBeFalse();
  });
});
