import { provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { EscadaRodadaComponent } from './escada-rodada.component';
import { parseLadderGroup, parseLadderRound, type LadderGroup, type LadderRound } from './escada-rodada.model';
import { parseLadderSummary } from './escada.model';

interface RoundState {
  round: WritableSignal<LadderRound | null>;
  groups: WritableSignal<LadderGroup[]>;
}

function group(index: number, patch: Record<string, unknown> = {}): LadderGroup {
  const ids = [1, 2, 3, 4].map((n) => `g${index}p${n}`);
  return parseLadderGroup(`1_masculino_${index}`, {
    round: 1,
    divisionId: 'masculino',
    index,
    athleteIds: ids,
    athletes: ids.map((uid) => ({ uid, name: uid, category: 'A' })),
    responsibleId: ids[3],
    games: [{ sideA: [ids[0], ids[3]], sideB: [ids[1], ids[2]], sets: [] }],
    proposals: [],
    walkovers: [],
    resultStatus: 'none',
    status: 'open',
    ...patch,
  });
}

describe('EscadaRodadaComponent', () => {
  let fixture: ComponentFixture<EscadaRodadaComponent>;
  let host: HTMLElement;

  /** Sem id no ranking a carga não vai ao Firestore; o estado entra pelos signals. */
  async function show(groups: LadderGroup[]): Promise<void> {
    await fixture.whenStable();
    const state = fixture.componentInstance as unknown as RoundState;
    state.round.set(parseLadderRound('1', { round: 1, startDate: '2027-01-04', status: 'open' }));
    state.groups.set(groups);
    await fixture.whenStable();
  }

  const stat = (label: string) =>
    [...host.querySelectorAll<HTMLElement>('.og-rodada-stat')].find((el) => el.querySelector('dt')!.textContent === label)!;
  const filter = (label: string) =>
    [...host.querySelectorAll<HTMLButtonElement>('[role="tab"]')].find((el) => el.textContent!.includes(label))!;
  const cards = () => host.querySelectorAll('og-escada-grupo-card').length;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [EscadaRodadaComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(EscadaRodadaComponent);
    fixture.componentRef.setInput('ladder', parseLadderSummary('', { status: 'running', currentRound: 1, roundDurationDays: 21 }));
    fixture.componentRef.setInput('divisionId', 'masculino');
    host = fixture.nativeElement as HTMLElement;
  });

  it('destaca o que pede ação e deixa os zeros neutros', async () => {
    await show([group(1), group(2, { resultStatus: 'contested' })]);
    expect(stat('Sem data').textContent).toContain('1');
    expect(stat('Sem data').classList).toContain('todo');
    expect(stat('Contestados').classList).toContain('alert');
    expect(stat('Com W.O.').className.trim()).toBe('og-rodada-stat');
  });

  it('o filtro mostra a contagem e troca os cards', async () => {
    await show([group(1), group(2, { resultStatus: 'contested' })]);
    expect(filter('Todos').textContent).toContain('(2)');
    expect(cards()).toBe(2);
    filter('Contestados').click();
    await fixture.whenStable();
    expect(filter('Contestados').getAttribute('aria-selected')).toBe('true');
    expect(cards()).toBe(1);
    filter('W.O.').click();
    await fixture.whenStable();
    expect(host.textContent).toContain('Nenhum grupo neste filtro.');
  });

  it('divisão sem grupos não culpa o filtro', async () => {
    await show([]);
    expect(host.textContent).toContain('Esta divisão não tem grupos nesta rodada.');
  });

  it('mostra os prazos da rodada', async () => {
    await show([group(1)]);
    const dates = host.querySelector('.og-rodada-dates')!.textContent!;
    expect(dates).toContain('sex, 08/01/2027');
    expect(dates).toContain('dom, 10/01/2027');
  });
});
