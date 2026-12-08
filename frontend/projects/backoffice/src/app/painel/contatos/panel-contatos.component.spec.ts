import { provideZonelessChangeDetection, signal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import type { SiteLead, SiteLeadPersona } from './data/site-leads';
import { SiteLeadsRepository, type SiteLeadsCursor, type SiteLeadsPage } from './data/site-leads.repository';
import { PanelContatosComponent } from './panel-contatos.component';

function lead(over: Partial<SiteLead> = {}): SiteLead {
  return {
    id: 'l1',
    name: 'Carla Mendes',
    email: 'carla@arenasol.com',
    phone: '(62) 99999-0000',
    org: 'Arena Sol',
    message: 'Quero colocar a arena na nexaGO.',
    persona: 'arena',
    createdAt: new Date(2026, 11, 7, 14, 30),
    ...over,
  };
}

const FIRST = [
  lead(),
  lead({ id: 'l2', name: 'Rafael Lima', email: 'rafa@circuito.com', org: 'Circuito Praia', persona: 'organizador' }),
  lead({ id: 'l3', name: 'Bia', email: 'bia@gmail.com', phone: '', org: '', persona: 'geral', message: 'Como baixo o app?' }),
];

const CURSOR = {} as SiteLeadsCursor;

type ListPage = (persona: SiteLeadPersona | null, after: SiteLeadsCursor | null) => Promise<SiteLeadsPage>;

describe('PanelContatosComponent', () => {
  let fixture: ComponentFixture<PanelContatosComponent>;

  async function mount(listPage: ListPage, countByPersona = () => Promise.resolve({ arena: 4, organizador: 2, geral: 1 })) {
    await TestBed.configureTestingModule({
      imports: [PanelContatosComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: AuthService, useValue: { displayName: signal(null), user: signal(null) } },
        { provide: SiteLeadsRepository, useValue: { listPage, countByPersona } },
      ],
    }).compileComponents();
    fixture = TestBed.createComponent(PanelContatosComponent);
    fixture.detectChanges();
    await settle();
    return fixture.nativeElement as HTMLElement;
  }

  async function settle(): Promise<void> {
    await new Promise((resolve) => setTimeout(resolve));
    await fixture.whenStable();
  }

  const names = (host: HTMLElement) => [...host.querySelectorAll('.lead .name')].map((e) => e.textContent!.trim());
  const chip = (host: HTMLElement, label: string) =>
    [...host.querySelectorAll<HTMLButtonElement>('.bo-chip')].find((b) => b.textContent!.trim().startsWith(label))!;

  it('lista os contatos com persona legível, e-mail, WhatsApp, mensagem e data', async () => {
    const host = await mount(() => Promise.resolve({ rows: FIRST, next: null }));
    expect(names(host)).toEqual(['Carla Mendes', 'Rafael Lima', 'Bia']);

    const first = host.querySelector('.lead')!;
    expect(first.querySelector('bo-pill')!.textContent!.trim()).toBe('Arena');
    expect(first.querySelector('.org')!.textContent!.trim()).toBe('Arena Sol');
    const hrefs = [...first.querySelectorAll('a')].map((a) => a.getAttribute('href'));
    expect(hrefs).toEqual(['mailto:carla@arenasol.com', 'https://wa.me/5562999990000']);
    expect(first.querySelector('.message')!.textContent).toContain('Quero colocar a arena');
    expect(first.querySelector('.date')!.textContent).toContain('07/12/2026');

    const geral = host.querySelectorAll('.lead')[2]!;
    expect(geral.querySelector('bo-pill')!.textContent!.trim()).toBe('Contato geral');
    expect(geral.querySelector('.org')).toBeNull();
    expect(geral.querySelectorAll('a').length).toBe(1);
  });

  it('chips mostram o total por persona e o filtro recarrega do servidor', async () => {
    const calls: Array<SiteLeadPersona | null> = [];
    const host = await mount((persona) => {
      calls.push(persona);
      return Promise.resolve({ rows: FIRST.filter((l) => !persona || l.persona === persona), next: null });
    });
    expect(chip(host, 'Todos').textContent!.trim()).toBe('Todos · 7');
    expect(chip(host, 'Organizador').textContent!.trim()).toBe('Organizador · 2');

    chip(host, 'Organizador').click();
    await settle();
    expect(calls).toEqual([null, 'organizador']);
    expect(names(host)).toEqual(['Rafael Lima']);
  });

  it('busca por nome, e-mail ou organização nos contatos carregados', async () => {
    const host = await mount(() => Promise.resolve({ rows: FIRST, next: null }));
    const input = host.querySelector<HTMLInputElement>('.search-input')!;
    input.value = 'praia';
    input.dispatchEvent(new Event('input'));
    await settle();
    expect(names(host)).toEqual(['Rafael Lima']);

    input.value = 'ninguem';
    input.dispatchEvent(new Event('input'));
    await settle();
    expect(host.querySelector('.status')!.textContent).toContain('Nenhum contato carregado bate com');
  });

  it('"Carregar mais" pede a próxima página a partir do cursor e some no fim', async () => {
    const afters: Array<SiteLeadsCursor | null> = [];
    const host = await mount((_persona, after) => {
      afters.push(after);
      return Promise.resolve(
        after ? { rows: [lead({ id: 'l9', name: 'Antigo' })], next: null } : { rows: FIRST, next: CURSOR },
      );
    });
    const more = [...host.querySelectorAll<HTMLButtonElement>('.more button')].find((b) =>
      b.textContent!.includes('Carregar mais'),
    )!;
    more.click();
    await settle();
    expect(afters).toEqual([null, CURSOR]);
    expect(names(host)).toEqual(['Carla Mendes', 'Rafael Lima', 'Bia', 'Antigo']);
    expect(host.querySelector('.more')).toBeNull();
  });

  it('sem permissão: mostra o aviso e os chips sem contagem', async () => {
    const host = await mount(
      () => Promise.reject({ code: 'permission-denied' }),
      () => Promise.reject({ code: 'permission-denied' }),
    );
    expect(host.querySelector('.bo-alert')!.textContent).toContain('Sem permissão para ler os contatos');
    expect(chip(host, 'Todos').textContent!.trim()).toBe('Todos');
  });
});
