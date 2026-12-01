import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import {
  emptyCategoryDraft,
  emptyTournamentDraft,
  type CategoryQualifyDraft,
  type TournamentCategoryDraft,
} from '../../data/tournament-create.model';
import { CriarTorneioComponent } from './criar-torneio.component';

const QUALIFY: CategoryQualifyDraft = {
  categoryId: 'q1',
  spots: 4,
  capacity: 16,
  priceCents: 5000,
  startsAt: null,
  promotedCount: 0,
  locked: false,
};

describe('CriarTorneioComponent · card Qualify', () => {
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

  async function render(): Promise<void> {
    fixture.detectChanges();
    await fixture.whenStable();
  }

  async function openBuilder(
    patch: Partial<TournamentCategoryDraft>,
    draftPatch: { protectedQualifyCategoryIds?: string[]; defaultPriceCents?: number } = {},
  ): Promise<void> {
    const category = { ...emptyCategoryDraft('c1'), bracketSystem: 'singleElimination' as const, spots: 12, ...patch };
    const component = fixture.componentInstance;
    component['draft'].set({ ...emptyTournamentDraft(), ...draftPatch, categories: [category] });
    component['openCategoriaBuilder']('c1');
    await render();
  }

  const toggleRow = () => root().querySelector<HTMLElement>('og-qualify-card og-toggle-row');
  const steppers = () => [...root().querySelectorAll<HTMLElement>('og-qualify-card og-stepper-static')];
  const saveButton = () => root().querySelector<HTMLButtonElement>('og-wizard-shell .og-mini-btn-primary');

  it('não mostra o card com King of the Court', async () => {
    await openBuilder({ bracketSystem: 'kingOfCourt' });
    expect(root().querySelector('og-qualify-card')).toBeNull();
  });

  it('ligar o alternador cria o qualify com os padrões e o preço da principal', async () => {
    await openBuilder({ useDefaultPrice: false, priceCents: 8000 });
    toggleRow()!.click();
    await render();

    const q = cat().qualify!;
    expect(q.spots).toBe(4);
    expect(q.capacity).toBe(16);
    expect(q.priceCents).toBe(8000);
    expect(q.startsAt).toBeNull();
    expect(q.categoryId).toMatch(/^\d+$/);
    expect(text()).toContain('Vagas diretas');
  });

  it('usa o preço padrão do torneio quando a categoria segue o padrão', async () => {
    await openBuilder({ useDefaultPrice: true, priceCents: 1 }, { defaultPriceCents: 12000 });
    toggleRow()!.click();
    await render();
    expect(cat().qualify!.priceCents).toBe(12000);
  });

  it('resume a chave principal com vagas diretas + vagas via qualify', async () => {
    await openBuilder({ qualify: QUALIFY });
    expect(text()).toContain('Chave principal com até 16 equipes');
  });

  it('desligar o alternador remove o qualify e volta o rótulo "Vagas"', async () => {
    await openBuilder({ qualify: QUALIFY });
    toggleRow()!.click();
    await render();
    expect(cat().qualify).toBeNull();
    expect(text()).not.toContain('Vagas diretas');
  });

  it('com a chave publicada, vagas e limite ficam desabilitados', async () => {
    await openBuilder({ qualify: { ...QUALIFY, locked: true } });
    const [spots, capacity] = steppers();
    expect(spots.querySelector('.og-stepper')!.getAttribute('aria-disabled')).toBe('true');
    expect(capacity.querySelector('.og-stepper')!.getAttribute('aria-disabled')).toBe('true');
    spots.querySelectorAll<HTMLElement>('.og-stepper-btn')[1].click();
    await render();
    expect(cat().qualify!.spots).toBe(4);
    expect(text()).toContain('A chave do qualify já foi publicada.');
  });

  it('com qualify protegido, o alternador fica desabilitado e não desliga', async () => {
    await openBuilder({ qualify: QUALIFY }, { protectedQualifyCategoryIds: ['q1'] });
    expect(toggleRow()!.getAttribute('aria-disabled')).toBe('true');
    expect(text()).toContain('O qualify já tem inscritos.');
    toggleRow()!.click();
    await render();
    expect(cat().qualify).not.toBeNull();
  });

  it('mostra o erro do qualify e bloqueia o salvar da categoria', async () => {
    await openBuilder({ qualify: { ...QUALIFY, capacity: 4 } });
    expect(text()).toContain('O limite do qualify precisa ser maior que as vagas em disputa.');
    expect(saveButton()!.disabled).toBeTrue();
  });

  it('sem erro de qualify o salvar da categoria fica habilitado', async () => {
    await openBuilder({ qualify: QUALIFY });
    expect(saveButton()!.disabled).toBeFalse();
  });

  const radio = (label: string) =>
    [...root().querySelectorAll<HTMLElement>('og-radio-row')].find((r) => r.textContent?.includes(label))!;

  it('com qualify protegido, trocar para formato sem qualify é recusado e o qualify fica', async () => {
    await openBuilder({ qualify: QUALIFY }, { protectedQualifyCategoryIds: ['q1'] });
    radio('King of the Court').click();
    await render();
    expect(cat().bracketSystem).toBe('singleElimination');
    expect(cat().qualify).not.toBeNull();
    expect(radio('King of the Court').getAttribute('aria-disabled')).toBe('true');
  });

  it('com qualify sem proteção, trocar para formato sem qualify limpa o qualify', async () => {
    await openBuilder({ qualify: QUALIFY });
    radio('King of the Court').click();
    await render();
    expect(cat().bracketSystem).toBe('kingOfCourt');
    expect(cat().qualify).toBeNull();
  });

  it('início do qualify fora do período do torneio mostra erro e bloqueia o salvar', async () => {
    await openBuilder({ qualify: { ...QUALIFY, startsAt: new Date(2030, 0, 20, 9, 0) } });
    fixture.componentInstance['draft'].update((d) => ({ ...d, startAt: new Date(2030, 0, 10), endAt: new Date(2030, 0, 11) }));
    await render();
    expect(text()).toContain('O início do qualify precisa estar entre 10/01 e 11/01');
    expect(saveButton()!.disabled).toBeTrue();
  });

  it('"Remover horário" limpa o início do qualify', async () => {
    await openBuilder({ qualify: { ...QUALIFY, startsAt: new Date(2030, 0, 10, 9, 0) } });
    const btn = [...root().querySelectorAll<HTMLButtonElement>('og-qualify-card button')].find((b) => b.textContent?.includes('Remover horário'))!;
    btn.click();
    await render();
    expect(cat().qualify!.startsAt).toBeNull();
  });

  const feeInput = () => root().querySelector<HTMLInputElement>('og-qualify-card .og-brl-input input')!;

  it('digitar a taxa "12,5" mantém o texto digitado', async () => {
    await openBuilder({ qualify: QUALIFY });
    const input = feeInput();
    input.value = '12,5';
    input.dispatchEvent(new Event('input'));
    await render();
    expect(feeInput().value).toBe('12,5');
    expect(cat().qualify!.priceCents).toBe(1250);
  });

  it('trocar para outro qualify (outro id) descarta o texto digitado da taxa', async () => {
    await openBuilder({ qualify: QUALIFY });
    feeInput().value = '12,5';
    feeInput().dispatchEvent(new Event('input'));
    await render();
    fixture.componentInstance['patchCat']({ qualify: { ...QUALIFY, categoryId: 'q2', priceCents: 7000 } });
    await render();
    expect(feeInput().value).toBe('70,00');
  });
});
