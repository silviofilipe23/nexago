import { Component, provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { VotingConfig, VotingStandings, VotingTally } from '../data/tournament-voting';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { OgBellComponent } from '../shell/og-bell.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { DestaqueApi } from './destaque.api';
import { DestaqueOverviewComponent } from './destaque-overview.component';
import { standingFixture, tallyFixture, tallyRow } from './destaque-fixtures';

@Component({ selector: 'og-bell', template: '' })
class OgBellStub {}

interface Internals {
  tournament: WritableSignal<Pick<OrganizerTournament, 'categories' | 'qualifyLinks'> | null>;
  config: WritableSignal<VotingConfig | null | undefined>;
  standings: WritableSignal<Record<string, VotingStandings>>;
  tallies: WritableSignal<Record<string, VotingTally>>;
}

const CATEGORIES = [
  { id: 'c1', name: 'Iniciante Masculino', gender: 'male' },
  { id: 'c2', name: 'Iniciante Feminino', gender: 'female' },
] as OrganizerTournamentCategory[];

const ON: VotingConfig = { enabled: true, awardName: 'Melhor jogador da competição', categories: {} };

describe('DestaqueOverviewComponent (O2)', () => {
  let fixture: ComponentFixture<DestaqueOverviewComponent>;
  let el: HTMLElement;

  async function mount(config: VotingConfig | null): Promise<void> {
    const api = {
      watchTournament: () => () => undefined,
      watchConfig: () => () => undefined,
      watchStandings: () => () => undefined,
      watchTallies: () => () => undefined,
    };
    TestBed.configureTestingModule({
      providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: DestaqueApi, useValue: api }],
    });
    TestBed.overrideComponent(OgPageHeaderComponent, { remove: { imports: [OgBellComponent] }, add: { imports: [OgBellStub] } });
    fixture = TestBed.createComponent(DestaqueOverviewComponent);
    fixture.componentRef.setInput('id', 't1');
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set({ categories: CATEGORIES, qualifyLinks: [] });
    internals.config.set(config);
    internals.standings.set({ c1: standingFixture('c1', 'open'), c2: standingFixture('c2', 'final_stretch') });
    internals.tallies.set({
      c1: tallyFixture({ athleteVoters: 21, athleteTotal: 32, publicVoters: 86, newAccountVoters: 30, rows: [tallyRow('u1', 'Rafael Moura', 70, 34)] }),
      c2: tallyFixture({ athleteVoters: 24, athleteTotal: 28, publicVoters: 102, newAccountVoters: 28, rows: [tallyRow('u2', 'Marina Couto', 80, 38)] }),
    });
    await fixture.whenStable();
    el = fixture.nativeElement as HTMLElement;
  }

  it('votação desligada: mostra a entrada do O1, não a tabela', async () => {
    await mount(null);
    expect(el.querySelector('table')).toBeNull();
    const cta = el.querySelector('a.ov-configure') as HTMLAnchorElement;
    expect(cta.getAttribute('href')).toBe('/painel/eventos/t1/destaque/configurar');
  });

  it('tem "Baixar QR code" e "Abrir no telão" na tela de votação', async () => {
    await mount(ON);
    const qr = Array.from(el.querySelectorAll('button')).find((b) => (b.textContent ?? '').includes('Baixar QR code'));
    expect(qr).toBeDefined();
    const telao = Array.from(el.querySelectorAll('a')).find((a) => (a.textContent ?? '').includes('Abrir no telão'))!;
    expect(telao.getAttribute('href')).toBe('/telao/t1?tela=votacao');
    expect(telao.getAttribute('target')).toBe('_blank');
  });

  it('KPIs vêm dos tallies e a reta final ainda mostra quem está na frente', async () => {
    await mount(ON);
    const kpis = el.querySelector('.ov-kpis')!.textContent ?? '';
    expect(kpis).toContain('233');
    expect(kpis).toContain('45');
    expect(kpis).toContain('de 60');
    expect(kpis).toContain('188');
    expect(kpis).toContain('58');
    const row = Array.from(el.querySelectorAll('tbody tr')).find((r) => (r.textContent ?? '').includes('Iniciante Feminino'))!;
    expect(row.textContent).toContain('PLACAR ESCONDIDO');
    expect(row.textContent).toContain('Marina Couto');
    expect(row.textContent).toContain('38%');
  });

  it('cabeçalho conta as categorias e o card da tabela mostra quantas ainda recebem voto', async () => {
    await mount(ON);
    expect(el.querySelector('og-page-header')!.textContent).toContain('Premiação individual · 2 categorias');
    expect(el.querySelector('.ov-count')!.textContent!.trim()).toBe('2 abertas');
  });
});
