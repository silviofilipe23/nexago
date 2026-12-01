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

describe('TorneioDetalheComponent — lista de categorias com qualify', () => {
  async function mount(t: OrganizerTournament): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [TorneioDetalheComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    const fixture = TestBed.createComponent(TorneioDetalheComponent);
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(t);
    // Uma inscrição na principal a deixa lotada (maxTeams 1) e libera "Gerar chave".
    internals.inscriptions.set([{ id: 'i1', categoryId: 'main', paid: true } as TournamentInscription]);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  const link = { qualifyCategoryId: 'q', mainCategoryId: 'main', spots: 4, directSpots: 12, promotedCount: 0 };
  const rows = (el: HTMLElement) => el.querySelectorAll('.og-torneio-cat');
  const genKey = (el: HTMLElement) =>
    Array.from(el.querySelectorAll('.og-torneio-cat-cta a, .og-torneio-cat-cta button')).find((e) => e.textContent?.includes('Gerar chave'));

  it('com vínculo: qualify aninhado na principal, aviso e "Gerar chave" desabilitado', async () => {
    const el = await mount(
      tournament({
        categories: [category('main', 'Principal'), category('q', 'Qualificatória', { bracketStatus: 'published' }), category('outra', 'Outra')],
        qualifyLinks: [link],
      }),
    );
    expect(rows(el).length).toBe(2);
    const text = el.textContent ?? '';
    expect(text).toContain('Qualify');
    expect(text).toContain('Qualificatória');
    expect(text).toContain('4 vagas na chave principal');
    expect(text).toContain('Aguardando 4 classificados do qualify');
    const btn = genKey(el) as HTMLButtonElement;
    expect(btn.tagName).toBe('BUTTON');
    expect(btn.disabled).toBe(true);
    expect(btn.getAttribute('title')).toBe('Disponível quando o qualify terminar');
  });

  it('qualify encerrado: sem aviso e "Gerar chave" volta a ser link', async () => {
    const el = await mount(
      tournament({ categories: [category('main', 'Principal'), category('q', 'Qualificatória', { bracketStatus: 'completed' })], qualifyLinks: [link] }),
    );
    expect(el.textContent).not.toContain('Aguardando');
    expect(genKey(el)?.tagName).toBe('A');
  });

  it('sem vínculo: uma linha por categoria e "Gerar chave" é link', async () => {
    const el = await mount(tournament({ categories: [category('main', 'Principal'), category('q', 'Qualificatória')] }));
    expect(rows(el).length).toBe(2);
    expect(el.textContent).not.toContain('vagas na chave principal');
    expect(el.textContent).not.toContain('Aguardando');
    expect(genKey(el)?.tagName).toBe('A');
  });
});
