import { TestBed } from '@angular/core/testing';
import { computed, provideZonelessChangeDetection, signal } from '@angular/core';
import { provideRouter } from '@angular/router';
import type { TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { GruposComponent } from './grupos.component';

function category(id: string, over: Partial<OrganizerTournamentCategory> = {}): OrganizerTournamentCategory {
  return { id, name: id === 'c1' ? 'Open Masculino' : 'Open Feminino', qualifiersPerGroup: 2, ...over } as OrganizerTournamentCategory;
}

function match(over: Partial<TournamentMatch>): TournamentMatch {
  return {
    id: 'm', tournamentId: 't1', categoryId: 'c1', round: 'Grupo A', team1Label: 'A', team2Label: 'B', score: null, winnerSide: 1,
    scheduledAt: null, court: null, status: 'completed', teamAId: 'a', teamBId: 'b', sets: [{ a: 21, b: 10 }], courtId: '', scheduleEndAt: null,
    dayKey: '', bestOf: 1, matchType: 'group', roundNumber: 1, matchNumber: 1, ...over,
  } as TournamentMatch;
}

/** Grupo A de 3 duplas, todos os jogos encerrados: a > b > c. */
function groupA(categoryId: string): TournamentMatch[] {
  return [
    match({ id: `${categoryId}-1`, categoryId, matchNumber: 1, teamAId: 'a', teamBId: 'b', team1Label: 'Ana/Bia', team2Label: 'Cah/Dud' }),
    match({ id: `${categoryId}-2`, categoryId, matchNumber: 2, teamAId: 'a', teamBId: 'c', team1Label: 'Ana/Bia', team2Label: 'Eva/Fer' }),
    match({ id: `${categoryId}-3`, categoryId, matchNumber: 3, teamAId: 'b', teamBId: 'c', team1Label: 'Cah/Dud', team2Label: 'Eva/Fer' }),
  ];
}

/** Stub do contexto compartilhado — a tela só lê signals/computeds daqui. */
class CtxStub {
  readonly loadingTournaments = signal(false);
  readonly loadingMatches = signal(false);
  readonly tournament = signal<OrganizerTournament | null>(null);
  readonly tournaments = computed(() => (this.tournament() ? [this.tournament()!] : []));
  readonly selectedTournamentId = signal<string | null>('t1');
  readonly selectedCategoryId = signal<string | null>(null);
  readonly matches = signal<TournamentMatch[]>([]);
  readonly categoryName = computed(() => this.tournament()?.categories.find((c) => c.id === this.selectedCategoryId())?.name ?? null);
  readonly matchesFiltered = computed(() => {
    const cid = this.selectedCategoryId();
    return cid ? this.matches().filter((m) => m.categoryId === cid) : this.matches();
  });
}

describe('GruposComponent · destaque de classificadas', () => {
  async function mount(categories: OrganizerTournamentCategory[], matches: TournamentMatch[], selectedCategoryId: string | null): Promise<HTMLElement> {
    const ctx = new CtxStub();
    ctx.tournament.set({ id: 't1', name: 'Copa Teste', categories } as OrganizerTournament);
    ctx.matches.set(matches);
    ctx.selectedCategoryId.set(selectedCategoryId);
    await TestBed.configureTestingModule({
      imports: [GruposComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: ChaveamentoContextService, useValue: ctx }],
    }).compileComponents();
    const fixture = TestBed.createComponent(GruposComponent);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  const classifiedCount = (el: Element): number => el.querySelectorAll('.og-grupos-row.classified').length;
  const note = (el: HTMLElement): string | null => el.querySelector('[data-testid="overall-note"]')?.textContent?.trim() ?? null;

  it('por grupo: as N primeiras de cada grupo seguem destacadas, sem aviso de campanha', async () => {
    const el = await mount([category('c1')], groupA('c1'), 'c1');
    expect(classifiedCount(el)).toBe(2);
    expect(el.querySelectorAll('.og-grupos-pos.top').length).toBe(2);
    expect(note(el)).toBeNull();
    expect(el.textContent).toContain('Fase de grupos');
    expect(el.textContent).not.toContain('melhores campanhas');
  });

  it('melhores campanhas (categoria): sem corte por grupo e com o total geral no lugar', async () => {
    const el = await mount([category('c1', { overallQualifiers: 16 })], groupA('c1'), 'c1');
    expect(classifiedCount(el)).toBe(0);
    expect(el.querySelectorAll('.og-grupos-pos.top').length).toBe(0);
    expect(note(el)).toContain('16 melhores campanhas · Oitavas');
    expect(el.querySelector('og-card')?.textContent).toContain('16 melhores campanhas · Oitavas');
  });

  it('melhores campanhas na chave publicada: ignora o número por grupo de compatibilidade', async () => {
    const el = await mount([category('c1', { bracketQualifiersPerGroup: 3, bracketOverallQualifiers: 8 })], groupA('c1'), 'c1');
    expect(classifiedCount(el)).toBe(0);
    expect(note(el)).toContain('8 melhores campanhas · Quartas');
  });

  it('chave publicada por grupo vence a categoria que virou "melhores campanhas" depois', async () => {
    const el = await mount([category('c1', { overallQualifiers: 16, bracketQualifiersPerGroup: 1, bracketOverallQualifiers: 0 })], groupA('c1'), 'c1');
    expect(classifiedCount(el)).toBe(1);
    expect(note(el)).toBeNull();
  });

  it('vagas extras: destaca só os diretos (Q − 1) e mostra o formato no kicker', async () => {
    const el = await mount([category('c1', { qualifiersPerGroup: 3, extraQualifiers: 4 })], groupA('c1'), 'c1');
    expect(classifiedCount(el)).toBe(2);
    expect(note(el)).toBeNull();
    expect(el.querySelector('og-card')?.textContent).toContain('2 por grupo + 4 melhores 3ºs');
  });

  it('todas as categorias: cada grupo segue o modo da própria categoria', async () => {
    const el = await mount([category('c1', { overallQualifiers: 16 }), category('c2')], [...groupA('c1'), ...groupA('c2')], null);
    const cards = [...el.querySelectorAll('og-card')];
    expect(cards.length).toBe(2);
    const overallCard = cards.find((c) => c.textContent?.includes('Open Masculino'))!;
    const perGroupCard = cards.find((c) => c.textContent?.includes('Open Feminino'))!;
    expect(classifiedCount(overallCard)).toBe(0);
    expect(overallCard.textContent).toContain('16 melhores campanhas · Oitavas');
    expect(classifiedCount(perGroupCard)).toBe(2);
    expect(perGroupCard.textContent).not.toContain('melhores campanhas');
    // O aviso do topo é da categoria selecionada; aqui não há uma só.
    expect(note(el)).toBeNull();
  });

  it('selo "Top N classificam" só no modo por grupo', async () => {
    const perGroup = await mount([category('c1')], groupA('c1'), 'c1');
    expect(perGroup.querySelector('[data-testid="qualifiers-badge"]')?.textContent).toContain('Top 2 classificam');
    TestBed.resetTestingModule();
    const overall = await mount([category('c1', { overallQualifiers: 16 })], groupA('c1'), 'c1');
    expect(overall.querySelector('[data-testid="qualifiers-badge"]')).toBeNull();
  });
});

describe('GruposComponent · filtro de confrontos', () => {
  async function mount(matches: TournamentMatch[]): Promise<{ el: HTMLElement; stable: () => Promise<void> }> {
    const ctx = new CtxStub();
    ctx.tournament.set({ id: 't1', name: 'Copa Teste', categories: [category('c1')] } as OrganizerTournament);
    ctx.matches.set(matches);
    ctx.selectedCategoryId.set('c1');
    await TestBed.configureTestingModule({
      imports: [GruposComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: ChaveamentoContextService, useValue: ctx }],
    }).compileComponents();
    const fixture = TestBed.createComponent(GruposComponent);
    await fixture.whenStable();
    return { el: fixture.nativeElement as HTMLElement, stable: () => fixture.whenStable() };
  }

  const at = new Date('2026-12-11T10:37:00Z');
  const matches = (): TournamentMatch[] =>
    groupA('c1').map((m, i) => ({ ...m, status: 'scheduled', score: null, sets: [], scheduledAt: i === 0 ? at : null, court: i === 0 ? 'Quadra 3' : null }) as TournamentMatch);

  const button = (el: HTMLElement, id: string): HTMLButtonElement => el.querySelector(`.og-grupos-filter [data-filter="${id}"]`)!;
  const cards = (el: HTMLElement): number => el.querySelectorAll('.og-grupos-match').length;

  it('mostra as contagens e filtra os cartões de confronto', async () => {
    const { el, stable } = await mount(matches());
    expect(button(el, 'all').textContent).toContain('Todos (3)');
    expect(button(el, 'scheduled').textContent).toContain('Agendados (1)');
    expect(button(el, 'pending').textContent).toContain('Sem horário (2)');
    expect(cards(el)).toBe(3);
    expect(el.querySelectorAll('.og-grupos-match.upcoming').length).toBe(1);

    button(el, 'scheduled').click();
    await stable();
    expect(cards(el)).toBe(1);
    expect(el.querySelector('.og-grupos-match')?.textContent).toContain('Quadra 3');
    expect(button(el, 'scheduled').getAttribute('aria-selected')).toBe('true');

    button(el, 'pending').click();
    await stable();
    expect(cards(el)).toBe(2);
    expect(el.querySelector('.og-grupos-match')?.textContent).toContain('Não jogado');
  });

  it('grupo sem confronto no filtro mostra o aviso de vazio', async () => {
    const { el, stable } = await mount(matches().map((m) => ({ ...m, scheduledAt: null })));
    button(el, 'scheduled').click();
    await stable();
    expect(cards(el)).toBe(0);
    expect(el.querySelector('.og-grupos-empty')?.textContent).toContain('Nenhum confronto agendado neste grupo ainda.');
  });
});
