import { provideZonelessChangeDetection, signal, type WritableSignal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { League } from '@nexago/leagues';
import { AuthService } from '../../auth/auth.service';
import { liga } from '../ligas/liga-capa-padrao.spec';
import { EventosListComponent } from './eventos-list.component';

describe('EventosListComponent (liga em escada)', () => {
  async function card(l: League): Promise<HTMLElement> {
    TestBed.resetTestingModule();
    await TestBed.configureTestingModule({
      imports: [EventosListComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: AuthService, useValue: { user: signal(null), isSuperAdmin: signal(false) } },
      ],
    }).compileComponents();
    const fixture = TestBed.createComponent(EventosListComponent);
    (fixture.componentInstance as unknown as { leagues: WritableSignal<League[]> }).leagues.set([l]);
    await fixture.whenStable();
    return fixture.nativeElement.querySelector('.og-evento-card') as HTMLElement;
  }

  const stage = (n: number) => ({ id: `round-${n}`, name: `Rodada ${n}` }) as League['stages'][number];

  it('entra como liga, com as rodadas contadas como etapas, e abre a tela do ranking', async () => {
    const el = await card(liga({ ladderId: 'l1', ladderStatus: 'running', stages: [stage(1), stage(2)] }));
    expect(el.getAttribute('href')).toBe('/painel/escadas/l1');
    expect(el.textContent).toContain('Liga em escada');
    expect(el.textContent).toContain('Em andamento');
    expect(el.querySelector('.og-evento-card-progress-row .val')!.textContent).toBe('2');
  });

  it('escondida do atleta e em andamento não vira "Rascunho" para o organizador', async () => {
    const el = await card(liga({ ladderId: 'l1', ladderStatus: 'running', listingStatus: 'draft' }));
    expect(el.querySelector('.og-evento-status')!.textContent).toBe('Em andamento');
  });

  it('a liga de circuito segue abrindo as telas da liga', async () => {
    expect((await card(liga())).getAttribute('href')).toBe('/painel/ligas/l1');
  });
});
