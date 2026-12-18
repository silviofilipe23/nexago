import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { SidebarRailService, provideSidebarRail } from '@nexago/sidebar-rail';
import { SIDEBAR_RAIL_STORAGE_KEY } from './sidebar-rail';

/** O comportamento do trilho é testado no painel do organizador (mesmo serviço compartilhado);
 *  aqui fica só o que é do CT: a chave e a compatibilidade com o primeiro recolher do portal. */
describe('menu recolhido do CT', () => {
  function create(): SidebarRailService {
    TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection(), provideSidebarRail(SIDEBAR_RAIL_STORAGE_KEY)] });
    return TestBed.inject(SidebarRailService);
  }

  beforeEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));
  afterEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));

  it('quem já tinha recolhido o menu continua com ele recolhido', () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    expect(create().active()).toBeTrue();
  });

  it('abre expandido quando ninguém escolheu nada', () => {
    expect(create().active()).toBeFalse();
  });

  it('alternar guarda a escolha na chave do CT', () => {
    const rail = create();

    rail.toggle();
    expect(localStorage.getItem(SIDEBAR_RAIL_STORAGE_KEY)).toBe('1');

    rail.toggle();
    expect(localStorage.getItem(SIDEBAR_RAIL_STORAGE_KEY)).toBe('0');
    expect(rail.active()).toBeFalse();
  });

  it('na gaveta (celular) o menu abre inteiro, mas a escolha fica guardada', () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    const rail = create();

    rail.narrow.set(true);

    expect(rail.active()).toBeFalse();
    expect(rail.preferred()).toBeTrue();
  });
});
