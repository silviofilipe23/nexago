import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import {
  emptyCategoryDraft,
  emptyTournamentDraft,
  type TournamentCategoryDraft,
} from '../../data/tournament-create.model';
import { CriarTorneioComponent } from './criar-torneio.component';

/** "Classificação para o mata-mata" no editor de categoria: por grupo (como sempre) ou as K
 *  melhores campanhas da classificação geral. Os testes olham os chips que o organizador vê e o
 *  `overallQualifiers` que vai ser gravado (0 = por grupo). */
describe('CriarTorneioComponent · classificação para o mata-mata', () => {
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

  async function render(): Promise<void> {
    fixture.detectChanges();
    await fixture.whenStable();
  }

  async function openBuilder(categories: TournamentCategoryDraft[], id: string | null): Promise<void> {
    const component = fixture.componentInstance;
    component['draft'].set({ ...emptyTournamentDraft(), categories });
    component['openCategoriaBuilder'](id);
    await render();
  }

  function chips(fieldLabel: string): HTMLElement[] {
    const field = (fixture.nativeElement as HTMLElement).querySelector(`og-form-field[label="${fieldLabel}"]`);
    return field ? [...field.querySelectorAll<HTMLElement>('.og-select-chip')] : [];
  }

  function activeChip(fieldLabel: string): string | undefined {
    return chips(fieldLabel).find((c) => c.classList.contains('active'))?.textContent?.trim();
  }

  async function tap(fieldLabel: string, text: string): Promise<void> {
    const chip = chips(fieldLabel).find((c) => c.textContent?.trim() === text);
    expect(chip).withContext(`chip "${text}" em "${fieldLabel}"`).toBeDefined();
    chip!.click();
    await render();
  }

  const cat = () => fixture.componentInstance['cat']();
  const text = () => (fixture.nativeElement as HTMLElement).textContent ?? '';
  const fieldLabels = () => [...(fixture.nativeElement as HTMLElement).querySelectorAll('.og-field-label')].map((l) => l.textContent?.trim());

  const MODE = 'Classificação para o mata-mata';
  const TOTAL = 'Classificam no total';

  it('categoria nova nasce "Por grupo", com o stepper de sempre', async () => {
    await openBuilder([], null);
    expect(chips(MODE).map((c) => c.textContent?.trim())).toEqual(['Por grupo', 'Melhores campanhas', 'Por grupo + melhores colocados']);
    expect(activeChip(MODE)).toBe('Por grupo');
    expect(fieldLabels()).toContain('Classificam');
    expect(chips(TOTAL).length).toBe(0);
    expect(cat().overallQualifiers).toBe(0);
  });

  it('"Melhores campanhas" troca o stepper pelos totais e parte da metade das vagas', async () => {
    await openBuilder([], null);
    await tap(MODE, 'Melhores campanhas');
    expect(activeChip(MODE)).toBe('Melhores campanhas');
    expect(chips(TOTAL).map((c) => c.textContent?.trim())).toEqual(['4', '8', '16', '32']);
    // 16 vagas por padrão: as 8 melhores.
    expect(cat().overallQualifiers).toBe(8);
    expect(activeChip(TOTAL)).toBe('8');
    expect(fieldLabels()).not.toContain('Classificam');
    expect(text()).toContain('As 8 melhores campanhas entre todos os grupos avançam; os confrontos seguem a ordem da campanha (1ª × 8ª…).');
  });

  it('o total escolhido é o que vai ser gravado, sem perder o "por grupo" de compatibilidade', async () => {
    await openBuilder([], null);
    await tap(MODE, 'Melhores campanhas');
    await tap(TOTAL, '16');
    expect(cat().overallQualifiers).toBe(16);
    expect(cat().qualifiersPerGroup).toBe(2);
    expect(text()).toContain('As 16 melhores campanhas');
  });

  it('total maior que as vagas da categoria: avisa', async () => {
    await openBuilder([], null);
    await tap(MODE, 'Melhores campanhas');
    expect(text()).not.toContain('menos que as');
    await tap(TOTAL, '32');
    expect(text()).toContain('A categoria tem 16 vagas, menos que as 32 melhores campanhas: aumente as vagas ou escolha um total menor.');
  });

  it('voltar para "Por grupo" zera o total e devolve o stepper', async () => {
    await openBuilder([], null);
    await tap(MODE, 'Melhores campanhas');
    await tap(MODE, 'Por grupo');
    expect(cat().overallQualifiers).toBe(0);
    expect(fieldLabels()).toContain('Classificam');
    expect(chips(TOTAL).length).toBe(0);
    expect(text()).not.toContain('melhores campanhas entre todos os grupos');
  });

  it('categoria salva com 16 melhores campanhas reabre assim', async () => {
    await openBuilder([{ ...emptyCategoryDraft('c1'), name: 'Open', spots: 36, overallQualifiers: 16 }], 'c1');
    expect(activeChip(MODE)).toBe('Melhores campanhas');
    expect(activeChip(TOTAL)).toBe('16');
  });

  it('formato sem fase de grupos não mostra a escolha', async () => {
    await openBuilder([{ ...emptyCategoryDraft('c1'), name: 'Open', bracketSystem: 'singleElimination' }], 'c1');
    expect(chips(MODE).length).toBe(0);
    expect(chips(TOTAL).length).toBe(0);
  });
  describe('por grupo + melhores colocados', () => {
    const EXTRA = 'Vagas no mata-mata';
    const MODE_EXTRA = 'Por grupo + melhores colocados';
    const open36 = () => openBuilder([{ ...emptyCategoryDraft('c1'), name: 'Open', spots: 36, teamsPerGroup: 6, qualifiersPerGroup: 2 }], 'c1');

    it('só oferece o que fecha a chave nas vagas da categoria e parte do mesmo N', async () => {
      await open36();
      await tap(MODE, MODE_EXTRA);
      expect(activeChip(MODE)).toBe(MODE_EXTRA);
      expect(chips(EXTRA).map((c) => c.textContent?.trim())).toEqual(['1 por grupo + 2 melhores 2ºs', '2 por grupo + 4 melhores 3ºs']);
      expect(activeChip(EXTRA)).toBe('2 por grupo + 4 melhores 3ºs');
      // Gravado como o servidor lê: Q = N + 1.
      expect(cat().qualifiersPerGroup).toBe(3);
      expect(cat().extraQualifiers).toBe(4);
      expect(cat().overallQualifiers).toBe(0);
      expect(fieldLabels()).not.toContain('Classificam');
      expect(text()).toContain('Os 2 primeiros de cada grupo passam direto; os 4 melhores 3ºs colocados entre os grupos também avançam');
    });

    it('escolher outra combinação grava Q e X', async () => {
      await open36();
      await tap(MODE, MODE_EXTRA);
      await tap(EXTRA, '1 por grupo + 2 melhores 2ºs');
      expect(cat().qualifiersPerGroup).toBe(2);
      expect(cat().extraQualifiers).toBe(2);
    });

    it('voltar para "Por grupo" zera X e devolve o N ao stepper', async () => {
      await open36();
      await tap(MODE, MODE_EXTRA);
      await tap(MODE, 'Por grupo');
      expect(cat().extraQualifiers).toBe(0);
      expect(cat().qualifiersPerGroup).toBe(2);
      expect(fieldLabels()).toContain('Classificam');
    });

    it('"Melhores campanhas" desliga as vagas extras', async () => {
      await open36();
      await tap(MODE, MODE_EXTRA);
      await tap(MODE, 'Melhores campanhas');
      expect(cat().extraQualifiers).toBe(0);
      expect(cat().overallQualifiers).toBeGreaterThan(0);
      expect(cat().qualifiersPerGroup).toBe(2);
    });

    it('sem combinação que feche: avisa e não grava nada', async () => {
      await openBuilder([{ ...emptyCategoryDraft('c1'), name: 'Open', spots: 8, teamsPerGroup: 4, qualifiersPerGroup: 2 }], 'c1');
      await tap(MODE, MODE_EXTRA);
      expect(activeChip(MODE)).toBe(MODE_EXTRA);
      expect(chips(EXTRA).length).toBe(0);
      expect(cat().extraQualifiers).toBe(0);
      expect(text()).toContain('Com 8 vagas em grupos de 4, nenhuma combinação fecha o mata-mata sem folgas');
    });

    it('categoria salva com vagas extras reabre assim', async () => {
      await openBuilder([{ ...emptyCategoryDraft('c1'), name: 'Open', spots: 36, teamsPerGroup: 6, qualifiersPerGroup: 3, extraQualifiers: 4 }], 'c1');
      expect(activeChip(MODE)).toBe(MODE_EXTRA);
      expect(activeChip(EXTRA)).toBe('2 por grupo + 4 melhores 3ºs');
    });
  });
});
