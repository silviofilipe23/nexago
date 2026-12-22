import { Component, input, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, Router, convertToParamMap, provideRouter } from '@angular/router';
import { parseLadderEntry, parseLadderGroupRef, parseLadderSummary, type LadderEntry, type LadderSummary } from '@nexago/ladders';
import { AuthService } from '../auth/auth.service';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { LADDER_API, type LadderApi } from './data/ladder-api';
import { EscadaPageComponent } from './escada-page.component';

/** A casca do portal monta o menu e ouve convites — abriria WebChannel do Firestore no Karma. */
@Component({ selector: 'app-at-panel-shell', template: '<ng-content />' })
class PanelShellStubComponent {
  readonly userName = input('Atleta');
  readonly guest = input(false);
}

const LADDER_ID = 'L7Kq2AbCdEfGhIjKlMnO';

function ladder(over: Record<string, unknown> = {}): LadderSummary {
  return parseLadderSummary(LADDER_ID, {
    name: 'Escada de Padel do Clube',
    sport: 'padel',
    seasonYear: 2027,
    status: 'running',
    currentRound: 2,
    roundDurationDays: 21,
    divisions: [
      { id: 'masc', label: 'Masculino', categories: ['A', 'B'] },
      { id: 'fem', label: 'Feminino', categories: ['A'] },
    ],
    ...over,
  });
}

const ENTRIES: LadderEntry[] = [
  parseLadderEntry('u1', { uid: 'u1', divisionId: 'masc', category: 'A', name: 'Bruno Lima', position: 1 }),
  parseLadderEntry('u2', {
    uid: 'u2',
    divisionId: 'masc',
    category: 'B',
    name: 'Caio Rocha',
    position: 2,
    history: [{ round: 1, group: 1, place: 1, delta: -2, outcome: 'played' }],
  }),
  parseLadderEntry('u3', { uid: 'u3', divisionId: 'fem', category: 'A', name: 'Dora Reis', position: 1 }),
];

describe('EscadaPageComponent', () => {
  let api: jasmine.SpyObj<LadderApi>;

  async function render(opts: { doc: LadderSummary | null; uid: string | null; entries?: LadderEntry[] }) {
    api = jasmine.createSpyObj<LadderApi>('LadderApi', [
      'watchLadder',
      'watchEntries',
      'fetchLadder',
      'fetchRound',
      'fetchRoundGroups',
      'fetchEntry',
      'join',
    ]);
    api.watchLadder.and.callFake(async (_id, next) => {
      next(opts.doc);
      return () => undefined;
    });
    api.watchEntries.and.callFake(async (_id, next) => {
      next(opts.entries ?? ENTRIES);
      return () => undefined;
    });
    api.fetchRound.and.resolveTo(null);
    api.fetchRoundGroups.and.resolveTo([
      parseLadderGroupRef('2_masc_1', { round: 2, divisionId: 'masc', index: 1, athleteIds: ['u1', 'u2'] }),
    ]);
    const user = opts.uid ? { uid: opts.uid, displayName: 'Atleta Teste', email: null } : null;
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: LADDER_API, useValue: api },
        {
          provide: AuthService,
          useValue: { user: signal(user), authReady: signal(true), isAuthenticated: signal(!!user) },
        },
        {
          provide: ActivatedRoute,
          useValue: { snapshot: { paramMap: convertToParamMap({ ladderId: LADDER_ID }) } },
        },
      ],
    }).overrideComponent(EscadaPageComponent, {
      remove: { imports: [AtPanelShellComponent] },
      add: { imports: [PanelShellStubComponent] },
    });
    const fixture = TestBed.createComponent(EscadaPageComponent);
    const detect = async () => {
      await fixture.whenStable();
      await new Promise((resolve) => setTimeout(resolve));
      await fixture.whenStable();
    };
    await detect();
    return { host: fixture.nativeElement as HTMLElement, detect };
  }

  const text = (host: HTMLElement) => host.textContent!.replace(/\s+/g, ' ');
  const button = (host: HTMLElement, label: string) =>
    Array.from(host.querySelectorAll('button')).find((b) => b.textContent!.includes(label));

  it('mostra uma etapa por rodada, com o período e a situação, e a descrição da liga', async () => {
    const { host } = await render({
      doc: ladder({ firstRoundStartsOn: '2027-02-01', finalRound: 3, city: 'Goiânia', description: 'Jogos no clube.' }),
      uid: null,
    });
    const stages = [...host.querySelectorAll('.ld-stages li')].map((li) => li.textContent!.replace(/\s+/g, ' ').trim());
    expect(stages.length).toBe(3);
    expect(stages[0]).toContain('01/02 – 21/02');
    expect(stages[0]).toContain('Concluída');
    expect(stages[1]).toContain('Em andamento');
    expect(text(host)).toContain('Jogos no clube.');
    expect(text(host)).toContain('Goiânia');
  });

  it('visitante vê a lista da divisão com o grupo da rodada e a seta', async () => {
    const { host } = await render({ doc: ladder(), uid: null });
    expect(text(host)).toContain('Escada de Padel do Clube');
    expect(text(host)).toContain('Liga em escada · Padel · 2027');
    expect(text(host)).toContain('Bruno Lima');
    expect(text(host)).toContain('Cat. B · Grupo 1');
    expect(text(host)).toContain('▲ 2');
    expect(text(host)).not.toContain('Dora Reis');
    expect(api.fetchRoundGroups).toHaveBeenCalledWith(LADDER_ID, 2);
  });

  it('troca de divisão e abre o histórico do atleta', async () => {
    const { host, detect } = await render({ doc: ladder(), uid: null });
    button(host, 'Feminino')!.click();
    await detect();
    expect(text(host)).toContain('Dora Reis');
    expect(text(host)).not.toContain('Bruno Lima');

    button(host, 'Masculino')!.click();
    await detect();
    button(host, 'Caio Rocha')!.click();
    await detect();
    expect(text(host)).toContain('Rodada 1');
    expect(text(host)).toContain('Grupo 1 · 1º do grupo');
  });

  it('filtra por categoria', async () => {
    const { host, detect } = await render({ doc: ladder(), uid: null });
    const chips = Array.from(host.querySelectorAll<HTMLButtonElement>('[aria-label="Categoria"] button'));
    chips.find((b) => b.textContent!.trim() === 'B')!.click();
    await detect();
    expect(text(host)).toContain('Caio Rocha');
    expect(text(host)).not.toContain('Bruno Lima');
  });

  it('atleta da lista se vê destacado e é levado ao app', async () => {
    const { host } = await render({ doc: ladder(), uid: 'u2' });
    expect(text(host)).toContain('Você no ranking');
    expect(text(host)).toContain('Grupo 1 da rodada');
    expect(text(host)).toContain('(você)');
    expect(host.querySelector('a[href="https://nexago.com.br/baixar"]')).not.toBeNull();
  });

  it('ranking aberto a novatos: visitante vai ao cadastro com volta para o ranking', async () => {
    const { host } = await render({ doc: ladder({ acceptsNewcomers: true }), uid: null });
    const navigate = spyOn(TestBed.inject(Router), 'navigate').and.resolveTo(true);
    button(host, 'Criar conta e entrar')!.click();
    expect(navigate).toHaveBeenCalledWith(['/cadastro'], {
      queryParams: { redirect: `/ranking-escada/${LADDER_ID}` },
    });
  });

  it('logado e fora da lista: entra como novato na divisão escolhida', async () => {
    const { host, detect } = await render({ doc: ladder({ acceptsNewcomers: true }), uid: 'novo' });
    api.join.and.resolveTo({ ladderId: LADDER_ID, newcomer: true });
    const radios = Array.from(host.querySelectorAll<HTMLButtonElement>('[aria-label="Divisão"][role="radiogroup"] button'));
    radios.find((b) => b.textContent!.includes('Feminino'))!.click();
    await detect();
    button(host, 'Entrar no ranking')!.click();
    await detect();
    expect(api.join).toHaveBeenCalledWith({ ladderId: LADDER_ID, divisionId: 'fem' });
    expect(text(host)).toContain('Você entrou no ranking');
  });

  it('sem novatos, não oferece entrar', async () => {
    const { host } = await render({ doc: ladder(), uid: 'novo' });
    expect(button(host, 'Entrar no ranking')).toBeUndefined();
  });

  it('ranking que não existe', async () => {
    const { host } = await render({ doc: null, uid: null });
    expect(text(host)).toContain('Ranking não encontrado');
  });
});
