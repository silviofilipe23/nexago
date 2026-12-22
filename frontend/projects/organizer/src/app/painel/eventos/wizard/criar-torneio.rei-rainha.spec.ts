import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import {
  emptyCategoryDraft,
  emptyTournamentDraft,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
} from '../../data/tournament-create.model';
import { CriarTorneioComponent } from './criar-torneio.component';
import { selectBracketSystem } from './kob-categoria';

describe('CriarTorneioComponent · Rei/Rainha da Praia', () => {
  let fixture: ComponentFixture<CriarTorneioComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [CriarTorneioComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: AuthService, useValue: { user: () => null } },
        { provide: BrLocationsService, useValue: { states: BR_STATES, loaded: () => true, citiesFor: () => [] } },
      ],
    }).compileComponents();
    fixture = TestBed.createComponent(CriarTorneioComponent);
  });

  const root = () => fixture.nativeElement as HTMLElement;
  const cat = () => fixture.componentInstance['cat']();
  const text = () => root().textContent ?? '';
  const radio = (label: string) =>
    [...root().querySelectorAll<HTMLElement>('og-radio-row')].find((r) => r.querySelector('.og-radio-title')?.textContent === label)!;
  const chip = (label: string) => [...root().querySelectorAll<HTMLElement>('.og-select-chip')].find((c) => c.textContent?.trim() === label)!;
  const button = (name: string) => root().querySelector<HTMLButtonElement>(`og-kob-config-card button[aria-label="${name}"]`)!;
  const saveButton = () => root().querySelector<HTMLButtonElement>('og-categoria-resumo .og-mini-btn-primary')!;

  async function render(): Promise<void> {
    fixture.detectChanges();
    await fixture.whenStable();
  }

  async function tap(el: HTMLElement): Promise<void> {
    el.click();
    await render();
  }

  async function open(category: TournamentCategoryDraft, opts: { saved?: boolean; draft?: Partial<TournamentCreateDraft> } = {}): Promise<void> {
    const component = fixture.componentInstance;
    component['draft'].set({ ...emptyTournamentDraft(), ...opts.draft, categories: [category] });
    if (opts.saved) component['rememberSavedBrackets']([category]);
    component['openCategoriaBuilder']('c1');
    await render();
  }

  const newCategory = (): TournamentCategoryDraft => ({ ...emptyCategoryDraft('c1'), gender: 'female' });
  const kobCategory = (): TournamentCategoryDraft => selectBracketSystem(newCategory(), 'kingOfBeach');

  it('escolher o formato troca disputa, vagas, nome sugerido e abre a configuração', async () => {
    await open(newCategory());
    await tap(radio('Rei/Rainha da Praia'));

    expect(cat().bracketSystem).toBe('kingOfBeach');
    expect(cat().dispute).toBe('individual');
    expect(root().querySelector('og-kob-config-card')).not.toBeNull();
    expect(root().querySelector('og-categoria-resumo h2')?.textContent).toBe('Rainha da Praia');
    expect(root().querySelector('og-categoria-resumo')?.textContent).toContain('8 (2 × 4)');
    expect(text()).toContain('Definida pelo formato. A inscrição é de uma pessoa só.');
    expect(text()).toContain('Depois de salvar, o formato não muda.');
    expect(text()).not.toContain('Final em MD5');
    expect(text()).not.toMatch(/\bkob\b/i);
  });

  it('categoria com chave publicada não oferece remover, e a tela diz por quê', async () => {
    const component = fixture.componentInstance;
    component['draft'].set({ ...emptyTournamentDraft(), categories: [kobCategory(), { ...newCategory(), id: 'c2' }] });
    component['bracketCategoryIds'].set(new Set(['c1']));
    component['step'].set('categories');
    await render();

    const cards = [...root().querySelectorAll('og-category-card')];
    expect(cards.length).toBe(2);
    expect(cards[0]!.querySelector('.og-category-card-remove')).toBeNull();
    expect(cards[1]!.querySelector('.og-category-card-remove')).not.toBeNull();
    expect(text()).toContain('Categoria com chave publicada não pode ser removida');
  });

  it('torneio só de Rei/Rainha não fala de dupla nas regras de vagas; com outra categoria, fala', async () => {
    const component = fixture.componentInstance;
    component['draft'].set({ ...emptyTournamentDraft(), registrationHoldEnabled: true, categories: [kobCategory()] });
    component['step'].set('registration');
    await render();
    expect(text()).not.toContain('Exigir dupla já formada');
    expect(text()).not.toContain('duplas');
    expect(text()).toContain('O relógio começa na inscrição.');

    component['draft'].update((d) => ({ ...d, categories: [...d.categories, { ...newCategory(), id: 'c2' }] }));
    await render();
    expect(text()).toContain('Exigir dupla já formada');
    expect(text()).toContain('O relógio começa quando a dupla fecha');
  });

  it('os seletores mudam as vagas e avisam do rodízio parcial', async () => {
    await open(kobCategory());
    await tap(button('Mais grupos'));
    expect(cat().spots).toBe(12);
    expect(root().querySelector('og-kob-plano')?.textContent).toContain('Passam as três 1ªs e a melhor 2ª');
    await tap(button('Mais atletas por grupo'));
    await tap(button('Mais atletas por grupo'));
    expect(cat().spots).toBe(18);
    expect(text()).toContain('Com 6 ou 7 atletas no grupo');
  });

  it('com um grupo, oferece ficar sem segunda fase', async () => {
    await open(kobCategory());
    expect(button('Remover segunda fase')).toBeNull();
    await tap(button('Menos grupos'));
    expect(cat().kob.qualifiers).toBe(0);
    expect(text()).toContain('não há segunda fase');
    expect(button('Menos grupos').getAttribute('aria-disabled')).toBe('true');
  });

  it('monta o torneio de 25 atletas em três fases, cada uma com o seu placar', async () => {
    await open({ ...kobCategory(), kob: { groupCount: 5, groupSize: 5, qualifiers: 4, pointsPerWin: 3 } });
    for (let i = 0; i < 6; i++) await tap(button('Mais classificados para a segunda fase'));
    expect(text()).toContain('Divisão: 5 · 5');
    const add = [...root().querySelectorAll<HTMLButtonElement>('og-kob-fases-editor button')].find((b) => b.textContent!.includes('Adicionar fase'))!;
    await tap(add);
    await tap(button('Menos classificados para a terceira fase'));
    expect(cat().kob).toEqual({
      groupCount: 5, groupSize: 5, qualifiers: 10, pointsPerWin: 3,
      stages: [{ groupCount: 2, qualifiers: 4 }, { groupCount: 1, qualifiers: 2 }],
    });
    const finalChips = root().querySelector('[aria-labelledby="kob-placar-final"]')!;
    await tap([...finalChips.querySelectorAll('button')].find((b) => b.textContent!.includes('Melhor de 3'))!);
    const lastPhase = root().querySelector('[aria-labelledby="kob-placar-3"]')!;
    await tap([...lastPhase.querySelectorAll('button')].find((b) => b.textContent!.includes('Set único'))!);
    expect(cat().kob.finalScoring?.bestOf).toBe(3);
    expect(cat().kob.stages![1]!.scoring?.bestOf).toBe(1);
    await tap([...lastPhase.querySelectorAll('button')].find((b) => b.textContent!.includes('O da categoria'))!);
    expect(cat().kob.stages).toEqual([{ groupCount: 2, qualifiers: 4 }, { groupCount: 1, qualifiers: 2 }]);
    expect(text()).toContain('39');
  });

  it('Misto fica à mostra, desabilitado e com o motivo', async () => {
    await open(kobCategory());
    expect(chip('Misto').getAttribute('aria-disabled')).toBe('true');
    await tap(chip('Misto'));
    expect(cat().gender).toBe('female');
    expect(text()).toContain('Rei/Rainha da Praia não tem categoria mista.');
  });

  it('config inválida mostra a mensagem e bloqueia o salvar', async () => {
    await open({ ...kobCategory(), kob: { groupCount: 2, groupSize: 9, qualifiers: 4, pointsPerWin: 3 } });
    expect(root().querySelector('og-kob-config-card .error')?.textContent).toContain('de 4 a 8 atletas');
    expect(saveButton().disabled).toBeTrue();
  });

  it('categoria nova pode sair do formato e volta para dupla', async () => {
    await open(kobCategory());
    await tap(radio('Mata-mata (chave simples)'));
    expect(cat().bracketSystem).toBe('singleElimination');
    expect(cat().dispute).toBe('dupla');
  });

  it('salva como Rei/Rainha não troca de formato, mesmo em rascunho', async () => {
    await open(kobCategory(), { saved: true });
    const other = radio('Mata-mata (chave simples)');
    expect(other.getAttribute('aria-disabled')).toBe('true');
    await tap(other);
    expect(cat().bracketSystem).toBe('kingOfBeach');
    expect(root().querySelector('[role="note"]')?.textContent).toContain('exclua a categoria e crie outra');
  });

  it('salva em outro formato não vira Rei/Rainha, mas troca entre os demais', async () => {
    await open(newCategory(), { saved: true });
    const rei = radio('Rei/Rainha da Praia');
    expect(rei.textContent).toContain('só em categoria nova');
    await tap(rei);
    expect(cat().bracketSystem).toBe('groupsThenKnockout');
    await tap(radio('Dupla eliminatória'));
    expect(cat().bracketSystem).toBe('doubleElimination');
  });

  it('esporte que o painel não conhece não oferece o formato', async () => {
    await open(newCategory(), { draft: { sportRaw: 'pickleball' } });
    expect(radio('Rei/Rainha da Praia')).toBeUndefined();
  });
});
