import { Component, input, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import { OgKobPodioComponent } from '../podio/kob-podio.component';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { KobFasesComponent } from './kob-fases.component';
import { KOB_NAMES, kobBuilt, kobFinalMatch, kobGroup, kobSlotMatches, kobStageMatches, type KobResult } from './kob-fases.fixtures';
import { KobFasesGateway } from './kob-fases.gateway';

const FIRST_WINS: KobResult[] = [[21, 10], [21, 12], [21, 14]];
const DEAD_GROUP: KobResult[] = ['B', 'A', 'A'];
const A = kobGroup('A');
const B = kobGroup('B');
const done = [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, FIRST_WINS, 10)];
const dead = [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, DEAD_GROUP, 10)];
const bothDead = [...kobStageMatches(1, A, DEAD_GROUP), ...kobStageMatches(1, B, DEAD_GROUP, 10)];
const ROSTER = ['a1', 'b1', 'a4', 'b4'];

const refusal = (reason: string, extra: object = {}) => Object.assign(new Error('raw'), { code: 'functions/failed-precondition', details: { reason, ...extra } });

/** O pódio busca fotos no Firestore; aqui interessa só que ele recebe a categoria certa. */
@Component({ selector: 'og-kob-podio', template: '{{ category().id }}:{{ matches().length }}' })
class PodioStubComponent {
  readonly matches = input.required<readonly TournamentMatch[]>();
  readonly category = input.required<OrganizerTournamentCategory>();
}

class GatewayStub {
  readonly refreshed: string[] = [];
  claimRefresh(key: string): boolean {
    if (this.refreshed.includes(key)) return false;
    this.refreshed.push(key);
    return true;
  }
  athletes = jasmine.createSpy('athletes').and.resolveTo([...KOB_NAMES].map(([id, name]) => ({ id, name, photoUrl: null })));
  buildSecondStage = jasmine.createSpy('buildSecondStage').and.resolveTo({ qualified: [] });
  buildFinal = jasmine.createSpy('buildFinal').and.resolveTo({ finalists: [] });
}

class CtxStub {
  readonly matches = signal<TournamentMatch[]>([]);
  readonly tournaments = signal([{ id: 't1' }]);
  watchMatchesLive = jasmine.createSpy('watch').and.returnValue(() => undefined);
  reloadTournaments = jasmine.createSpy('reloadTournaments').and.resolveTo();
  selectTournament = jasmine.createSpy('selectTournament');
}

describe('KobFasesComponent', () => {
  let fixture: ComponentFixture<KobFasesComponent>;
  let gateway: GatewayStub;
  let ctx: CtxStub;
  const root = () => fixture.nativeElement as HTMLElement;
  const text = () => root().textContent!.replace(/\s+/g, ' ');
  const button = (label: string): HTMLButtonElement => {
    const found = [...root().querySelectorAll('button')].find((b) => (b.getAttribute('aria-label') ?? b.textContent!).trim().startsWith(label));
    if (!found) throw new Error(`sem botão "${label}" em: ${text()}`);
    return found;
  };
  const click = async (label: string) => {
    button(label).click();
    await settle();
  };
  const settle = async () => {
    await fixture.whenStable();
    await fixture.whenStable();
  };

  async function mount(matches: TournamentMatch[], kobOps: Partial<NonNullable<OrganizerTournamentCategory['kobOps']>> = {}, qualifiers = 4, groups = [A, B]): Promise<void> {
    gateway = new GatewayStub();
    ctx = new CtxStub();
    await TestBed.configureTestingModule({
      imports: [KobFasesComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: KobFasesGateway, useValue: gateway },
        { provide: ChaveamentoContextService, useValue: ctx },
      ],
    })
      .overrideComponent(KobFasesComponent, { remove: { imports: [OgKobPodioComponent] }, add: { imports: [PodioStubComponent] } })
      .compileComponents();
    fixture = TestBed.createComponent(KobFasesComponent);
    const config = { groupCount: groups.length, groupSize: 4, qualifiers, pointsPerWin: 3 };
    fixture.componentRef.setInput('tournamentId', 't1');
    fixture.componentRef.setInput('category', {
      id: 'c1', name: 'Feminino', gender: 'female', bracketFormat: 'king_of_beach', kobConfig: config,
      kobOps: { config, groups, builtStages: [], final: null, ...kobOps },
    } as unknown as OrganizerTournamentCategory);
    fixture.componentRef.setInput('matches', matches);
    await settle();
  }

  it('classificatória aberta leva aos jogos e não oferece gerar', async () => {
    await mount([...kobStageMatches(1, A, [[21, 10]]), ...kobStageMatches(1, B, [], 10), ...kobSlotMatches(4), kobFinalMatch(null)]);
    const link = [...root().querySelectorAll('a')].find((a) => a.textContent!.includes('Abrir jogos e placares'))!;
    expect(link.getAttribute('href')).toBe('/painel/eventos/t1/categorias/c1/jogos');
    expect(text()).not.toContain('Gerar segunda fase');
    expect(text()).toContain('Passaria como 1ª');
    expect(text()).toContain('1ª e 4ª classificadas');
    expect(ctx.watchMatchesLive).toHaveBeenCalledOnceWith('t1');
  });

  it('gera direto; com empate abre a ordem e reenvia a lista inteira', async () => {
    await mount([...dead, ...kobSlotMatches(4), kobFinalMatch(null)]);
    gateway.buildSecondStage.and.rejectWith(refusal('kob_cut_tie', { ties: [['b1', 'b2', 'b3']], proposed: ['a1', 'b1', 'b2', 'a4'] }));
    await click('Gerar segunda fase');
    expect(gateway.buildSecondStage).toHaveBeenCalledWith({ tournamentId: 't1', categoryId: 'c1', stage: 2 });
    const dialog = root().querySelector('[role="dialog"]')!;
    expect(dialog.textContent).toContain('Confirme a ordem do Grupo B');
    await click('Subir Gina Luz');
    expect((document.activeElement as HTMLElement).getAttribute('aria-label')).toBe('Subir Gina Luz');
    await click('Subir Gina Luz');
    expect(dialog.querySelector('[data-summary]')!.textContent).toContain('Ana Lima, Gina Luz, Eva Pinto e Dora Melo');
    gateway.buildSecondStage.and.resolveTo({ qualified: [] });
    await click('Confirmar ordem e gerar');
    expect(gateway.buildSecondStage.calls.mostRecent().args[0]).toEqual({ tournamentId: 't1', categoryId: 'c1', stage: 2, confirmedOrder: ['a1', 'b3', 'b1', 'a4'] });
    expect(root().querySelector('[role="dialog"]')).toBeNull();
  });

  it('ordem recusada mantém o diálogo com a mensagem do servidor', async () => {
    await mount([...dead, ...kobSlotMatches(4), kobFinalMatch(null)]);
    const tie = refusal('kob_cut_tie', { ties: [['b1', 'b2', 'b3']], proposed: ['a1', 'b1', 'b2', 'a4'] });
    gateway.buildSecondStage.and.rejectWith(Object.assign(tie, { message: 'Essa ordem não é possível com esta tabela.' }));
    await click('Gerar segunda fase');
    expect(root().querySelector('[role="alert"]')).toBeNull();
    await click('Confirmar ordem e gerar');
    expect(root().querySelector('[role="dialog"] [role="alert"]')!.textContent).toContain('Essa ordem não é possível com esta tabela.');
  });

  const bothTie = { ties: [['a1', 'b1', 'a2', 'b2', 'a3', 'b3']], proposed: ['a1', 'b1', 'a2', 'b2'] };
  const dialogText = () => root().querySelector('[role="dialog"]')!.textContent!.replace(/\s+/g, ' ');

  it('ordem impossível não é enviada, e o diálogo diz por quê', async () => {
    await mount([...bothDead, ...kobSlotMatches(4), kobFinalMatch(null)]);
    gateway.buildSecondStage.and.rejectWith(refusal('kob_cut_tie', bothTie));
    await click('Gerar segunda fase');
    const confirm = () => root().querySelector('[role="dialog"] [data-confirm]')!;
    expect(confirm().getAttribute('aria-disabled')).toBeNull();
    await click('Subir Bela Reis');
    expect(confirm().getAttribute('aria-disabled')).toBe('true');
    expect(dialogText()).toContain('Bela Reis não pode ficar na posição 2. Cada posição só pode ser trocada entre atletas empatadas na mesma colocação.');
    await click('Confirmar ordem e gerar');
    expect(gateway.buildSecondStage).toHaveBeenCalledTimes(1);
    await click('Descer Bela Reis');
    expect(confirm().getAttribute('aria-disabled')).toBeNull();
    expect(dialogText()).not.toContain('não pode ficar');
  });

  it('se o servidor recusar mesmo assim, a ordem montada fica', async () => {
    await mount([...bothDead, ...kobSlotMatches(4), kobFinalMatch(null)]);
    gateway.buildSecondStage.and.callFake(() => Promise.reject(Object.assign(refusal('kob_cut_tie', bothTie), { message: 'Há empate na última vaga.' })));
    await click('Gerar segunda fase');
    await click('Subir Eva Pinto');
    const summary = () => root().querySelector('[role="dialog"] [data-summary]')!.textContent;
    expect(summary()).toBe('Segunda fase com Eva Pinto, Ana Lima, Bela Reis e Fábia Cruz.');
    await click('Confirmar ordem e gerar');
    expect(dialogText()).toContain('Há empate na última vaga.');
    expect(summary()).toBe('Segunda fase com Eva Pinto, Ana Lima, Bela Reis e Fábia Cruz.');
  });

  it('empate que sumiu com o diálogo aberto fecha o diálogo e avisa', async () => {
    await mount([...dead, ...kobSlotMatches(4), kobFinalMatch(null)]);
    gateway.buildSecondStage.and.rejectWith(refusal('kob_cut_tie', { ties: [['b1', 'b2', 'b3']], proposed: ['a1', 'b1', 'b2', 'a4'] }));
    await click('Gerar segunda fase');
    gateway.buildSecondStage.and.rejectWith(refusal('kob_cut_tie', { ties: [], proposed: ['a1', 'b1', 'b2', 'a4'] }));
    await click('Confirmar ordem e gerar');
    expect(root().querySelector('[role="dialog"]')).toBeNull();
    expect(root().querySelector('[role="alert"]')!.textContent).toContain('A classificação mudou enquanto você confirmava.');
  });

  it('antes do primeiro jogo leva a refazer os grupos; depois não', async () => {
    const rest = [...kobStageMatches(1, B, [], 10), ...kobSlotMatches(4), kobFinalMatch(null)];
    await mount([...kobStageMatches(1, A, []), ...rest]);
    const link = () => [...root().querySelectorAll('a')].find((a) => a.textContent!.includes('Refazer grupos'));
    expect(link()!.getAttribute('href')).toBe('/painel/eventos/t1/categorias/c1/seeds');
    fixture.componentRef.setInput('matches', [...kobStageMatches(1, A, ['live']), ...rest]);
    await settle();
    expect(link()).toBeUndefined();
  });

  it('rever o desempate da segunda fase abre com a ordem atual e reenvia a nova', async () => {
    const roster = ['a1', 'b3', 'b1', 'a4'];
    await mount([...dead, ...kobStageMatches(2, { id: '2', teamIds: roster }, [], 50), kobFinalMatch(null)], { builtStages: [kobBuilt(2, roster)] });
    await click('Rever desempate');
    const summary = () => root().querySelector('[role="dialog"] [data-summary]')!.textContent;
    expect(summary()).toContain('Gina Luz');
    expect(summary()).not.toContain('Fábia Cruz');
    await click('Subir Fábia Cruz');
    await click('Confirmar ordem e gerar');
    const sent = gateway.buildSecondStage.calls.mostRecent().args[0].confirmedOrder as string[];
    expect(sent.filter((id) => id.startsWith('b'))).toEqual(['b3', 'b2']);
    expect(root().querySelector('[role="dialog"]')).toBeNull();
  });

  it('recusa comum vira mensagem amigável na tela', async () => {
    await mount([...done, ...kobSlotMatches(4), kobFinalMatch(null)]);
    gateway.buildSecondStage.and.rejectWith(refusal('kob_stage_incomplete'));
    await click('Gerar segunda fase');
    expect(root().querySelector('[role="alert"]')!.textContent).toContain('Ainda há jogos em aberto nesta fase.');
  });

  it('placar corrigido: regerar antes do primeiro jogo, só aviso depois', async () => {
    const wrong = ['a1', 'b1', 'a4', 'b2'];
    const stage2 = (results: KobResult[]) => [...done, ...kobStageMatches(2, { id: '2', teamIds: wrong }, results, 50), kobFinalMatch(null)];
    await mount(stage2([]), { builtStages: [kobBuilt(2, wrong)] });
    const alert = root().querySelector('[data-warning="kob-stage2-drift"]')!;
    expect(alert.getAttribute('role')).toBe('status');
    expect(alert.textContent).toContain('Hilda Sá');
    expect(alert.textContent).toContain('Fábia Cruz');
    await click('Regerar segunda fase');
    expect(gateway.buildSecondStage).toHaveBeenCalledTimes(1);
    fixture.componentRef.setInput('matches', stage2(['live']));
    await settle();
    expect(root().querySelector('[data-warning="kob-stage2-drift"] button')).toBeNull();
  });

  const stage2Done = [...done, ...kobStageMatches(2, { id: '2', teamIds: ROSTER }, FIRST_WINS, 50)];

  it('monta a final: o 1º escolhe antes, trocar limpa a 2ª, impedida não entra', async () => {
    await mount([...stage2Done, kobFinalMatch(null)], { builtStages: [kobBuilt(2, ROSTER)] });
    await click('Montar a final');
    const option = (id: string) => root().querySelector<HTMLButtonElement>(`[data-option="${id}"]`);
    const pickOption = async (id: string) => { option(id)!.click(); await settle(); };
    const summary = () => root().querySelector('[role="dialog"] [data-summary]')!.textContent;
    expect(option('a1')).toBeNull();
    expect(option('b4')!.getAttribute('aria-disabled')).toBe('true');
    expect(option('c1')!.textContent).toContain('Fora dos grupos');
    await pickOption('b4');
    expect(summary()).toBe('Falta a parceira de Ana Lima, que escolhe primeiro.');
    await pickOption('b1');
    expect(option('b1')!.textContent).toContain('Já é a parceira de Ana Lima');
    await pickOption('b1');
    expect(summary()).toBe('Falta a parceira de Hilda Sá.');
    await pickOption('c2');
    await click('Trocar parceira de Ana Lima');
    const search = root().querySelector<HTMLInputElement>('input[type="search"]')!;
    search.value = 'fabia';
    search.dispatchEvent(new Event('input'));
    await settle();
    expect(root().querySelectorAll('[data-option]').length).toBe(1);
    await pickOption('b2');
    expect(summary()).toBe('Falta a parceira de Hilda Sá.');
    await click('Confirmar final');
    expect(gateway.buildFinal).not.toHaveBeenCalled();
    await pickOption('a4');
    gateway.buildFinal.and.rejectWith(refusal('kob_invalid_partner'));
    await click('Confirmar final');
    expect(gateway.buildFinal).toHaveBeenCalledWith({ tournamentId: 't1', categoryId: 'c1', partners: ['b2', 'a4'] });
    expect(root().querySelector('[role="dialog"] [role="alert"]')!.textContent).toContain('Escolha uma atleta da categoria');
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
    await settle();
    expect(root().querySelector('[role="dialog"]')).toBeNull();
  });

  it('empate entre 2ª e 3ª: pede a ordem antes e manda junto com as parceiras', async () => {
    const tied = [...done, ...kobStageMatches(2, { id: '2', teamIds: ROSTER }, ['A', 'A', 'A'], 50), kobFinalMatch(null)];
    await mount(tied, { builtStages: [kobBuilt(2, ROSTER)] });
    await click('Montar a final');
    expect(root().querySelector('[role="dialog"]')!.textContent).toContain('Confirme quem vai à final');
    await click('Subir Dora Melo');
    await click('Confirmar ordem');
    for (const id of ['c1', 'c2']) {
      root().querySelector<HTMLButtonElement>(`[data-option="${id}"]`)!.click();
      await settle();
    }
    await click('Confirmar final');
    expect(gateway.buildFinal).toHaveBeenCalledWith({ tournamentId: 't1', categoryId: 'c1', partners: ['c1', 'c2'], confirmedOrder: ['a1', 'a4'] });
  });

  it('empate descoberto só na hora de confirmar: reordena e reenvia com as mesmas parceiras', async () => {
    await mount([...stage2Done, kobFinalMatch(null)], { builtStages: [kobBuilt(2, ROSTER)] });
    await click('Montar a final');
    for (const id of ['c1', 'c2']) {
      root().querySelector<HTMLButtonElement>(`[data-option="${id}"]`)!.click();
      await settle();
    }
    gateway.buildFinal.and.rejectWith(refusal('kob_cut_tie', { ties: [['b4', 'b1']], proposed: ['a1', 'b4'] }));
    await click('Confirmar final');
    gateway.buildFinal.and.resolveTo({ finalists: [] });
    await click('Confirmar ordem');
    expect(gateway.buildFinal.calls.mostRecent().args[0]).toEqual({ tournamentId: 't1', categoryId: 'c1', partners: ['c1', 'c2'], confirmedOrder: ['a1', 'b4'] });
    expect(root().querySelector('[role="dialog"]')).toBeNull();
  });

  const lineup = { A: ['a1', 'c1'] as [string, string], B: ['b4', 'c2'] as [string, string] };
  const finalOps = { builtStages: [kobBuilt(2, ROSTER)], final: { finalists: ['a1', 'b4'] as [string, string], partners: ['c1', 'c2'] as [string, string], third: 'b1' } };

  it('final montada oferece trocar as duplas já preenchidas', async () => {
    await mount([...stage2Done, kobFinalMatch(lineup)], finalOps);
    await click('Trocar duplas da final');
    expect(root().querySelector('[role="dialog"] [data-summary]')!.textContent).toBe('Ana Lima / Iara Nunes × Hilda Sá / Jô Prado.');
  });

  it('final montada tem atalho para o placar dela, antes e depois do jogo', async () => {
    const scoreLink = () => root().querySelector<HTMLAnchorElement>('og-kob-final-card a.score-link')!;
    await mount([...stage2Done, kobFinalMatch(lineup)], finalOps);
    expect(scoreLink().textContent!.trim()).toBe('Lançar placar');
    expect(scoreLink().getAttribute('href')).toBe('/painel/eventos/t1/categorias/c1/placar/final');
    fixture.componentRef.setInput('matches', [...stage2Done, kobFinalMatch(lineup, [21, 18])]);
    await settle();
    expect(scoreLink().textContent!.trim()).toBe('Placar');
  });

  it('rever o desempate da final reenvia com as mesmas parceiras', async () => {
    const tied = kobStageMatches(2, { id: '2', teamIds: ROSTER }, ['A', 'A', 'A'], 50);
    const built = { A: ['a1', 'c1'] as [string, string], B: ['a4', 'c2'] as [string, string] };
    await mount([...done, ...tied, kobFinalMatch(built)], { builtStages: [kobBuilt(2, ROSTER)], final: { finalists: ['a1', 'a4'], partners: ['c1', 'c2'], third: 'b1' } });
    await click('Rever desempate');
    expect(root().querySelector('[role="dialog"] [data-summary]')!.textContent).toBe('Final com Ana Lima e Dora Melo.');
    await click('Confirmar ordem');
    expect(gateway.buildFinal).toHaveBeenCalledWith({ tournamentId: 't1', categoryId: 'c1', partners: ['c1', 'c2'], confirmedOrder: ['a1', 'a4'] });
  });

  it('parceira recusada depois do desempate volta à escolha da final com a mensagem', async () => {
    await mount([...stage2Done, kobFinalMatch(null)], { builtStages: [kobBuilt(2, ROSTER)] });
    await click('Montar a final');
    for (const id of ['c1', 'c2']) {
      root().querySelector<HTMLButtonElement>(`[data-option="${id}"]`)!.click();
      await settle();
    }
    gateway.buildFinal.and.rejectWith(refusal('kob_cut_tie', { ties: [['b4', 'b1']], proposed: ['a1', 'b4'] }));
    await click('Confirmar final');
    gateway.buildFinal.and.rejectWith(refusal('kob_invalid_partner'));
    await click('Confirmar ordem');
    expect(dialogText()).toContain('Montar a final');
    expect(root().querySelector('[role="dialog"] [role="alert"]')!.textContent).toContain('Escolha uma atleta da categoria');
    gateway.buildFinal.and.resolveTo({ finalists: [] });
    await click('Confirmar final');
    expect(gateway.buildFinal.calls.mostRecent().args[0]).toEqual({ tournamentId: 't1', categoryId: 'c1', partners: ['c1', 'c2'], confirmedOrder: ['a1', 'b4'] });
  });

  it('trocar a parceira leva o foco à lista de escolha', async () => {
    await mount([...stage2Done, kobFinalMatch(lineup)], finalOps);
    await click('Trocar duplas da final');
    button('Trocar parceira de Hilda Sá').focus();
    await click('Trocar parceira de Hilda Sá');
    expect((document.activeElement as HTMLElement).dataset['option']).toBe('c2');
  });

  it('jogo reaberto com a final montada vira aviso com link para os jogos', async () => {
    const reopened = stage2Done.map((m, i) => (i === stage2Done.length - 1 ? { ...m, status: 'scheduled' as const, winnerSide: null, sets: [] } : m));
    await mount([...reopened, kobFinalMatch(lineup)], finalOps);
    expect(text()).toContain('Há 1 jogo em aberto na segunda fase');
    expect(text()).not.toContain('Trocar duplas da final');
    expect([...root().querySelectorAll('a')].some((a) => a.getAttribute('href') === '/painel/eventos/t1/categorias/c1/jogos' && a.textContent!.includes('Abrir jogos'))).toBeTrue();
  });

  it('grupos gerados em outra aba pedem a releitura do torneio', async () => {
    await mount([...done, ...kobSlotMatches(4), kobFinalMatch(null)], { groups: [] });
    expect(ctx.reloadTournaments).toHaveBeenCalledTimes(1);
  });

  it('final encerrada mostra o pódio e o aviso de quem venceu', async () => {
    await mount([...stage2Done, kobFinalMatch(lineup, [21, 19])], finalOps);
    expect(root().querySelector('og-kob-podio')!.textContent).toBe('c1:10');
    expect(text()).toContain('Ana Lima é a Rainha da Praia');
    expect(text()).toContain('Tabelas fechadas, para conferência.');
  });

  it('sem segunda fase, a final sai do grupo único', async () => {
    await mount([...kobStageMatches(1, A, FIRST_WINS), kobFinalMatch(null)], {}, 0, [A]);
    expect(text()).not.toContain('Segunda fase');
    await click('Montar a final');
    expect(root().querySelector('[role="dialog"]')!.textContent).toContain('1ª do Grupo único');
  });

  it('partidas à frente do torneio em memória pedem uma releitura só', async () => {
    await mount([...done, ...kobStageMatches(2, { id: '2', teamIds: ROSTER }, [], 50), kobFinalMatch(null)]);
    expect(ctx.reloadTournaments).toHaveBeenCalledTimes(1);
  });
});
