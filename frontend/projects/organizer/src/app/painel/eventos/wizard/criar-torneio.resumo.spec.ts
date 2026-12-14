import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import { emptyCategoryDraft, emptyTournamentDraft, type TournamentCategoryDraft } from '../../data/tournament-create.model';
import { CriarTorneioComponent } from './criar-torneio.component';

describe('CriarTorneioComponent · resumo do construtor de categoria', () => {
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
  const component = () => fixture.componentInstance;

  async function render(): Promise<void> {
    fixture.detectChanges();
    await fixture.whenStable();
  }

  async function openBuilder(patch: Partial<TournamentCategoryDraft> = {}): Promise<void> {
    const category = { ...emptyCategoryDraft('c1'), name: 'Masculino Iniciante 2', spots: 24, teamsPerGroup: 6, ...patch };
    component()['draft'].set({ ...emptyTournamentDraft(), defaultPriceCents: 17000, categories: [category] });
    component()['openCategoriaBuilder']('c1');
    await render();
  }

  const resumo = () => root().querySelector<HTMLElement>('og-categoria-resumo')!;
  const resumoButton = (label: string) =>
    [...resumo().querySelectorAll<HTMLButtonElement>('button')].find((b) => b.textContent?.includes(label))!;

  it('mostra nome, estrutura prevista e receita máxima da categoria em edição', async () => {
    await openBuilder();

    const text = resumo().textContent ?? '';
    expect(text).toContain('Masculino Iniciante 2');
    expect(text).toContain('4 grupos de 6 duplas');
    expect(text).toContain('Quartas → Semifinais → Final');
    expect(text.replace(/\s/g, ' ')).toContain('R$ 4.080,00');
  });

  it('"Salvar e criar outra" grava a categoria e reabre o construtor zerado', async () => {
    await openBuilder();

    resumoButton('Salvar e criar outra').click();
    await render();

    expect(component()['draft']().categories.map((c) => c.id)).toEqual(['c1']);
    expect(component()['subView']()).toBe('categoria');
    expect(component()['cat']().id).not.toBe('c1');
    expect(component()['cat']().name).toBe('');
    expect(root().querySelector('.og-banner')?.textContent).toContain('Masculino Iniciante 2');
  });

  it('"Salvar categoria" do resumo grava e volta para a lista', async () => {
    await openBuilder({ name: 'Renomeada' });

    resumoButton('Salvar categoria').click();
    await render();

    expect(component()['subView']()).toBeNull();
    expect(component()['draft']().categories[0]!.name).toBe('Renomeada');
  });

  it('formato "em breve" aparece mas não pode ser escolhido', async () => {
    await openBuilder();
    const soon = [...root().querySelectorAll<HTMLElement>('og-radio-row')].find((r) => r.textContent?.includes('Todos contra todos'))!;

    soon.click();
    await render();

    expect(component()['cat']().bracketSystem).toBe('groupsThenKnockout');
    expect(soon.getAttribute('aria-disabled')).toBe('true');
  });
});
