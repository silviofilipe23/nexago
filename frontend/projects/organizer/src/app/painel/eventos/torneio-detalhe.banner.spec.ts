import { provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { TournamentInscription } from '../data/inscriptions-repository';
import { EMPTY_TOURNAMENT_COLLECTED } from '../data/tournament-collected';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { TorneioDetalheComponent } from './torneio-detalhe.component';

function category(id: string, name: string, over: Partial<OrganizerTournamentCategory> = {}): OrganizerTournamentCategory {
  return { id, name, gender: 'male', maxTeams: 1, entryFee: 0, teamSize: null, bracketFormat: null, teamsPerGroup: 3, qualifiersPerGroup: 2,
    kocTeamsPerCourt: 4, kocRoundsPerBracket: 1, kocQualifiersPerRound: 2, kocPhases: null, kocMaxTeamsPerRound: 5, kocRoundDurationSec: 900,
    bestOf: null, uniformType: null, uniformNumberOnShirt: false, uniformNameOnShirt: false, uniformSizeOptionsTop: [], uniformSizeOptionsShorts: [], ...over };
}

function tournament(over: Partial<OrganizerTournament>): OrganizerTournament {
  return {
    id: 't1', name: 'Circuito', managerId: 'u1', sportLabel: 'Beach Tennis', sportId: 'beachTennis', coverUrl: null, status: 'andamento',
    visibility: 'publicListing', paymentMode: 'appPixCard', collected: EMPTY_TOURNAMENT_COLLECTED, startAt: null, endAt: null, city: null,
    location: null, qualifyLinks: [], categories: [], capacity: null, waitlistEnabled: true, leagueId: null, courts: [], courtsCount: 0,
    matchOps: { dayStart: '08:00', dayEnd: '22:00', defaultMatchDurationMin: 30, minRestBetweenMatchesMin: 30, dynamicRescheduleEnabled: false },
    bigScreen: null, uniformRequired: false, uniformNumberOnShirt: false, uniformNameOnShirt: false, sponsors: [], myRole: null, ...over,
  };
}

interface Internals {
  tournament: WritableSignal<OrganizerTournament | null>;
  inscriptions: WritableSignal<TournamentInscription[]>;
}

describe('TorneioDetalheComponent — banner, KPIs e patrocinadores', () => {
  async function mount(t: OrganizerTournament, inscriptions: TournamentInscription[]): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [TorneioDetalheComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    const fixture = TestBed.createComponent(TorneioDetalheComponent);
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(t);
    internals.inscriptions.set(inscriptions);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  const insc = (id: string, categoryId: string): TournamentInscription => ({ id, categoryId, paid: true }) as TournamentInscription;
  const chips = (el: HTMLElement) => [...el.querySelectorAll('.og-torneio-hero-chip')].map((c) => c.textContent!.trim());

  it('mostra status, local · data e a lotação somada das categorias com limite', async () => {
    const el = await mount(
      tournament({
        status: 'inscricoes',
        location: 'Arena Seed',
        startAt: new Date(2026, 11, 10),
        // 3 em 4 vagas: a categoria lotada conta 2 (não 3) e a sem limite fica de fora.
        categories: [category('a', 'A', { maxTeams: 2 }), category('b', 'B', { maxTeams: 2 }), category('c', 'C', { maxTeams: null })],
      }),
      [insc('1', 'a'), insc('2', 'a'), insc('3', 'a'), insc('4', 'b'), insc('5', 'c')],
    );
    const status = el.querySelector('.og-torneio-hero-status');
    expect(status?.textContent?.trim()).toBe('Inscrições abertas');
    expect(status?.getAttribute('data-status')).toBe('inscricoes');
    expect(chips(el)[0]).toMatch(/^Arena Seed · 10 de dez\.?$/);
    expect(chips(el)).toContain('75% das vagas preenchidas');
  });

  it('sem categoria com limite, o selo de lotação some', async () => {
    const el = await mount(tournament({ categories: [category('c', 'C', { maxTeams: null })] }), [insc('1', 'c')]);
    expect(chips(el).some((c) => c.includes('vagas preenchidas'))).toBe(false);
    expect(chips(el)[0]).toBe('Local a definir · data a definir');
  });

  it('Avaliação sem nota fica apagada; patrocinadores vazios mostram o estado vazio', async () => {
    const el = await mount(tournament({ categories: [category('a', 'A')] }), []);
    const review = [...el.querySelectorAll('.og-torneio-kpi')].find((k) => k.querySelector('.og-kpi-label')?.textContent?.trim() === 'Avaliação');
    expect(review?.querySelector('.og-kpi-value')?.classList).toContain('dim');
    expect(el.querySelector('.og-sponsor-empty')?.textContent).toContain('Nenhum patrocinador cadastrado ainda.');
  });
});
