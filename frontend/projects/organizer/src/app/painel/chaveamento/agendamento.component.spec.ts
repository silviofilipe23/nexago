import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideZonelessChangeDetection, signal, type WritableSignal } from '@angular/core';
import { provideRouter } from '@angular/router';
import { AgendamentoComponent } from './agendamento.component';
import { ChaveamentoContextService } from './chaveamento-context.service';
import type { TournamentMatch } from '../data/matches-repository';
import { EMPTY_TOURNAMENT_COLLECTED } from '../data/tournament-collected';
import type { OrganizerTournament } from '../data/tournament.model';
import type { BracketFace } from './bracket-faces';
import { TeamFacesService } from './team-faces.service';

const DAY = '2026-10-24';

function tournamentFixture(overrides: Partial<OrganizerTournament> = {}): OrganizerTournament {
  return {
    id: 't1',
    name: 'Copa Teste',
    managerId: 'u1',
    sportLabel: 'Beach Tennis',
    sportId: 'beachTennis',
    coverUrl: null,
    status: 'andamento',
    visibility: 'publicListing',
    paymentMode: 'appPixCard',
    collected: EMPTY_TOURNAMENT_COLLECTED,
    startAt: new Date(`${DAY}T09:00:00-03:00`),
    endAt: new Date(`${DAY}T22:00:00-03:00`),
    city: null,
    location: null,
    qualifyLinks: [],
    categories: [
      {
        id: 'femB',
        name: 'Feminino B',
        gender: 'female',
        maxTeams: null,
        entryFee: 0,
        teamSize: null,
        bracketFormat: null,
        teamsPerGroup: 3,
        qualifiersPerGroup: 2,
        kocTeamsPerCourt: 4,
        kocRoundsPerBracket: 1,
        kocQualifiersPerRound: 2,
        kocPhases: null,
        kocMaxTeamsPerRound: 5,
        kocRoundDurationSec: 900,
        bestOf: null,
        uniformType: null,
        uniformNumberOnShirt: false,
        uniformNameOnShirt: false,
        uniformSizeOptionsTop: [],
        uniformSizeOptionsShorts: [],
      },
    ],
    capacity: null,
    waitlistEnabled: true,
    leagueId: null,
    courts: [
      { id: 'Q1', name: 'Quadra 1', order: 1 },
      { id: 'Q2', name: 'Quadra 2', order: 2 },
    ],
    courtsCount: 2,
    matchOps: { dayStart: '08:00', dayEnd: '10:00', defaultMatchDurationMin: 30, minRestBetweenMatchesMin: 30, dynamicRescheduleEnabled: false },
    bigScreen: null,
    uniformRequired: false,
    uniformNumberOnShirt: false,
    uniformNameOnShirt: false,
    sponsors: [],
    myRole: null,
    ...overrides,
  };
}

function matchFixture(overrides: Partial<TournamentMatch> = {}): TournamentMatch {
  return {
    id: 'm1',
    tournamentId: 't1',
    categoryId: 'femB',
    round: 'Grupo A',
    team1Label: 'Ana/Bia',
    team2Label: 'Cah/Dud',
    score: null,
    winnerSide: null,
    scheduledAt: null,
    court: null,
    status: 'scheduled',
    teamAId: 'a',
    teamBId: 'b',
    sets: [],
    courtId: '',
    dayKey: '',
    scheduleEndAt: null,
    bestOf: 3,
    matchType: 'group',
    roundNumber: 1,
    matchNumber: 1,
    winnerAdvanceMatchNumber: null,
    winnerAdvanceSlot: null,
    loserAdvanceMatchNumber: null,
    teamADescription: null,
    teamBDescription: null,
    ...overrides,
  } as TournamentMatch;
}

/** Stub do contexto compartilhado — a tela só lê signals/computeds daqui. */
class CtxStub {
  readonly loadingTournaments = signal(false);
  readonly loadingMatches = signal(false);
  readonly tournaments = signal([tournamentFixture()]);
  readonly tournament = signal<OrganizerTournament | null>(tournamentFixture());
  readonly selectedCategoryId = signal<string | null>('femB');
  readonly categoryName = signal<string | null>('Feminino B');
  // A tela só monta a grade quando há chave gerada.
  readonly matches = signal<TournamentMatch[]>([matchFixture()]);
  readonly matchesFiltered = signal<TournamentMatch[]>([matchFixture()]);
  reloadMatches = jasmine.createSpy('reloadMatches').and.resolveTo(undefined);
  readonly stopWatching = jasmine.createSpy('stopWatching');
  watchMatchesLive = jasmine.createSpy('watchMatchesLive').and.returnValue(this.stopWatching);
}

/** Elencos sem Firestore: o serviço real busca `teams`/`public_profiles` de verdade. */
class TeamFacesStub {
  readonly facesByTeam = signal<ReadonlyMap<string, BracketFace[]>>(new Map());
  ensure = jasmine.createSpy('ensure');
}

describe('AgendamentoComponent — painel de auto-agendamento', () => {
  let fixture: ComponentFixture<AgendamentoComponent>;
  let ctx: CtxStub;

  function host(): HTMLElement {
    return fixture.nativeElement as HTMLElement;
  }

  function texts(selector: string): string[] {
    return Array.from(host().querySelectorAll(selector)).map((el) => (el.textContent ?? '').trim());
  }

  function clickButton(label: string): void {
    const btn = Array.from(host().querySelectorAll<HTMLButtonElement>('button')).find((b) => (b.textContent ?? '').trim() === label);
    if (!btn) throw new Error(`Botão "${label}" não está na tela`);
    btn.click();
    fixture.detectChanges();
  }

  /** Largura que decide entre coluna lateral e sheet. O componente lê do
   *  `matchMedia`, mas a janela do Karma é estreita: sem fixar isto a suíte
   *  inteira cairia no modo sheet e mediria outra tela. */
  function setNarrow(value: boolean): void {
    (fixture.componentInstance as unknown as { narrow: WritableSignal<boolean> }).narrow.set(value);
    fixture.detectChanges();
  }

  beforeEach(async () => {
    ctx = new CtxStub();
    await TestBed.configureTestingModule({
      imports: [AgendamentoComponent],
      // O `og-page-header` da tela carrega o sino, que é um `routerLink` — sem router o
      // TestBed não consegue nem instanciar a diretiva.
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: ChaveamentoContextService, useValue: ctx },
      ],
    })
      .overrideComponent(AgendamentoComponent, { set: { providers: [{ provide: TeamFacesService, useClass: TeamFacesStub }] } })
      .compileComponents();
    fixture = TestBed.createComponent(AgendamentoComponent);
    setNarrow(false);
    fixture.detectChanges();
  });

  describe('chips de dia', () => {
    it('mostra o dia estático em torneio de um dia', () => {
      expect(host().querySelector('.og-agenda-day-static')?.textContent?.trim()).toBe('24/10');
      expect(host().querySelectorAll('.og-filter-bar .og-chip').length).toBe(0);
    });

    it('mostra um chip por dia em torneio multi-dia', () => {
      const multi = tournamentFixture({
        startAt: new Date('2026-09-18T03:00:00.000Z'),
        endAt: new Date('2026-09-20T03:00:00.000Z'),
      });
      ctx.tournament.set(multi);
      ctx.tournaments.set([multi]);
      fixture.detectChanges();

      expect(texts('.og-filter-bar .og-chip')).toEqual(['18/09', '19/09', '20/09']);
      expect(host().querySelector('.og-agenda-day-static')).toBeNull();
    });
  });

  function openPanel(): void {
    // A prévia dispara uma callable real (rejeita sem backend) — o painel abre
    // do mesmo jeito, que é o que este teste verifica.
    (fixture.componentInstance as unknown as { openAuto(): void }).openAuto();
    fixture.detectChanges();
  }

  function dynamicRescheduleCheckbox(): HTMLInputElement {
    const label = Array.from(host().querySelectorAll<HTMLLabelElement>('.og-auto-check')).find((l) =>
      (l.textContent ?? '').includes('Reagendamento dinâmico'),
    );
    if (!label) throw new Error('Checkbox de reagendamento dinâmico não está na tela');
    return label.querySelector('input')!;
  }

  it('mostra a fila até abrir o painel', () => {
    expect(host().textContent).toContain('Fila de partidas');
    expect(host().textContent).not.toContain('Gerar grade do dia');
  });

  it('abre o painel com os controles do app', () => {
    openPanel();
    const text = host().textContent ?? '';
    expect(text).toContain('Gerar grade do dia');
    expect(text).toContain('Começar a partir das');
    expect(text).toContain('Quadras');
    expect(text).toContain('Evitar conflito de atletas');
    expect(text).toContain('Respeitar dependências da chave');
    expect(text).toContain('Reagendamento dinâmico');
  });

  it('reagendamento dinâmico começa desligado quando o torneio não tem a flag', () => {
    openPanel();
    expect(dynamicRescheduleCheckbox().checked).toBeFalse();
  });

  it('reflete um torneio que já entra com reagendamento dinâmico ligado', () => {
    // Id diferente = troca de torneio de verdade pro componente, que é o gatilho
    // que resemeia a config persistida (ver comentário no `effect` do componente).
    ctx.tournament.set(
      tournamentFixture({
        id: 't2',
        matchOps: { dayStart: '08:00', dayEnd: '10:00', defaultMatchDurationMin: 30, minRestBetweenMatchesMin: 30, dynamicRescheduleEnabled: true },
      }),
    );
    fixture.detectChanges();
    openPanel();
    expect(dynamicRescheduleCheckbox().checked).toBeTrue();
  });

  it('marca o checkbox na hora e trava enquanto salva', () => {
    openPanel();
    const box = dynamicRescheduleCheckbox();
    expect(box.checked).toBeFalse();

    box.click();
    fixture.detectChanges();

    expect(box.checked).toBeTrue();
    expect(box.disabled).toBeTrue();
  });

  it('oferece os horários de início de 30 em 30 dentro da jornada', () => {
    openPanel();
    const chips = texts('.og-auto-field .og-chip').filter((t) => /^\d{2}:\d{2}$/.test(t));
    expect(chips).toEqual(['08:00', '08:30', '09:00', '09:30']);
  });

  it('lista as quadras do torneio, todas marcadas por padrão', () => {
    openPanel();
    const boxes = Array.from(host().querySelectorAll<HTMLInputElement>('.og-auto-checks input'));
    expect(boxes.length).toBe(2);
    expect(boxes.every((b) => b.checked)).toBeTrue();
  });

  it('desmarcar quadra desliga a coluna na grade', () => {
    openPanel();
    const first = host().querySelector<HTMLInputElement>('.og-auto-checks input')!;
    first.click();
    fixture.detectChanges();

    expect(first.checked).toBeFalse();
    expect(host().querySelectorAll('.og-agenda-column.off').length).toBe(1);
    expect(host().querySelectorAll('.og-agenda-col-label.off').length).toBe(1);
    expect(host().textContent).not.toContain('Selecione ao menos uma quadra.');
  });

  it('avisa e trava o Aplicar quando nenhuma quadra sobra', () => {
    openPanel();
    for (const box of Array.from(host().querySelectorAll<HTMLInputElement>('.og-auto-checks input'))) box.click();
    fixture.detectChanges();

    expect(host().textContent).toContain('Selecione ao menos uma quadra.');
    const apply = Array.from(host().querySelectorAll<HTMLButtonElement>('.og-auto-actions button')).find(
      (b) => (b.textContent ?? '').trim() === 'Aplicar',
    )!;
    expect(apply.disabled).toBeTrue();
  });

  it('oferece alternar entre categoria e torneio inteiro', () => {
    openPanel();
    expect(texts('.og-auto-field .og-chip')).toContain('Só Feminino B');
    expect(texts('.og-auto-field .og-chip')).toContain('Torneio inteiro');
  });

  it('trava o agendamento manual enquanto o painel está aberto', () => {
    openPanel();
    const slots = Array.from(host().querySelectorAll<HTMLButtonElement>('.og-agenda-slot'));
    expect(slots.length).toBeGreaterThan(0);
    expect(slots.every((s) => s.disabled)).toBeTrue();
  });

  it('Cancelar volta pra fila', () => {
    openPanel();
    const cancel = Array.from(host().querySelectorAll<HTMLButtonElement>('.og-auto-actions button')).find(
      (b) => (b.textContent ?? '').trim() === 'Cancelar',
    )!;
    cancel.click();
    fixture.detectChanges();

    expect(host().textContent).toContain('Fila de partidas');
    expect(host().textContent).not.toContain('Gerar grade do dia');
  });

  /** Simula uma resposta COMPLETA do servidor sem passar pela callable: slots
   *  preenchidos e o loading desligado, senão o Aplicar fica travado pelo
   *  spinner e o teste não mede o que quer medir. */
  function setSlots(slots: Array<{ matchId: string; courtId: string; start: string; end: string }>): void {
    const cmp = fixture.componentInstance as unknown as {
      autoSlotsSignal: WritableSignal<unknown[]>;
      autoLoading: WritableSignal<boolean>;
    };
    cmp.autoSlotsSignal.set(slots);
    cmp.autoLoading.set(false);
    fixture.detectChanges();
  }

  const slotOn = (courtId: string) => ({
    matchId: 'm1',
    courtId,
    start: `${DAY}T08:00:00-03:00`,
    end: `${DAY}T08:30:00-03:00`,
  });

  it('denuncia e bloqueia Aplicar quando o servidor devolve quadra desmarcada', () => {
    openPanel();
    host().querySelector<HTMLInputElement>('.og-auto-checks input')!.click(); // desmarca Q1
    fixture.detectChanges();

    // Servidor antigo ignora courtIds e agenda na Q1 mesmo assim.
    setSlots([slotOn('Q1')]);

    expect(host().textContent).toContain('O servidor ignorou a seleção de quadras');
    const apply = Array.from(host().querySelectorAll<HTMLButtonElement>('.og-auto-actions button')).find(
      (b) => (b.textContent ?? '').trim() === 'Aplicar',
    )!;
    expect(apply.disabled).toBeTrue();
  });

  it('não denuncia nada quando o servidor respeita a seleção', () => {
    openPanel();
    host().querySelector<HTMLInputElement>('.og-auto-checks input')!.click(); // desmarca Q1
    fixture.detectChanges();

    setSlots([slotOn('Q2')]);

    expect(host().textContent).not.toContain('O servidor ignorou a seleção de quadras');
    const apply = Array.from(host().querySelectorAll<HTMLButtonElement>('.og-auto-actions button')).find(
      (b) => (b.textContent ?? '').trim() === 'Aplicar',
    )!;
    expect(apply.disabled).toBeFalse();
  });

  it('no desktop o painel é coluna: sem backdrop, sem fechar, e Esc não desfaz nada', () => {
    openPanel();
    expect(host().querySelector('.og-auto-backdrop')).toBeNull();
    expect(host().querySelector('.og-auto-close')).toBeNull();
    expect(host().querySelector('.og-auto-panel.sheet')).toBeNull();

    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
    fixture.detectChanges();

    expect(host().textContent).toContain('Gerar grade do dia');
  });

  describe('no estreito (celular e tablet retrato)', () => {
    beforeEach(() => setNarrow(true));

    it('abre como sheet sobre a grade, com backdrop e botão de fechar', () => {
      openPanel();

      expect(host().querySelector('.og-auto-panel.sheet')).not.toBeNull();
      expect(host().querySelector('.og-auto-backdrop')).not.toBeNull();
      expect(host().querySelector('.og-auto-close')).not.toBeNull();
      // O Cancelar do rodapé dá lugar ao "Ver na grade" — quem cancela é o ×.
      expect(texts('.og-auto-actions button')).toEqual(['Ver na grade', 'Recalcular', 'Aplicar']);
    });

    it('"Ver na grade" recolhe pra barra fina sem perder a configuração', () => {
      openPanel();
      host().querySelector<HTMLInputElement>('.og-auto-checks input')!.click(); // desmarca Q1
      fixture.detectChanges();

      clickButton('Ver na grade');

      expect(host().querySelector('.og-auto-minibar')).not.toBeNull();
      expect(host().querySelector('.og-auto-panel')).toBeNull();
      expect(host().querySelector('.og-auto-backdrop')).toBeNull();
      // A grade continua sob o comando do painel: a quadra desmarcada segue apagada
      // e o agendamento manual, travado.
      expect(host().querySelectorAll('.og-agenda-column.off').length).toBe(1);
      expect(Array.from(host().querySelectorAll<HTMLButtonElement>('.og-agenda-slot')).every((s) => s.disabled)).toBeTrue();
      expect(host().textContent).not.toContain('Fila de partidas');
    });

    it('Ajustar traz o sheet de volta com a quadra ainda desmarcada', () => {
      openPanel();
      host().querySelector<HTMLInputElement>('.og-auto-checks input')!.click();
      fixture.detectChanges();
      clickButton('Ver na grade');

      clickButton('Ajustar');

      expect(host().querySelector('.og-auto-panel.sheet')).not.toBeNull();
      expect(host().querySelector('.og-auto-minibar')).toBeNull();
      expect(host().querySelector<HTMLInputElement>('.og-auto-checks input')!.checked).toBeFalse();
    });

    it('reabrir depois de ter recolhido volta expandido', () => {
      openPanel();
      clickButton('Ver na grade');
      (fixture.componentInstance as unknown as { closeAuto(): void }).closeAuto();
      fixture.detectChanges();

      openPanel();

      expect(host().querySelector('.og-auto-panel.sheet')).not.toBeNull();
      expect(host().querySelector('.og-auto-minibar')).toBeNull();
    });

    it('Esc fecha o sheet e devolve a fila', () => {
      openPanel();

      document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
      fixture.detectChanges();

      expect(host().textContent).toContain('Fila de partidas');
      expect(host().textContent).not.toContain('Gerar grade do dia');
    });

    it('voltar pro desktop com o sheet recolhido devolve a coluna lateral', () => {
      openPanel();
      clickButton('Ver na grade');

      // Girar o tablet pra paisagem no meio da configuração não pode deixar o
      // painel escondido atrás de uma barra que só existe no estreito.
      setNarrow(false);

      expect(host().querySelector('.og-auto-minibar')).toBeNull();
      expect(host().textContent).toContain('Gerar grade do dia');
    });
  });

  it('mostra na grade o que já está agendado em outra categoria, apagado', () => {
    const foreign = matchFixture({
      id: 'm9',
      categoryId: 'mascA',
      courtId: 'Q1',
      scheduledAt: new Date(`${DAY}T08:00:00-03:00`),
      scheduleEndAt: new Date(`${DAY}T08:30:00-03:00`),
    });
    ctx.matches.set([matchFixture(), foreign]);
    ctx.matchesFiltered.set([matchFixture()]);
    fixture.detectChanges();

    // Fora da categoria o jogo apaga, mas não some: a quadra está ocupada de verdade.
    expect(host().querySelectorAll('.og-agenda-block.foreign').length).toBe(1);

    openPanel();
    expect(host().querySelectorAll('.og-agenda-block.foreign').length).toBe(1);
  });

  it('põe cada equipe numa linha própria do card da grade, com o nome inteiro', () => {
    const scheduled = matchFixture({
      team1Label: 'Ricardo Montenegro / Felipe Albuquerque',
      team2Label: 'Gustavo Henrique / João Pedro Carvalho',
      courtId: 'Q1',
      scheduledAt: new Date(`${DAY}T08:00:00-03:00`),
      scheduleEndAt: new Date(`${DAY}T08:30:00-03:00`),
    });
    ctx.matches.set([scheduled]);
    ctx.matchesFiltered.set([scheduled]);
    fixture.detectChanges();

    const lines = Array.from(host().querySelectorAll('.og-agenda-block .partida .equipe .nome')).map((el) =>
      (el.textContent ?? '').replace(/\s+/g, ' ').trim(),
    );
    expect(lines).toEqual(['Ricardo Montenegro / Felipe Albuquerque', 'Gustavo Henrique / João Pedro Carvalho']);
  });

  describe('equipes, filtros e partida selecionada', () => {
    const at = (hhmm: string) => new Date(`${DAY}T${hhmm}:00-03:00`);

    function faces(): TeamFacesStub {
      return fixture.debugElement.injector.get(TeamFacesService) as unknown as TeamFacesStub;
    }

    function twoCategories(): OrganizerTournament {
      const base = tournamentFixture().categories[0]!;
      return tournamentFixture({ categories: [base, { ...base, id: 'mascA', name: 'Masculino A' }] });
    }

    function pickCategory(name: string): void {
      const chip = Array.from(host().querySelectorAll<HTMLButtonElement>('og-agenda-filter-bar .chips .og-chip')).find((b) =>
        (b.textContent ?? '').trim().startsWith(name),
      );
      if (!chip) throw new Error(`Categoria "${name}" não está na barra de filtros`);
      chip.click();
      fixture.detectChanges();
    }

    function queueNames(): string[] {
      return texts('.og-agenda-fila-item .partida .nome');
    }

    it('pede os elencos das equipes das partidas', () => {
      expect(faces().ensure).toHaveBeenCalledWith(['a', 'b']);
    });

    it('mostra a foto do atleta no card da grade quando o elenco chega', () => {
      const scheduled = matchFixture({ courtId: 'Q1', scheduledAt: at('08:00'), scheduleEndAt: at('08:30') });
      ctx.matches.set([scheduled]);
      faces().facesByTeam.set(new Map([['a', [{ uid: 'u1', name: 'Ana Souza', initials: 'AS', photoUrl: 'https://exemplo.test/ana.jpg' }]]]));
      fixture.detectChanges();

      const photos = Array.from(host().querySelectorAll<HTMLImageElement>('.og-agenda-block og-avatar img')).map((img) => img.src);
      expect(photos).toEqual(['https://exemplo.test/ana.jpg']);
      // O lado sem elenco hidratado cai nas iniciais do rótulo, uma por atleta.
      expect(host().querySelectorAll('.og-agenda-block og-avatar').length).toBe(3);
    });

    it('lado ainda não decidido não ganha rosto inventado', () => {
      ctx.matches.set([matchFixture({ teamBId: '', team2Label: 'Vencedor do jogo 3' })]);
      fixture.detectChanges();

      const pending = host().querySelector('.og-agenda-fila-item og-agenda-team.pending')!;
      expect(pending.querySelector('og-avatar')).toBeNull();
      expect(pending.querySelector('.slot')).not.toBeNull();
    });

    it('na rota de categoria não oferece troca de categoria', () => {
      ctx.tournament.set(twoCategories());
      fixture.detectChanges();
      expect(host().querySelector('og-agenda-filter-bar .chips')).toBeNull();
    });

    describe('agendamento do torneio inteiro (rota sem categoria)', () => {
      beforeEach(() => {
        ctx.selectedCategoryId.set(null);
        ctx.tournament.set(twoCategories());
        ctx.matches.set([
          matchFixture(),
          matchFixture({ id: 'm2', matchNumber: 2, categoryId: 'mascA', round: 'Quartas', teamAId: 'c', teamBId: 'd', team1Label: 'João/Leo', team2Label: 'Rui/Tom' }),
        ]);
        fixture.detectChanges();
      });

      it('oferece um chip por categoria com o que falta agendar', () => {
        expect(texts('og-agenda-filter-bar .chips .og-chip').map((t) => t.replace(/\s+/g, ' '))).toEqual([
          'Todas',
          'Feminino B 1',
          'Masculino A 1',
        ]);
      });

      it('escolher a categoria recorta a fila e etiqueta o card', () => {
        expect(queueNames()).toEqual(['Ana/Bia', 'Cah/Dud', 'João/Leo', 'Rui/Tom']);
        expect(texts('.og-agenda-fila-item .cat')).toEqual(['Feminino B ·', 'Masculino A ·']);

        pickCategory('Masculino A');
        expect(queueNames()).toEqual(['João/Leo', 'Rui/Tom']);
      });

      it('busca sem acento acha a equipe', () => {
        const input = host().querySelector<HTMLInputElement>('og-agenda-filter-bar input[type="search"]')!;
        input.value = 'joao';
        input.dispatchEvent(new Event('input'));
        fixture.detectChanges();

        expect(queueNames()).toEqual(['João/Leo', 'Rui/Tom']);
        expect(host().textContent).toContain('0 de 1 partidas com horário');
      });

      it('filtra por fase e limpa tudo de uma vez', () => {
        const select = host().querySelector<HTMLSelectElement>('og-agenda-filter-bar select')!;
        select.value = 'Quartas';
        select.dispatchEvent(new Event('change'));
        fixture.detectChanges();
        expect(queueNames()).toEqual(['João/Leo', 'Rui/Tom']);

        clickButton('Limpar filtros');
        expect(queueNames().length).toBe(4);
      });

      it('auto-agendar parte da categoria filtrada na tela', () => {
        pickCategory('Masculino A');
        openPanel();
        expect(texts('.og-auto-panel .og-chip')).toContain('Só Masculino A');
      });
    });

    it('"Só com as equipes definidas" tira da fila o jogo que ainda espera adversário', () => {
      ctx.matches.set([matchFixture(), matchFixture({ id: 'm2', matchNumber: 2, teamBId: '', team2Label: 'Vencedor do jogo 1' })]);
      fixture.detectChanges();
      expect(host().querySelectorAll('.og-agenda-fila-item').length).toBe(2);

      host().querySelector<HTMLInputElement>('.og-agenda-ready input')!.click();
      fixture.detectChanges();
      expect(host().querySelectorAll('.og-agenda-fila-item').length).toBe(1);
    });

    it('partida selecionada mostra onde a mesma equipe já joga e acende o bloco na grade', () => {
      const other = matchFixture({
        id: 'm2',
        matchNumber: 2,
        teamAId: 'a',
        teamBId: 'z',
        team2Label: 'Zeca/Zico',
        courtId: 'Q2',
        court: 'Quadra 2',
        dayKey: DAY,
        scheduledAt: at('09:00'),
        scheduleEndAt: at('09:30'),
      });
      ctx.matches.set([matchFixture(), other]);
      fixture.detectChanges();

      host().querySelector<HTMLButtonElement>('.og-agenda-fila-item')!.click();
      fixture.detectChanges();

      const detail = host().querySelector('og-agenda-match-detail')!;
      expect(detail.textContent).toContain('Sem horário');
      expect(texts('og-agenda-match-detail .rel-quando')).toEqual(['24/10 · 09:00 · Quadra 2']);
      expect(texts('og-agenda-match-detail .rel-meta')[0]).toContain('Ana/Bia');
      expect(host().querySelectorAll('.og-agenda-block.related').length).toBe(1);
    });

    it('o horário é a primeira linha do card, colado onde a partida começa na grade', () => {
      ctx.matches.set([matchFixture({ courtId: 'Q1', dayKey: DAY, scheduledAt: at('08:30'), scheduleEndAt: at('09:00') })]);
      fixture.detectChanges();

      const block = host().querySelector<HTMLElement>('.og-agenda-block')!;
      expect(block.firstElementChild!.className).toContain('hora');
      expect(block.firstElementChild!.textContent!.trim()).toBe('08:30–09:00');
      // Jornada abre 08:00: 08:30 é a segunda linha de 30min do eixo.
      const rows = host().querySelectorAll<HTMLElement>('.og-agenda-hour-row');
      expect(Math.abs(parseFloat(block.style.top) - parseFloat(rows[1]!.style.top))).toBeLessThanOrEqual(1);
      expect(texts('.og-agenda-half-label')).toContain('08:30');
    });

    describe('partida iniciada sem horário agendado', () => {
      const started = (overrides: Partial<TournamentMatch> = {}) =>
        matchFixture({ courtId: 'Q2', court: 'Quadra 2', status: 'in_progress', matchStartedAt: at('08:37'), ...overrides });

      it('aparece na grade na quadra e na hora em que começou, marcada ao vivo, e sai da fila', () => {
        ctx.matches.set([started()]);
        fixture.detectChanges();

        const block = host().querySelector<HTMLElement>('.og-agenda-block')!;
        expect(block).not.toBeNull();
        expect(block.classList).toContain('ao-vivo');
        expect(block.querySelector('.hora')!.textContent!.replace(/\s+/g, ' ').trim()).toBe('desde 08:37 ao vivo');
        expect(host().querySelectorAll('.og-agenda-column')[1]!.contains(block)).toBeTrue();
        expect(host().querySelectorAll('.og-agenda-fila-item').length).toBe(0);
      });

      it('continua na grade depois de encerrada, pelo tempo que durou', () => {
        ctx.matches.set([started({ status: 'completed', score: '21-15', matchEndedAt: at('09:25') })]);
        fixture.detectChanges();

        const block = host().querySelector<HTMLElement>('.og-agenda-block.confirmada')!;
        expect(block.querySelector('.hora')!.textContent!.trim()).toBe('08:37–09:25');
      });

      it('sem quadra não tem coluna: fica na fila avisando que está ao vivo', () => {
        ctx.matches.set([started({ courtId: '', court: null })]);
        fixture.detectChanges();

        expect(host().querySelectorAll('.og-agenda-block').length).toBe(0);
        expect(host().querySelector('.og-agenda-fila-item .meta .vivo')!.textContent).toContain('ao vivo, sem quadra');
      });

      it('com placar parcial da mesa continua ao vivo — placar não é sinal de encerrada', () => {
        ctx.matches.set([started({ score: '11-9' })]);
        fixture.detectChanges();

        const block = host().querySelector<HTMLElement>('.og-agenda-block')!;
        expect(block.classList).toContain('ao-vivo');
        expect(block.classList).not.toContain('confirmada');
        expect(block.querySelector('.meta')!.textContent).toContain('11-9');
      });

      it('sem quadra e com placar parcial segue na fila como ao vivo, com as quadras pra escolher', () => {
        ctx.matches.set([started({ courtId: '', court: null, score: '11-9' })]);
        fixture.detectChanges();

        const item = host().querySelector<HTMLButtonElement>('.og-agenda-fila-item')!;
        expect(item.querySelector('.meta .vivo')).not.toBeNull();
        item.click();
        fixture.detectChanges();
        expect(texts('og-agenda-match-detail .quadras .og-chip')).toEqual(['Quadra 1', 'Quadra 2']);
      });

      it('partida AGENDADA em andamento também fica vermelha, na hora em que começou de fato', () => {
        ctx.matches.set([
          started({ courtId: 'Q1', court: 'Quadra 1', dayKey: DAY, scheduledAt: at('08:00'), scheduleEndAt: at('08:30'), score: '6-4' }),
        ]);
        fixture.detectChanges();

        const block = host().querySelector<HTMLElement>('.og-agenda-block')!;
        expect(block.classList).toContain('ao-vivo');
        expect(block.querySelector('.hora')!.textContent!.replace(/\s+/g, ' ').trim()).toBe('desde 08:37 ao vivo');
        expect(block.querySelector('.meta')!.textContent).toContain('previsto 08:00');
      });

      it('jogo curto mostra o fim real e não passa do início do próximo na mesma quadra', () => {
        const sec = (hms: string) => new Date(`${DAY}T${hms}-03:00`);
        ctx.matches.set([
          started({ id: 'a', status: 'completed', score: '21-9', matchStartedAt: sec('08:51:09'), matchEndedAt: sec('09:02:37') }),
          started({ id: 'b', matchNumber: 2, matchStartedAt: sec('09:04:54') }),
        ]);
        fixture.detectChanges();

        const [first, second] = Array.from(host().querySelectorAll<HTMLElement>('.og-agenda-block'));
        expect(first!.querySelector('.hora')!.textContent!.trim()).toBe('08:51–09:02');
        expect(second!.querySelector('.hora')!.textContent!.replace(/\s+/g, ' ').trim()).toBe('desde 09:04 ao vivo');
        // Sem altura mínima: o card termina onde a partida terminou, antes do card seguinte.
        const bottom = parseFloat(first!.style.top) + parseFloat(first!.style.height);
        expect(bottom).toBeLessThanOrEqual(parseFloat(second!.style.top));
      });

      it('a altura do card é a duração real e toda partida curta cabe com o card inteiro', async () => {
        const sec = (hms: string) => new Date(`${DAY}T${hms}-03:00`);
        const slotHeights = () => Array.from(host().querySelectorAll<HTMLElement>('.og-agenda-column')[0]!.querySelectorAll<HTMLElement>('.og-agenda-slot')).map((s) => parseFloat(s.style.height));
        ctx.matches.set([matchFixture({ courtId: 'Q1', dayKey: DAY, scheduledAt: at('08:00'), scheduleEndAt: at('08:30') })]);
        fixture.detectChanges();
        await fixture.whenStable();
        expect(slotHeights()).toEqual([112, 112, 112, 112]);

        ctx.matches.set([
          started({ id: 'segundos', matchNumber: 4, status: 'completed', score: 'W.O.', matchStartedAt: sec('08:34:00'), matchEndedAt: sec('08:34:20') }),
          started({ id: 'relampago', status: 'completed', score: '21-2', matchStartedAt: sec('08:40:10'), matchEndedAt: sec('08:43:40') }),
          started({ id: 'curta', matchNumber: 2, status: 'completed', score: '21-9', matchStartedAt: sec('08:51:09'), matchEndedAt: sec('09:02:37') }),
          started({ id: 'longa', matchNumber: 3, status: 'completed', score: '21-19', matchStartedAt: sec('09:04:54'), matchEndedAt: sec('09:34:10') }),
        ]);
        fixture.detectChanges();
        await fixture.whenStable();

        // 08:00 não tem partida curta: segue na base. Os slots das curtas ampliam.
        const [h0, h1, h2] = slotHeights();
        expect(h0).toBe(112);
        expect(h1).toBeGreaterThan(112);
        expect(h2).toBeGreaterThan(112);
        const [segundos, relampago, curta, longa] = Array.from(host().querySelectorAll<HTMLElement>('.og-agenda-block'));
        // 20 segundos, 3,5 e 11 minutos: todos com a altura que o conteúdo do card pede — o card
        // inteiro, sem versão compacta e sem cortar. 29 minutos já cabem na escala base.
        for (const card of [segundos, relampago, curta, longa]) {
          expect(card!.querySelector('.meta')!.getBoundingClientRect().height).toBeGreaterThan(0);
          expect(card!.scrollHeight).withContext(card!.querySelector('.hora')!.textContent!).toBeLessThanOrEqual(card!.clientHeight);
          expect(card!.style.minHeight).toBe('');
          expect(card!.dataset['density']).toBeUndefined();
        }
        const natural = (el: HTMLElement) => el.lastElementChild!.getBoundingClientRect().bottom - el.getBoundingClientRect().top + parseFloat(getComputedStyle(el).paddingBottom);
        expect(parseFloat(segundos!.style.height)).toBe(Math.ceil(natural(segundos!)));
        expect(parseFloat(relampago!.style.height)).toBe(Math.ceil(natural(relampago!)));
        expect(parseFloat(curta!.style.height)).toBe(Math.ceil(natural(curta!)));
        // Nenhum card passa do início do seguinte na quadra.
        const top = (el: HTMLElement) => parseFloat(el.style.top);
        expect(top(segundos!) + parseFloat(segundos!.style.height)).toBeLessThanOrEqual(top(relampago!));
        expect(top(relampago!) + parseFloat(relampago!.style.height)).toBeLessThanOrEqual(top(curta!));
        expect(top(curta!) + parseFloat(curta!.style.height)).toBeLessThanOrEqual(top(longa!));
      });

      it('quando a escala muda, a hora que estava no topo da grade continua no topo', async () => {
        const sec = (hms: string) => new Date(`${DAY}T${hms}-03:00`);
        const scroller = host().querySelector<HTMLElement>('.og-agenda-scroll')!;
        scroller.style.cssText = 'flex:none;height:120px;overflow-y:auto';
        ctx.matches.set([matchFixture({ courtId: 'Q1', dayKey: DAY, scheduledAt: at('09:30'), scheduleEndAt: at('10:00') })]);
        fixture.detectChanges();
        await fixture.whenStable();
        scroller.scrollTop = 3 * 112; // 09:30 no topo

        ctx.matches.set([
          matchFixture({ courtId: 'Q1', dayKey: DAY, scheduledAt: at('09:30'), scheduleEndAt: at('10:00') }),
          started({ id: 'curta', matchNumber: 2, status: 'completed', score: '21-9', matchStartedAt: sec('08:35:00'), matchEndedAt: sec('08:45:30') }),
        ]);
        fixture.detectChanges();
        await fixture.whenStable();

        const slots = Array.from(host().querySelectorAll<HTMLElement>('.og-agenda-column')[0]!.querySelectorAll<HTMLElement>('.og-agenda-slot'));
        expect(parseFloat(slots[1]!.style.height)).toBeGreaterThan(112);
        expect(scroller.scrollTop).toBeCloseTo(parseFloat(slots[3]!.style.top), 0);
      });

      it('resultado em doc antigo sem status de andamento continua contando como encerrada', () => {
        ctx.matches.set([matchFixture({ courtId: 'Q1', dayKey: DAY, scheduledAt: at('08:00'), scheduleEndAt: at('08:30'), score: '21-15' })]);
        fixture.detectChanges();

        const block = host().querySelector<HTMLElement>('.og-agenda-block')!;
        expect(block.classList).toContain('confirmada');
        expect(block.classList).not.toContain('ao-vivo');
      });

      it('escuta as partidas do torneio enquanto a tela está aberta e solta ao sair', () => {
        expect(ctx.watchMatchesLive).toHaveBeenCalledOnceWith('t1');
        fixture.destroy();
        expect(ctx.stopWatching).toHaveBeenCalled();
      });
    });

    describe('rolagem inicial', () => {
      const scroller = () => host().querySelector<HTMLElement>('.og-agenda-scroll')!;

      /** Torneio de HOJE com a jornada cobrindo o dia inteiro: o "agora" sempre cai na grade. */
      function openToday(id: string): void {
        const today = new Date().toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' });
        ctx.tournament.set(
          tournamentFixture({
            id,
            startAt: new Date(`${today}T00:00:00-03:00`),
            endAt: new Date(`${today}T23:59:00-03:00`),
            matchOps: { dayStart: '00:00', dayEnd: '24:00', defaultMatchDurationMin: 30, minRestBetweenMatchesMin: 30, dynamicRescheduleEnabled: false },
          }),
        );
        fixture.detectChanges();
      }

      beforeEach(() => {
        // Altura fixa: sem ela a grade inteira cabe e não há o que rolar.
        scroller().style.cssText = 'flex:none;height:200px;overflow-y:auto';
      });

      it('em jornada que não é a de hoje abre no começo', async () => {
        await fixture.whenStable();
        expect(host().querySelector('.og-agenda-now')).toBeNull();
        expect(scroller().scrollTop).toBe(0);
      });

      it('na jornada de hoje abre já na hora atual, com uma faixa de respiro acima', async () => {
        openToday('hoje');
        await fixture.whenStable();

        const nowY = parseFloat(host().querySelector<HTMLElement>('.og-agenda-now')!.style.top);
        expect(scroller().scrollTop).toBeCloseTo(Math.max(0, nowY - 112), 0);
      });

      it('depois de aberta, a rolagem é do organizador — nada a puxa de volta', async () => {
        openToday('hoje');
        await fixture.whenStable();

        scroller().scrollTop = 0;
        ctx.matches.set([matchFixture(), matchFixture({ id: 'm2', matchNumber: 2 })]);
        fixture.detectChanges();
        await fixture.whenStable();
        expect(scroller().scrollTop).toBe(0);
      });
    });

    describe('quadra sem horário', () => {
      function selectFirst(): void {
        host().querySelector<HTMLButtonElement>('.og-agenda-fila-item')!.click();
        fixture.detectChanges();
      }

      it('oferece as quadras do torneio na partida selecionada que ainda não tem horário', () => {
        selectFirst();
        expect(texts('og-agenda-match-detail .quadras .og-chip')).toEqual(['Quadra 1', 'Quadra 2']);
        expect(host().querySelector('og-agenda-match-detail .quadras .og-chip.active')).toBeNull();
      });

      it('partida com quadra e sem horário aparece na coluna da quadra e segue na fila', () => {
        ctx.matches.set([matchFixture({ courtId: 'Q2', court: 'Quadra 2' })]);
        fixture.detectChanges();

        const cols = host().querySelectorAll('.og-agenda-tray-col');
        expect(cols.length).toBe(2);
        expect(cols[0]!.querySelectorAll('.og-agenda-tray-item').length).toBe(0);
        expect(cols[1]!.textContent).toContain('Ana/Bia vs Cah/Dud');
        expect(host().querySelector('.og-agenda-fila-item .meta .quadra')!.textContent).toBe('Quadra 2');
        expect(host().querySelectorAll('.og-agenda-block').length).toBe(0);

        selectFirst();
        expect(texts('og-agenda-match-detail .quadras .og-chip.active')).toEqual(['Quadra 2']);
      });

      it('sem nenhuma partida só com quadra, a faixa não ocupa espaço', () => {
        expect(host().querySelector('.og-agenda-tray')).toBeNull();
      });

      it('partida que já tem horário não oferece troca de quadra solta — isso é reagendar', () => {
        ctx.matches.set([matchFixture({ courtId: 'Q1', court: 'Quadra 1', dayKey: DAY, scheduledAt: at('08:00'), scheduleEndAt: at('08:30') })]);
        fixture.detectChanges();
        host().querySelector<HTMLElement>('.og-agenda-block')!.click();
        fixture.detectChanges();

        expect(host().querySelector('og-agenda-match-detail')).not.toBeNull();
        expect(host().querySelector('og-agenda-match-detail .quadras')).toBeNull();
      });
    });

    it('"Ver jogos" põe a equipe em foco e apaga o resto da grade', () => {
      const mine = matchFixture({ id: 'm2', matchNumber: 2, teamBId: 'z', team2Label: 'Zeca/Zico', courtId: 'Q1', dayKey: DAY, scheduledAt: at('08:00'), scheduleEndAt: at('08:30') });
      const stranger = matchFixture({ id: 'm3', matchNumber: 3, teamAId: 'x', teamBId: 'y', team1Label: 'Eva/Gil', team2Label: 'Ivo/Jô', courtId: 'Q2', dayKey: DAY, scheduledAt: at('08:00'), scheduleEndAt: at('08:30') });
      ctx.matches.set([matchFixture(), mine, stranger]);
      fixture.detectChanges();

      host().querySelector<HTMLButtonElement>('.og-agenda-fila-item')!.click();
      fixture.detectChanges();
      host().querySelector<HTMLButtonElement>('og-agenda-match-detail .foco')!.click();
      fixture.detectChanges();

      expect(host().querySelector('og-agenda-filter-bar .foco')!.textContent).toContain('Jogos de Ana/Bia');
      expect(host().querySelectorAll('.og-agenda-block').length).toBe(2);
      expect(host().querySelectorAll('.og-agenda-block.foreign').length).toBe(1);
    });
  });

  describe('jornada que passa da meia-noite', () => {
    /** Agendada pelo servidor no dia DAY (é o `dayKey` que ele grava), mas com o
     *  horário já na madrugada seguinte — grade cheia transborda. */
    const madrugada = matchFixture({
      id: 'm5',
      matchNumber: 5,
      courtId: 'Q1',
      dayKey: DAY,
      scheduledAt: new Date('2026-10-25T00:30:00-03:00'),
      scheduleEndAt: new Date('2026-10-25T01:00:00-03:00'),
    });

    beforeEach(() => {
      ctx.matches.set([madrugada]);
      ctx.matchesFiltered.set([madrugada]);
      fixture.detectChanges();
    });

    it('segue na grade do dia em vez de cair na fila', () => {
      expect(host().querySelectorAll('.og-agenda-block').length).toBe(1);
      expect(host().textContent).toContain('Nenhuma partida aguardando horário');
    });

    it('rotula o bloco no relógio de parede, não em 24:30', () => {
      expect(host().querySelector('.og-agenda-block .hora')!.textContent!.trim()).toBe('00:30–01:00');
    });

    it('estica o eixo de horas pra cobrir a madrugada', () => {
      const labels = texts('.og-agenda-hour-label');
      expect(labels).toContain('23:00');
      expect(labels).toContain('00:00');
      expect(labels).not.toContain('24:00');
    });

    it('doc antigo sem dayKey continua caindo no dia do próprio horário', () => {
      const legado = matchFixture({
        id: 'm6',
        matchNumber: 6,
        courtId: 'Q2',
        dayKey: '',
        scheduledAt: new Date(`${DAY}T08:00:00-03:00`),
        scheduleEndAt: new Date(`${DAY}T08:30:00-03:00`),
      });
      ctx.matches.set([legado]);
      ctx.matchesFiltered.set([legado]);
      fixture.detectChanges();

      expect(host().querySelectorAll('.og-agenda-block').length).toBe(1);
    });
  });

  describe('estender a grade à mão (+1 hora)', () => {
    function slotCount(): number {
      return host().querySelectorAll('.og-agenda-slot').length;
    }

    it('abre uma hora de slots livres depois do fim da jornada', () => {
      // Jornada 08:00–10:00 em 2 quadras: 4 linhas × 2 = 8 slots.
      expect(slotCount()).toBe(8);
      expect(texts('.og-agenda-hour-label')).not.toContain('10:00');

      clickButton('+1 hora');

      expect(slotCount()).toBe(12);
      expect(texts('.og-agenda-hour-label')).toContain('10:00');
    });

    it('some ao chegar em 24h contadas da abertura', () => {
      (fixture.componentInstance as unknown as { extraGridMin: WritableSignal<number> }).extraGridMin.set(24 * 60);
      fixture.detectChanges();

      expect(Array.from(host().querySelectorAll('button')).some((b) => (b.textContent ?? '').trim() === '+1 hora')).toBeFalse();
    });

    it('trocar de dia devolve a grade ao tamanho da jornada', () => {
      ctx.tournament.set(tournamentFixture({ endAt: new Date('2026-10-25T22:00:00-03:00') }));
      fixture.detectChanges();
      clickButton('+1 hora');
      expect(slotCount()).toBe(12);

      (fixture.componentInstance as unknown as { selectDay(d: string): void }).selectDay('2026-10-25');
      fixture.detectChanges();

      expect(slotCount()).toBe(8);
    });
  });

  describe('seleção em massa para remover horário', () => {
    function scheduledMatch(overrides: Partial<TournamentMatch> = {}): TournamentMatch {
      return matchFixture({
        id: 'm1',
        courtId: 'Q1',
        scheduledAt: new Date(`${DAY}T08:00:00-03:00`),
        scheduleEndAt: new Date(`${DAY}T08:30:00-03:00`),
        ...overrides,
      });
    }

    beforeEach(() => {
      const m1 = scheduledMatch();
      const m2 = scheduledMatch({ id: 'm2', matchNumber: 2, courtId: 'Q2' });
      ctx.matches.set([m1, m2]);
      ctx.matchesFiltered.set([m1, m2]);
      fixture.detectChanges();
    });

    it('liga o modo e troca a fila pelo card de seleção', () => {
      expect(host().textContent).toContain('Fila de partidas');

      clickButton('Selecionar partidas');

      expect(host().textContent).toContain('Seleção em massa');
      expect(host().textContent).not.toContain('Fila de partidas');
    });

    it('clicar num bloco agendado marca a partida selecionada', () => {
      clickButton('Selecionar partidas');
      const block = host().querySelector<HTMLElement>('.og-agenda-block')!;

      block.click();
      fixture.detectChanges();

      expect(block.classList.contains('bulk-selected')).toBeTrue();
      expect(host().textContent).toContain('Remover horários (1)');
    });

    it('clicar de novo desmarca a partida', () => {
      clickButton('Selecionar partidas');
      const block = host().querySelector<HTMLElement>('.og-agenda-block')!;
      block.click();
      fixture.detectChanges();

      block.click();
      fixture.detectChanges();

      expect(block.classList.contains('bulk-selected')).toBeFalse();
      expect(host().textContent).toContain('Nenhuma partida selecionada');
    });

    it('Cancelar sai do modo sem remover nada', () => {
      clickButton('Selecionar partidas');
      host().querySelector<HTMLElement>('.og-agenda-block')!.click();
      fixture.detectChanges();

      clickButton('Cancelar');

      expect(host().textContent).toContain('Fila de partidas');
      expect(host().textContent).not.toContain('Seleção em massa');
    });

    it('Remover horários abre o diálogo de confirmação com a contagem certa', () => {
      clickButton('Selecionar partidas');
      for (const b of Array.from(host().querySelectorAll<HTMLElement>('.og-agenda-block'))) b.click();
      fixture.detectChanges();

      clickButton('Remover horários (2)');

      expect(host().querySelector('og-confirm-dialog')).not.toBeNull();
      expect(host().textContent).toContain('Remover horário de 2 partida(s)?');
    });

    it('cancelar no diálogo mantém a seleção', () => {
      clickButton('Selecionar partidas');
      host().querySelector<HTMLElement>('.og-agenda-block')!.click();
      fixture.detectChanges();
      clickButton('Remover horários (1)');

      const cancelBtn = Array.from(host().querySelectorAll<HTMLButtonElement>('.og-dialog-actions button')).find(
        (b) => (b.textContent ?? '').trim() === 'Voltar',
      )!;
      cancelBtn.click();
      fixture.detectChanges();

      expect(host().querySelector('og-confirm-dialog')).toBeNull();
      expect(host().textContent).toContain('Remover horários (1)');
    });

    it('Auto-agendar dia fica desabilitado durante a seleção', () => {
      clickButton('Selecionar partidas');

      const auto = Array.from(host().querySelectorAll<HTMLButtonElement>('button')).find((b) => (b.textContent ?? '').includes('Auto-agendar dia'))!;
      expect(auto.disabled).toBeTrue();
    });

    it('Selecionar partidas fica desabilitado com o painel de auto-agendamento aberto', () => {
      openPanel();

      const bulkToggle = Array.from(host().querySelectorAll<HTMLButtonElement>('button')).find((b) => (b.textContent ?? '').includes('Selecionar partidas'))!;
      expect(bulkToggle.disabled).toBeTrue();
    });

    it('partida finalizada não pode ser selecionada', () => {
      const done = scheduledMatch({ id: 'm3', matchNumber: 3, courtId: 'Q1', status: 'completed', score: '2x0' });
      ctx.matches.set([done]);
      ctx.matchesFiltered.set([done]);
      fixture.detectChanges();

      clickButton('Selecionar partidas');
      const block = host().querySelector<HTMLElement>('.og-agenda-block')!;
      block.click();
      fixture.detectChanges();

      expect(block.classList.contains('bulk-selected')).toBeFalse();
      expect(host().textContent).toContain('Nenhuma partida selecionada');
    });
  });

  describe('bulkResultFeedback — mensagem de resultado da remoção em massa', () => {
    function feedback(results: Array<PromiseSettledResult<unknown>>): { ok: boolean; message: string } {
      return (
        fixture.componentInstance as unknown as {
          bulkResultFeedback(r: readonly PromiseSettledResult<unknown>[]): { ok: boolean; message: string };
        }
      ).bulkResultFeedback(results);
    }

    it('todas removidas', () => {
      const r = feedback([
        { status: 'fulfilled', value: {} },
        { status: 'fulfilled', value: {} },
      ]);
      expect(r.ok).toBeTrue();
      expect(r.message).toBe('2 partida(s) voltaram pra fila.');
    });

    it('sucesso parcial', () => {
      const r = feedback([
        { status: 'fulfilled', value: {} },
        { status: 'rejected', reason: new Error('x') },
      ]);
      expect(r.ok).toBeTrue();
      expect(r.message).toContain('1 removida(s)');
      expect(r.message).toContain('1 falhou');
    });

    it('todas falharam', () => {
      const r = feedback([
        { status: 'rejected', reason: new Error('x') },
        { status: 'rejected', reason: new Error('y') },
      ]);
      expect(r.ok).toBeFalse();
      expect(r.message).toContain('2 falharam');
    });
  });
});

/** A media query de tablet/celular e a regra base de `.og-agenda` têm a MESMA
 *  especificidade — quem vier por último no arquivo vence. Com a base depois da
 *  media query o `height:70dvh` era descartado em toda largura, a grade esticava
 *  pro conteúdo inteiro e a rolagem interna das horas vazava pro documento. */
describe('AgendamentoComponent — altura da grade por largura', () => {
  const WRAPPER_H = 300;
  let ngContentAttr: string;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [AgendamentoComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: ChaveamentoContextService, useValue: new CtxStub() },
      ],
    })
      .overrideComponent(AgendamentoComponent, { set: { providers: [{ provide: TeamFacesService, useClass: TeamFacesStub }] } })
      .compileComponents();
    const fixture = TestBed.createComponent(AgendamentoComponent);
    fixture.detectChanges();
    // O seletor compilado é `.og-agenda[_ngcontent-xxx]`; sem esse atributo o
    // elemento de teste não casa com nenhuma regra do componente.
    const agenda = (fixture.nativeElement as HTMLElement).querySelector('.og-agenda')!;
    ngContentAttr = Array.from(agenda.attributes)
      .map((a) => a.name)
      .find((name) => name.startsWith('_ngcontent'))!;
    expect(ngContentAttr).toBeDefined();
  });

  /** Mede `.og-agenda` numa viewport de tamanho controlado. O iframe é o único
   *  jeito de escolher a largura que a media query enxerga — a janela do Karma
   *  não é ajustável. O wrapper de altura fixa dá base pro `height:100%` da
   *  regra base, então os dois caminhos rendem números distintos. */
  function agendaHeightAt(width: number, height: number): number {
    const frame = document.createElement('iframe');
    frame.width = String(width);
    frame.height = String(height);
    // A borda padrão de 2px do iframe sai da viewport de dentro e desalinharia o dvh.
    frame.style.border = '0';
    document.body.appendChild(frame);
    const doc = frame.contentDocument!;
    for (const style of Array.from(document.querySelectorAll('style'))) {
      doc.head.appendChild(doc.importNode(style, true));
    }
    doc.body.innerHTML =
      `<div style="margin:0;height:${WRAPPER_H}px"><div class="og-agenda" ${ngContentAttr}></div></div>`;
    const measured = doc.querySelector('.og-agenda')!.getBoundingClientRect().height;
    frame.remove();
    return Math.round(measured);
  }

  it('dá altura própria à grade no celular (70dvh)', () => {
    expect(agendaHeightAt(375, 812)).toBe(Math.round(812 * 0.7));
  });

  it('dá altura própria à grade no tablet em retrato (70dvh)', () => {
    expect(agendaHeightAt(768, 1024)).toBe(Math.round(1024 * 0.7));
  });

  it('no desktop mantém a grade dividindo a altura da coluna (100%)', () => {
    expect(agendaHeightAt(1280, 800)).toBe(WRAPPER_H);
  });
});
