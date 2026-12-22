import { provideZonelessChangeDetection, signal, type Type } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { LiveMatch } from '@nexago/live-scoring';
import { AuthService } from '../../auth/auth.service';
import { matchesWithTeamNames, rawMatchFromDoc, type TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { tournamentFromDoc } from '../data/tournaments-repository';
import { AgendamentoComponent } from './agendamento.component';
import type { BracketFace } from './bracket-faces';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { JogosComponent } from './jogos.component';
import { MesaAoVivoComponent } from './mesa-ao-vivo.component';
import { PlacarComponent } from './placar.component';
import { TeamFacesService } from './team-faces.service';

/** Rei/Rainha da Praia nas quatro telas de operação: aqui é a FIAÇÃO (o que a tela mostra e o
 *  que ela deixa fazer); as regras estão em `kob-match-view.spec.ts`. */

const DAY = '2027-01-16';
const at = (hour: string) => new Date(`${DAY}T${hour}:00-03:00`);

const TOURNAMENT: OrganizerTournament = tournamentFromDoc(
  't1',
  {
    name: 'Open',
    sport: 'beachVolleyball',
    startAt: at('08:00'),
    endAt: at('20:00'),
    courts: [{ id: 'Q1', name: 'Quadra 1', order: 1 }],
    categories: [{ id: 'rainha', categoryName: 'Rainha da Praia', genderType: 'female', bracketFormat: 'king_of_beach', teamSize: 1 }],
    categoryOps: { rainha: { bracketConfig: { groupCount: 1, groupSize: 5, qualifiers: 4, pointsPerWin: 2 } } },
  },
  null,
);

function kobMatch(id: string, extra: Record<string, unknown> = {}): TournamentMatch {
  const data = {
    tournamentId: 't1',
    categoryId: 'rainha',
    matchType: 'kob_round',
    kobStage: 1,
    kobGroupId: 'A',
    round: 3,
    matchNumber: 3,
    teamAId: 'side_a_b',
    teamBId: 'side_c_d',
    teamADescription: 'Ana / Bia',
    teamBDescription: 'Carla / Duda',
    kobSideA: ['a', 'b'],
    kobSideB: ['c', 'd'],
    kobSitsOut: ['e'],
    status: 'scheduled',
    bestOf: 1,
    ...extra,
  };
  return matchesWithTeamNames([rawMatchFromDoc(id, data)], new Map())[0]!;
}

const FILLED = kobMatch('m1');
const OTHER = kobMatch('m2', { round: 1, matchNumber: 1, kobSideA: ['e', 'a'], teamADescription: 'Eva / Ana', teamAId: 'side_e_a', kobSitsOut: ['b'] });
const SLOT = kobMatch('v1', {
  kobStage: 2,
  kobGroupId: '2',
  round: 1,
  matchNumber: 12,
  teamAId: '',
  teamBId: '',
  teamADescription: '1º classificado / 4º classificado',
  teamBDescription: '2º classificado / 3º classificado',
  kobSideA: [],
  kobSideB: [],
  kobSitsOut: [],
  kobSlots: { A: ['1º classificado', '4º classificado'], B: ['2º classificado', '3º classificado'] },
});

class CtxStub {
  readonly loadingTournaments = signal(false);
  readonly loadingMatches = signal(false);
  readonly tournaments = signal([TOURNAMENT]);
  readonly tournament = signal<OrganizerTournament | null>(TOURNAMENT);
  readonly selectedTournamentId = signal<string | null>('t1');
  readonly selectedCategoryId = signal<string | null>('rainha');
  readonly categoryName = signal<string | null>('Rainha da Praia');
  readonly matches = signal<TournamentMatch[]>([FILLED, OTHER, SLOT]);
  readonly matchesFiltered = this.matches;
  reloadMatches = jasmine.createSpy('reloadMatches').and.resolveTo(undefined);
  watchMatchesLive = jasmine.createSpy('watchMatchesLive').and.returnValue(() => undefined);
}

class FacesStub {
  readonly facesByTeam = signal<ReadonlyMap<string, BracketFace[]>>(new Map([['b', [{ uid: 'ub', name: 'Bia Lima', initials: 'BL', photoUrl: null }]]]));
  ensure = jasmine.createSpy('ensure');
}

function mount<T>(component: Type<T>, inputs: Record<string, unknown> = {}): { fixture: ComponentFixture<T>; host: HTMLElement; ctx: CtxStub; faces: FacesStub } {
  const ctx = new CtxStub();
  const faces = new FacesStub();
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      provideRouter([]),
      { provide: ChaveamentoContextService, useValue: ctx },
      { provide: AuthService, useValue: { user: signal(null) } },
    ],
  });
  if (component !== (PlacarComponent as unknown) && component !== (JogosComponent as unknown)) {
    TestBed.overrideComponent(component, { set: { providers: [{ provide: TeamFacesService, useValue: faces }] } });
  }
  const fixture = TestBed.createComponent(component);
  for (const [name, value] of Object.entries(inputs)) fixture.componentRef.setInput(name, value);
  fixture.detectChanges();
  return { fixture, host: fixture.nativeElement as HTMLElement, ctx, faces };
}

const textOf = (el: Element | null | undefined) => (el?.textContent ?? '').replace(/\s+/g, ' ').trim();

describe('Rei/Rainha da Praia · Jogos e placares', () => {
  function rowWith(host: HTMLElement, text: string): HTMLElement {
    return [...host.querySelectorAll<HTMLElement>('.og-row')].find((row) => textOf(row).includes(text))!;
  }

  it('vaga mostra quem vem no gênero da categoria e só oferece mudar o horário', () => {
    const { host } = mount(JogosComponent, { id: 't1', catId: 'rainha' });
    const row = rowWith(host, '#12');
    expect(textOf(row)).toContain('1ª e 4ª classificadas');
    expect(textOf(row)).toContain('Vaga');
    const actions = [...row.querySelectorAll('.og-jogos-actions a, .og-jogos-actions button')];
    expect(actions.map(textOf)).toEqual(['Mudar horário']);
    expect(actions[0]!.getAttribute('href')).toBe('/painel/eventos/t1/categorias/rainha/agendamento?partida=v1');
  });

  it('jogo com atletas opera como duelo e diz quem folga', () => {
    const { host } = mount(JogosComponent, { id: 't1', catId: 'rainha' });
    const row = rowWith(host, 'Ana / Bia');
    expect(textOf(row)).toContain('Classificatória · Grupo A · Rodada 3 · folga: Eva');
    expect([...row.querySelectorAll('a')].map((a) => a.getAttribute('href'))).toEqual([
      '/painel/eventos/t1/categorias/rainha/ao-vivo/m1',
      '/painel/eventos/t1/categorias/rainha/placar/m1',
    ]);
  });

  it('nome comprido encurta, com o inteiro no title, e o W.O. aparece como uma palavra', () => {
    const { fixture, host, ctx } = mount(JogosComponent, { id: 't1', catId: 'rainha' });
    const names = { teamADescription: 'Maria Fernanda Cavalcanti / Bia Lima', teamBDescription: 'Maria Clara Fontes / Duda Reis' };
    ctx.matches.set([kobMatch('m1', { ...names, status: 'Completed', winnerId: 'side_a_b', resultA: 'W.O.', resultB: '0' })]);
    fixture.detectChanges();
    const row = rowWith(host, '#3');
    const teams = [...row.querySelectorAll('.og-jogos-team')];
    expect(teams.map(textOf)).toEqual(['Maria C. / Bia', 'Maria F. / Duda']);
    expect(teams.map((team) => team.getAttribute('title'))).toEqual([names.teamADescription, names.teamBDescription]);
    expect(textOf(row.querySelector('.og-jogos-score .only-wide'))).toBe('W.O.');
    expect(textOf(row)).not.toContain('W.O.-0');
  });

  it('o filtro "Vagas" separa as vagas dos agendados', () => {
    const { fixture, host } = mount(JogosComponent, { id: 't1', catId: 'rainha' });
    const chips = [...host.querySelectorAll<HTMLButtonElement>('.og-jogos-filter button')];
    expect(chips.map(textOf)).toEqual(['Todos3', 'Ao vivo0', 'Agendados2', 'Vagas1', 'Encerrados0']);
    chips[3]!.click();
    fixture.detectChanges();
    expect(host.querySelectorAll('.og-table-body .og-row').length).toBe(1);
  });

  it('sem jogo do formato, a barra de filtros é a de sempre', () => {
    const { fixture, host, ctx } = mount(JogosComponent, { id: 't1', catId: 'rainha' });
    ctx.matches.set([{ ...FILLED, kob: null }]);
    fixture.detectChanges();
    expect([...host.querySelectorAll('.og-jogos-filter button')].map(textOf)).toEqual(['Todos1', 'Ao vivo0', 'Agendados1', 'Encerrados0']);
  });
});

describe('Rei/Rainha da Praia · Agendamento', () => {
  it('a fila separa por fase e rodada, com folga e vaga na linha', () => {
    const { host } = mount(AgendamentoComponent);
    expect([...host.querySelectorAll('.og-agenda-fila-grupo')].map(textOf)).toEqual([
      'Classificatória · Rodada 1',
      'Classificatória · Rodada 3',
      'Segunda fase · Rodada 1',
    ]);
    const items = [...host.querySelectorAll('.og-agenda-fila-item')].map(textOf);
    expect(items[1]).toContain('folga: Eva');
    expect(items[2]).toContain('Vaga');
    expect(items[2]).toContain('1ª e 4ª classificadas');
  });

  it('pede o elenco pelos atletas, nunca pela chave do lado', () => {
    const { faces } = mount(AgendamentoComponent);
    expect(faces.ensure.calls.mostRecent().args[0]).toEqual(['a', 'b', 'c', 'd', 'e', 'a', 'c', 'd']);
  });

  it('chega com a partida da lista selecionada e a vaga libera os horários', () => {
    const { fixture, host } = mount(AgendamentoComponent, { partida: 'v1' });
    fixture.detectChanges();
    expect(host.querySelector('og-agenda-match-detail')).not.toBeNull();
    expect(host.querySelector('og-agenda-match-detail .foco')).toBeNull();
    expect(host.querySelector<HTMLButtonElement>('.og-agenda-slot')!.disabled).toBeFalse();
  });
});

describe('Rei/Rainha da Praia · Placar', () => {
  it('vaga não mostra placar nem W.O.', () => {
    const { host } = mount(PlacarComponent, { matchId: 'v1' });
    expect(host.querySelector('.og-placar-header')).toBeNull();
    expect(textOf(host)).toContain('1ª e 4ª classificadas × 2ª e 3ª classificadas');
    expect(textOf(host)).not.toContain('W.O.');
    expect(textOf(host)).not.toContain('equipe');
  });

  it('jogo com atletas: rosto por atleta, e o W.O. fala dos pontos', () => {
    const spy = spyOn(PlacarComponent.prototype as unknown as { hydrateFaces(ids: string[]): Promise<void> }, 'hydrateFaces').and.resolveTo();
    const { fixture, host } = mount(PlacarComponent, { matchId: 'm1' });
    expect(spy).toHaveBeenCalledWith(['a', 'b', 'c', 'd']);
    expect(host.querySelectorAll('.og-placar-header og-avatar').length).toBe(4);
    [...host.querySelectorAll('button')].find((b) => textOf(b) === 'Vitória de Ana / Bia')!.click();
    fixture.detectChanges();
    expect(textOf(host)).toContain('Cada uma soma 2 pontos na tabela do Grupo A.');
    expect(textOf(host)).not.toMatch(/chave|eliminad|dupla|equipe/);
  });
});

describe('Rei/Rainha da Praia · Mesa ao vivo', () => {
  function live(row: TournamentMatch, extra: Partial<LiveMatch> = {}): LiveMatch {
    return {
      id: '',
      tournamentId: 't1',
      categoryId: 'rainha',
      teamAId: row.teamAId,
      teamBId: row.teamBId,
      teamADescription: row.team1Label,
      teamBDescription: row.team2Label,
      matchType: 'kob_round',
      status: 'in_progress',
      bestOf: 1,
      sets: [{ a: 9, b: 2 }],
      currentSetIndex: 0,
      servingTeamId: row.teamAId,
      servingPlayerSlot: 2,
      servingPlayerSlots: { A: 2, B: 1 },
      medicalTimeout: null,
      medicalTimeoutPlayers: [],
      ...extra,
    } as unknown as LiveMatch;
  }

  /** Sem `matchId` a mesa não assina o Firestore: o doc ao vivo entra à mão. */
  function mountMesa(row: TournamentMatch, doc: LiveMatch) {
    const mounted = mount(MesaAoVivoComponent, { id: 't1', catId: 'rainha' });
    mounted.ctx.matches.set([{ ...row, id: '' }]);
    (mounted.fixture.componentInstance as unknown as { live: { set(m: LiveMatch): void } }).live.set(doc);
    mounted.fixture.detectChanges();
    return mounted;
  }

  it('cada atleta tem a própria linha e o saque marca a pessoa', () => {
    const { host, faces } = mountMesa(FILLED, live(FILLED));
    const lines = [...host.querySelectorAll('og-kob-side-players .linha')].map(textOf);
    expect(lines.length).toBe(4);
    const serving = lines.filter((line) => line.includes('Sacando'));
    expect(serving.length).toBe(1);
    expect(serving[0]).toContain('Bia Lima');
    expect(textOf(host.querySelector('.og-mesa-switch'))).toBe('Saque de Bia. Troca de quadra em 3 pontos.');
    expect(faces.ensure).toHaveBeenCalledWith(['a', 'b', 'c', 'd']);
    expect(host.querySelector('.og-mesa-point')!.getAttribute('aria-label')).toMatch(/^Ponto para (Ana e Bia|Carla e Duda)$/);
  });

  it('encerrada, diz quanto cada atleta soma e não fala em chave', () => {
    const { host } = mountMesa(FILLED, live(FILLED, { status: 'completed', winnerId: FILLED.teamBId }));
    expect(textOf(host.querySelector('.og-banner'))).toBe('Vitória de Carla / Duda. Cada uma soma 2 pontos na tabela do Grupo A.');
    expect(textOf(host)).not.toMatch(/chave|equipe|dupla/);
  });

  it('vaga não abre a mesa', () => {
    const { host } = mountMesa(SLOT, live(SLOT, { status: 'scheduled' }));
    expect(host.querySelector('.og-mesa-board')).toBeNull();
    expect(textOf(host)).toContain('só o horário e a quadra podem mudar');
    expect(textOf(host)).not.toContain('Placar completo');
  });

  it('fase gerada com a mesa aberta recarrega o elenco uma vez só', () => {
    const { fixture, ctx } = mountMesa(SLOT, live(FILLED));
    ctx.matches.set([{ ...SLOT, id: '' }]);
    fixture.detectChanges();
    expect(ctx.reloadMatches).toHaveBeenCalledTimes(1);
  });
});
