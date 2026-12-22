import { provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { EscadaRodadaApi } from './escada-rodada.api';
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
  let api: jasmine.SpyObj<EscadaRodadaApi>;

  /** Sem id no ranking a carga não vai ao Firestore; o estado entra pelos signals. */
  async function show(groups: LadderGroup[], startDate = '2027-01-04'): Promise<void> {
    await fixture.whenStable();
    const state = fixture.componentInstance as unknown as RoundState;
    state.round.set(parseLadderRound('1', { round: 1, startDate, status: 'open' }));
    state.groups.set(groups);
    await fixture.whenStable();
  }

  const stat = (label: string) =>
    [...host.querySelectorAll<HTMLElement>('.og-rodada-stat')].find((el) => el.querySelector('dt')!.textContent === label)!;
  const filter = (label: string) =>
    [...host.querySelectorAll<HTMLButtonElement>('[role="tab"]')].find((el) => el.textContent!.includes(label))!;
  const cards = () => host.querySelectorAll('og-escada-grupo-card').length;

  beforeEach(async () => {
    api = jasmine.createSpyObj<EscadaRodadaApi>('EscadaRodadaApi', ['remindScheduler']);
    await TestBed.configureTestingModule({
      imports: [EscadaRodadaComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: EscadaRodadaApi, useValue: api }],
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

  describe('cobrar data', () => {
    // Segunda distante: o prazo para propor não vence com o passar do tempo.
    const FUTURE_MONDAY = '2099-01-05';
    const remindButtons = () => [...host.querySelectorAll<HTMLButtonElement>('og-escada-grupo-card button')];
    const settle = async () => {
      await new Promise((resolve) => setTimeout(resolve));
      await fixture.whenStable();
    };

    it('avisa quem marca o jogo do grupo clicado e trava a nova cobrança', async () => {
      api.remindScheduler.and.resolveTo({ remindedAtMs: Date.now() });
      await show([group(1), group(2)], FUTURE_MONDAY);
      expect(remindButtons().length).toBe(2);
      remindButtons()[1]!.click();
      await settle();
      expect(api.remindScheduler).toHaveBeenCalledOnceWith('', '1_masculino_2');
      expect(host.querySelector('[role="status"]')!.textContent).toContain('Lembrete enviado para g2p4');
      expect(remindButtons().length).toBe(1);
    });

    it('mostra a recusa do servidor e mantém o botão', async () => {
      api.remindScheduler.and.callFake(() =>
        Promise.reject({ code: 'functions/failed-precondition', message: 'Este grupo já tem data proposta. Atualize a tela.' }),
      );
      await show([group(1)], FUTURE_MONDAY);
      remindButtons()[0]!.click();
      await settle();
      expect(host.querySelector('[role="alert"]')!.textContent).toContain('já tem data proposta');
      expect(remindButtons()[0]!.disabled).toBeFalse();
    });

    it('com o prazo vencido não há o que cobrar', async () => {
      await show([group(1)], '2020-01-06');
      expect(remindButtons().length).toBe(0);
    });
  });
});
