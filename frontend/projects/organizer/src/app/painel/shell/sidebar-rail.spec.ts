import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { SidebarRailService, provideSidebarRail } from '@nexago/sidebar-rail';
import { SIDEBAR_RAIL_STORAGE_KEY } from './sidebar-rail';

interface FakeRect {
  top: number;
  right: number;
  height: number;
}

/** Âncora de mentira com retângulo conhecido — o serviço só lê `getBoundingClientRect`.
 *  O retângulo é mutável pra simular o item andando quando o menu rola. */
function anchorAt(rect: FakeRect): HTMLElement {
  return { getBoundingClientRect: () => rect as DOMRect } as unknown as HTMLElement;
}

/** A sidebar: só a faixa vertical visível importa. */
function viewportBetween(top: number, bottom: number): HTMLElement {
  return { getBoundingClientRect: () => ({ top, bottom }) as DOMRect } as unknown as HTMLElement;
}

describe('SidebarRailService', () => {
  function create(): SidebarRailService {
    TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection(), provideSidebarRail(SIDEBAR_RAIL_STORAGE_KEY)] });
    return TestBed.inject(SidebarRailService);
  }

  beforeEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));
  afterEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));

  it('começa com o menu aberto quando ninguém escolheu nada', () => {
    const rail = create();
    expect(rail.preferred()).toBe(false);
    expect(rail.active()).toBe(false);
  });

  it('volta recolhido pra quem deixou recolhido', () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    expect(create().active()).toBe(true);
  });

  it('alternar recolhe, expande e guarda a escolha no navegador', () => {
    const rail = create();

    rail.toggle();
    expect(rail.active()).toBe(true);
    expect(localStorage.getItem(SIDEBAR_RAIL_STORAGE_KEY)).toBe('1');

    rail.toggle();
    expect(rail.active()).toBe(false);
    expect(localStorage.getItem(SIDEBAR_RAIL_STORAGE_KEY)).toBe('0');
  });

  it('em tela estreita o recolhido não vale, mas a escolha fica guardada pra quando alargar', () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    const rail = create();

    rail.narrow.set(true);
    expect(rail.active()).toBe(false);
    expect(rail.preferred()).toBe(true);

    rail.narrow.set(false);
    expect(rail.active()).toBe(true);
  });

  it('a etiqueta fica à direita do item, centrada na altura dele', () => {
    const rail = create();
    rail.toggle();

    rail.showTip(anchorAt({ top: 100, right: 58, height: 40 }), '  Inscrições ');

    expect(rail.tip()).toEqual({ text: 'Inscrições', top: 120, left: 68 });
  });

  it('com o menu aberto não há etiqueta — o nome já está escrito ao lado do ícone', () => {
    const rail = create();
    rail.showTip(anchorAt({ top: 100, right: 226, height: 40 }), 'Inscrições');
    expect(rail.tip()).toBeNull();
  });

  it('item sem nome não ganha etiqueta vazia', () => {
    const rail = create();
    rail.toggle();
    rail.showTip(anchorAt({ top: 100, right: 58, height: 40 }), '   ');
    expect(rail.tip()).toBeNull();
  });

  it('alternar apaga a etiqueta — o item mudou de lugar', () => {
    const rail = create();
    rail.toggle();
    rail.showTip(anchorAt({ top: 100, right: 58, height: 40 }), 'Recolher menu');

    rail.toggle();

    expect(rail.tip()).toBeNull();
  });

  it('estreitar a janela apaga a etiqueta, mesmo sem o ponteiro sair do item', () => {
    const rail = create();
    rail.toggle();
    rail.showTip(anchorAt({ top: 100, right: 58, height: 40 }), 'Inscrições');

    rail.narrow.set(true);

    expect(rail.tip()).toBeNull();
  });

  it('ao rolar o menu a etiqueta acompanha o item', () => {
    const rail = create();
    rail.toggle();
    const rect = { top: 700, right: 58, height: 40 };
    rail.showTip(anchorAt(rect), 'Avaliações');

    rect.top = 560; // o navegador rolou o menu pra trazer o item focado pra vista
    rail.followScroll(viewportBetween(0, 768));

    expect(rail.tip()).toEqual({ text: 'Avaliações', top: 580, left: 68 });
  });

  it('ao rolar, a etiqueta some quando o item sai da área visível', () => {
    const rail = create();
    rail.toggle();
    const rect = { top: 100, right: 58, height: 40 };
    rail.showTip(anchorAt(rect), 'Inscrições');

    rect.top = -60;
    rail.followScroll(viewportBetween(0, 768));

    expect(rail.tip()).toBeNull();
  });

  it('item que sai do DOM leva a etiqueta dele — e só a dele', () => {
    const rail = create();
    rail.toggle();
    const financeiro = anchorAt({ top: 100, right: 58, height: 40 });
    const links = anchorAt({ top: 200, right: 58, height: 40 });
    rail.showTip(financeiro, 'Financeiro');

    rail.releaseTip(links);
    expect(rail.tip()?.text).toBe('Financeiro');

    rail.releaseTip(financeiro);
    expect(rail.tip()).toBeNull();
  });

  it('navegador sem armazenamento: abre com o menu aberto e alternar ainda funciona', () => {
    spyOn(Storage.prototype, 'getItem').and.throwError('bloqueado');
    spyOn(Storage.prototype, 'setItem').and.throwError('bloqueado');
    const rail = create();
    expect(rail.active()).toBe(false);

    rail.toggle();

    expect(rail.active()).toBe(true);
  });
});
