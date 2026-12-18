import { Component, provideZonelessChangeDetection, signal, type WritableSignal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import type { FinanceiroReachStatus } from '../data/tournament-role';
import type { OrganizerTournament, TournamentRole } from '../data/tournament.model';
import { FinanceiroReachService } from './financeiro-reach.service';
import { PanelShellComponent } from './panel-shell.component';
import { PanelContextService } from './panel-context.service';
import { PlansMenuService } from './plans-menu.service';
import { OgBellComponent } from './og-bell.component';
import { SIDEBAR_RAIL_STORAGE_KEY } from './sidebar-rail';

/** `og-bell` de verdade abre um `onSnapshot` real contra o Firestore de produção — sem sentido
 *  (e sem rede) nestes testes de gaveta e de menu, que não olham pra notificação nenhuma. */
@Component({ selector: 'og-bell', template: '' })
class OgBellStub {}

/** `MediaQueryList` de mentira com `matches` controlável, pra simular girar o tablet
 *  sem depender do tamanho real da janela do runner. */
function fakeMediaQueryList(initial: boolean) {
  const listeners = new Set<(e: MediaQueryListEvent) => void>();
  const mql = {
    matches: initial,
    addEventListener: (_: string, fn: (e: MediaQueryListEvent) => void) => listeners.add(fn),
    removeEventListener: (_: string, fn: (e: MediaQueryListEvent) => void) => listeners.delete(fn),
  };
  return {
    mql: mql as unknown as MediaQueryList,
    /** Simula a mudança de largura (girar o iPad, redimensionar a janela). */
    emit(matches: boolean) {
      mql.matches = matches;
      for (const fn of listeners) fn({ matches } as MediaQueryListEvent);
    },
    removedListeners: () => listeners.size === 0,
  };
}

function authStub() {
  return {
    isSuperAdmin: signal(false),
    user: signal({ uid: 'u1', email: 'org@nexago.com', photoURL: null }),
    displayName: signal('Organizador Teste'),
    signOutUser: () => Promise.resolve(),
  };
}

function ctxStub() {
  return {
    level: signal<'global' | 'liga' | 'torneio' | 'categoria'>('global'),
    tournament: signal(null),
    league: signal(null),
    category: signal(null),
    tournamentId: signal(null),
    myRole: signal<TournamentRole | null>(null),
    leagueBase: signal(null),
    tournamentBase: signal(null),
    categoryBase: signal(null),
  };
}

/** O serviço de verdade lê `listMyTournaments` do Firestore no construtor — teste unitário
 *  não fala com projeto vivo. `null` = alcance desconhecido (carregando ou falhou). */
function reachStub(tournaments: OrganizerTournament[] | null) {
  return {
    status: signal<FinanceiroReachStatus>(tournaments ? 'carregado' : 'desconhecido'),
    tournaments: signal(tournaments ?? []),
  };
}

function tournament(id: string, myRole: TournamentRole): OrganizerTournament {
  return { id, name: id, myRole } as OrganizerTournament;
}

/** Monta o shell com a largura pedida. `compact` = abaixo de 1024px, onde vira gaveta. */
async function mountShell(
  compact: boolean,
  reach: ReturnType<typeof reachStub>,
  plansMenu = false,
): Promise<{ fixture: ComponentFixture<PanelShellComponent>; media: ReturnType<typeof fakeMediaQueryList> }> {
  const media = fakeMediaQueryList(compact);
  spyOn(window, 'matchMedia').and.returnValue(media.mql);

  TestBed.overrideComponent(PanelShellComponent, { remove: { imports: [OgBellComponent] }, add: { imports: [OgBellStub] } });
  await TestBed.configureTestingModule({
    imports: [PanelShellComponent],
    providers: [
      provideZonelessChangeDetection(),
      provideRouter([{ path: '**', children: [] }]),
      { provide: AuthService, useValue: authStub() },
      { provide: PanelContextService, useValue: ctxStub() },
      { provide: FinanceiroReachService, useValue: reach },
      // O de verdade lê `appConfig/tournamentPlans` do Firestore.
      { provide: PlansMenuService, useValue: { enabled: signal(plansMenu) } },
    ],
  }).compileComponents();

  const fixture = TestBed.createComponent(PanelShellComponent);
  await fixture.whenStable();
  return { fixture, media };
}

describe('PanelShellComponent — gaveta de tablet', () => {
  let fixture: ComponentFixture<PanelShellComponent>;
  let media: ReturnType<typeof fakeMediaQueryList>;

  async function mount(compact: boolean): Promise<void> {
    ({ fixture, media } = await mountShell(compact, reachStub([])));
  }

  function host(): HTMLElement {
    return fixture.nativeElement as HTMLElement;
  }

  function burger(): HTMLButtonElement {
    return host().querySelector('.og-topbar-burger')!;
  }

  it('começa fechada e abre no hambúrguer', async () => {
    await mount(true);
    expect(host().classList).not.toContain('drawer-open');

    burger().click();
    await fixture.whenStable();

    expect(host().classList).toContain('drawer-open');
    expect(burger().getAttribute('aria-expanded')).toBe('true');
  });

  it('deixa o conteúdo inerte com a gaveta aberta, e a gaveta inerte com ela fechada', async () => {
    await mount(true);
    const nav = host().querySelector('.og-sidebar')!;
    const main = host().querySelector('.og-main')!;

    // Fechada: a gaveta está fora da tela, então não pode receber Tab.
    expect(nav.hasAttribute('inert')).toBe(true);
    expect(main.hasAttribute('inert')).toBe(false);

    burger().click();
    await fixture.whenStable();

    expect(nav.hasAttribute('inert')).toBe(false);
    expect(main.hasAttribute('inert')).toBe(true);
  });

  it('nunca marca nada como inerte em largura de desktop', async () => {
    await mount(false);
    expect(host().querySelector('.og-sidebar')!.hasAttribute('inert')).toBe(false);
    expect(host().querySelector('.og-main')!.hasAttribute('inert')).toBe(false);
  });

  it('fecha ao navegar — todo item da gaveta leva pra outra tela', async () => {
    await mount(true);
    burger().click();
    await fixture.whenStable();
    expect(host().classList).toContain('drawer-open');

    await TestBed.inject(Router).navigateByUrl('/painel/eventos');
    await fixture.whenStable();

    expect(host().classList).not.toContain('drawer-open');
  });

  it('fecha ao girar pra paisagem — senão o conteúdo fica inerte atrás de uma sidebar fixa', async () => {
    await mount(true);
    burger().click();
    await fixture.whenStable();

    media.emit(false);
    await fixture.whenStable();

    expect(host().classList).not.toContain('drawer-open');
    expect(host().querySelector('.og-main')!.hasAttribute('inert')).toBe(false);
  });

  it('solta o listener de largura ao destruir', async () => {
    await mount(true);
    fixture.destroy();
    expect(media.removedListeners()).toBe(true);
  });
});

describe('PanelShellComponent — menu recolhido', () => {
  let fixture: ComponentFixture<PanelShellComponent>;
  let media: ReturnType<typeof fakeMediaQueryList>;

  async function mount(compact = false): Promise<void> {
    ({ fixture, media } = await mountShell(compact, reachStub([])));
  }

  function host(): HTMLElement {
    return fixture.nativeElement as HTMLElement;
  }

  function toggle(): HTMLButtonElement {
    return host().querySelector('.og-rail-toggle')!;
  }

  function item(label: string): HTMLElement {
    return [...host().querySelectorAll<HTMLElement>('.og-sidebar .og-nav-item')].find(
      (el) => el.textContent!.trim() === label,
    )!;
  }

  function tip(): string | null {
    return host().querySelector('.nx-rail-tip')?.textContent?.trim() ?? null;
  }

  /** O ponteiro chegando no item. `touch` = dedo, que não tem "passar por cima". */
  function hover(pointerType = 'mouse'): PointerEvent {
    return new PointerEvent('pointerenter', { pointerType });
  }

  beforeEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));
  afterEach(() => localStorage.removeItem(SIDEBAR_RAIL_STORAGE_KEY));

  it('começa aberto, com o botão oferecendo recolher', async () => {
    await mount();
    expect(host().classList).not.toContain('rail');
    expect(toggle().getAttribute('aria-label')).toBe('Recolher menu');
  });

  it('o botão recolhe e depois expande', async () => {
    await mount();

    toggle().click();
    await fixture.whenStable();
    expect(host().classList).toContain('rail');
    expect(toggle().getAttribute('aria-label')).toBe('Expandir menu');

    toggle().click();
    await fixture.whenStable();
    expect(host().classList).not.toContain('rail');
  });

  it('quem deixou recolhido encontra recolhido ao voltar', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    expect(host().classList).toContain('rail');
  });

  it('recolhido, os rótulos continuam no DOM — é deles que vem o nome acessível do item', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    const labels = [...host().querySelectorAll('.og-sidebar .og-nav-item-label')].map((el) => el.textContent!.trim());
    expect(labels).toContain('Meus eventos');
    expect(labels).toContain('Configurações');
  });

  it('recolhido, os itens de menu ganham a animação de hover da lib; aberto, não', async () => {
    await mount();
    expect(item('Meus eventos').classList).not.toContain('nx-rail-item');

    toggle().click();
    await fixture.whenStable();

    expect(item('Meus eventos').classList).toContain('nx-rail-item');
    expect(item('Configurações').classList).toContain('nx-rail-item');
    // Só os itens de menu: o botão de recolher e a marca não saltam.
    expect(toggle().classList).not.toContain('nx-rail-item');
    expect(host().querySelector('.og-sidebar-brand')!.classList).not.toContain('nx-rail-item');
  });

  it('recolhido, o item anima a cor e o ícone dele (estilo da lib chega ao portal)', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    const link = item('Meus eventos');
    // Karma roda sem "reduzir movimento": a regra dentro de prefers-reduced-motion vale aqui.
    expect(getComputedStyle(link).transitionProperty).toContain('background-color');
    expect(getComputedStyle(link.firstElementChild!).transitionProperty).toContain('transform');
  });

  it('abaixo de 1024px a gaveta ignora o recolhido, e ele volta quando a janela alarga', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount(true);
    expect(host().classList).not.toContain('rail');

    media.emit(false);
    await fixture.whenStable();

    expect(host().classList).toContain('rail');
  });

  it('recolhido, passar o mouse num item mostra o nome dele; sair apaga', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();

    item('Meus eventos').dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Meus eventos');

    item('Meus eventos').dispatchEvent(new PointerEvent('pointerleave'));
    await fixture.whenStable();
    expect(tip()).toBeNull();
  });

  it('aberto, passar o mouse não mostra etiqueta nenhuma', async () => {
    await mount();
    item('Meus eventos').dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBeNull();
  });

  it('a etiqueta do botão acompanha o que ele faz agora', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    toggle().dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Expandir menu');
  });

  it('navegar apaga a etiqueta — o menu troca de itens com a rota', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    item('Meus eventos').dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Meus eventos');

    await TestBed.inject(Router).navigateByUrl('/painel/eventos');
    await fixture.whenStable();

    expect(tip()).toBeNull();
  });

  it('rolar o menu não apaga a etiqueta do item que continua à vista', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    item('Meus eventos').dispatchEvent(hover());
    await fixture.whenStable();

    host().querySelector('.og-sidebar')!.dispatchEvent(new Event('scroll'));
    await fixture.whenStable();

    expect(tip()).toBe('Meus eventos');
  });

  it('no dedo não há etiqueta — o toque a mostraria e o clique do mesmo toque a apagaria', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    item('Meus eventos').dispatchEvent(hover('touch'));
    await fixture.whenStable();
    expect(tip()).toBeNull();
  });

  it('foco pelo teclado mostra a etiqueta; foco que veio do clique, não', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    const alvo = item('Meus eventos');
    const focusVisible = spyOn(alvo, 'matches').and.returnValue(false);

    alvo.dispatchEvent(new FocusEvent('focus'));
    await fixture.whenStable();
    expect(tip()).toBeNull();

    focusVisible.and.returnValue(true);
    alvo.dispatchEvent(new FocusEvent('focus'));
    await fixture.whenStable();
    expect(tip()).toBe('Meus eventos');

    alvo.dispatchEvent(new FocusEvent('blur'));
    await fixture.whenStable();
    expect(tip()).toBeNull();
  });

  it('Esc apaga a etiqueta', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    item('Meus eventos').dispatchEvent(hover());
    await fixture.whenStable();

    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
    await fixture.whenStable();

    expect(tip()).toBeNull();
  });

  it('estreitar a janela com a etiqueta aberta leva a etiqueta junto', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    item('Meus eventos').dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Meus eventos');

    media.emit(true);
    await fixture.whenStable();

    expect(tip()).toBeNull();
  });

  it('o menu trocou de itens sem mudar de rota: a etiqueta não fica apontando pro vizinho', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    item('Meus eventos').dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Meus eventos');

    const ctx = TestBed.inject(PanelContextService) as unknown as {
      level: WritableSignal<string>;
      leagueBase: WritableSignal<string | null>;
    };
    ctx.leagueBase.set('/painel/ligas/l1');
    ctx.level.set('liga');
    await fixture.whenStable();

    expect(tip()).toBeNull();
  });

  it('abrir o menu do usuário apaga a etiqueta e marca o shell — é o que sobe a sidebar por cima do conteúdo', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    const usuario = host().querySelector<HTMLElement>('.og-sidebar-user-inner')!;
    usuario.dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Organizador Teste');

    usuario.click();
    await fixture.whenStable();

    expect(tip()).toBeNull();
    expect(host().classList).toContain('user-menu-open');
  });

  it('recolhido, voltar e o card do torneio ganham etiqueta com o nome', async () => {
    localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, '1');
    await mount();
    const ctx = TestBed.inject(PanelContextService) as unknown as {
      level: WritableSignal<string>;
      tournamentBase: WritableSignal<string | null>;
      tournament: WritableSignal<unknown>;
    };
    ctx.tournamentBase.set('/painel/eventos/t1');
    ctx.tournament.set({ id: 't1', name: 'Copa de Teste', sportLabel: 'Vôlei de praia', categories: [] });
    ctx.level.set('torneio');
    await fixture.whenStable();

    host().querySelector('.og-side-back')!.dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Voltar para Meus eventos');

    host().querySelector('.og-side-context')!.dispatchEvent(hover());
    await fixture.whenStable();
    expect(tip()).toBe('Torneio: Copa de Teste');
  });
});

describe('PanelShellComponent — item Financeiro no menu', () => {
  /** Rótulos dos itens da sidebar, na ordem em que a pessoa os lê. */
  async function navLabels(reach: ReturnType<typeof reachStub>): Promise<string[]> {
    const { fixture } = await mountShell(false, reach);
    const host = fixture.nativeElement as HTMLElement;
    return [...host.querySelectorAll('.og-sidebar .og-nav-item-label')].map((el) => el.textContent!.trim());
  }

  it('dono de um evento vê o item', async () => {
    expect(await navLabels(reachStub([tournament('a', 'owner')]))).toContain('Financeiro');
  });

  it('só administrador do evento NÃO vê o item', async () => {
    expect(await navLabels(reachStub([tournament('a', 'eventAdmin')]))).not.toContain('Financeiro');
  });

  it('alcance desconhecido (carregando ou falhou) mostra o item — falha aberto', async () => {
    expect(await navLabels(reachStub(null))).toContain('Financeiro');
  });
});

describe('PanelShellComponent — avaliações no menu', () => {
  function labels(fixture: ComponentFixture<PanelShellComponent>): string[] {
    const host = fixture.nativeElement as HTMLElement;
    return [...host.querySelectorAll('.og-sidebar .og-nav-item-label')].map((el) => el.textContent!.trim());
  }

  it('nível torneio tem Avaliações', async () => {
    const { fixture } = await mountShell(false, reachStub([]));
    const ctx = TestBed.inject(PanelContextService) as unknown as {
      level: WritableSignal<string>;
      tournamentBase: WritableSignal<string | null>;
    };
    ctx.tournamentBase.set('/painel/eventos/t1');
    ctx.level.set('torneio');
    await fixture.whenStable();
    expect(labels(fixture)).toContain('Avaliações');
    expect(labels(fixture)).toContain('Sorteio de brindes');
  });

  it('mídia no torneio vê só a Transmissão — nem "Editar torneio"', async () => {
    const { fixture } = await mountShell(false, reachStub([]));
    const ctx = TestBed.inject(PanelContextService) as unknown as {
      level: WritableSignal<string>;
      tournamentBase: WritableSignal<string | null>;
      myRole: WritableSignal<TournamentRole | null>;
    };
    ctx.tournamentBase.set('/painel/eventos/t1');
    ctx.myRole.set('media');
    ctx.level.set('torneio');
    await fixture.whenStable();
    const visiveis = labels(fixture);
    expect(visiveis).toContain('Transmissão');
    expect(visiveis).not.toContain('Editar torneio');
    expect(visiveis).not.toContain('Inscrições');
    expect(visiveis).not.toContain('Sorteio de brindes');
  });

  it('nível global tem Reputação', async () => {
    const { fixture } = await mountShell(false, reachStub([]));
    expect(labels(fixture)).toContain('Reputação');
  });
});

describe('PanelShellComponent — Planos & Sponsors no menu', () => {
  function labels(fixture: ComponentFixture<PanelShellComponent>): string[] {
    const host = fixture.nativeElement as HTMLElement;
    return [...host.querySelectorAll('.og-sidebar .og-nav-item-label')].map((el) => el.textContent!.trim());
  }

  it('flag apagada esconde o item', async () => {
    const { fixture } = await mountShell(false, reachStub([]));
    expect(labels(fixture)).not.toContain('Planos & Sponsors');
  });

  it('flag acesa mostra o item antes do Financeiro, como no protótipo', async () => {
    const { fixture } = await mountShell(false, reachStub([tournament('a', 'owner')]), true);
    const visiveis = labels(fixture);
    expect(visiveis.indexOf('Planos & Sponsors')).toBe(visiveis.indexOf('Financeiro') - 1);
  });
});
