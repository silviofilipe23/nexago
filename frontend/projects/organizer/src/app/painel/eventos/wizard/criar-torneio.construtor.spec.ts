import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import { emptyCategoryDraft, emptyTournamentDraft, type TournamentCategoryDraft } from '../../data/tournament-create.model';
import { CriarTorneioComponent } from './criar-torneio.component';

/** Construtor de categoria redesenhado: grupos à esquerda, a categoria ao vivo à direita, título
 *  em português e formato "em breve" que não deixa ser escolhido. */
describe('CriarTorneioComponent · construtor de categoria', () => {
  let fixture: ComponentFixture<CriarTorneioComponent>;
  const root = () => fixture.nativeElement as HTMLElement;
  const cat = () => fixture.componentInstance['cat']();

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

  async function openBuilder(categories: TournamentCategoryDraft[], id: string | null, defaultPriceCents = 12000): Promise<void> {
    const component = fixture.componentInstance;
    component['draft'].set({ ...emptyTournamentDraft(), defaultPriceCents, categories });
    component['openCategoriaBuilder'](id);
    await render();
  }

  const title = () => root().querySelector('.og-wizard-title')!.textContent!.trim();
  const groupTitles = () => [...root().querySelectorAll('.og-catb-group .og-catb-title')].map((h) => h.textContent!.trim());
  const summaryCard = () => root().querySelector<HTMLElement>('.og-catb-summary og-category-card')!;
  /** `Intl` separa "R$" do valor com espaço não separável. */
  const summaryText = () => (summaryCard().textContent ?? '').replace(/\u00a0/g, ' ');
  const radio = (label: string) =>
    [...root().querySelectorAll<HTMLElement>('og-radio-row')].find((r) => r.textContent?.includes(label))!;

  it('categoria nova abre como "Nova categoria"; uma salva, como "Editar categoria"', async () => {
    await openBuilder([], null);
    expect(title()).toBe('Nova categoria');

    await openBuilder([{ ...emptyCategoryDraft('c1'), name: 'Open masculino' }], 'c1');
    expect(title()).toBe('Editar categoria');
    expect(root().textContent).not.toContain('Builder');
  });

  it('o formulário vem em cinco grupos, na ordem de quem monta a categoria', async () => {
    await openBuilder([], null);
    expect(groupTitles()).toEqual(['Quem joga', 'Quando', 'Vagas e preço', 'Formato', 'Placar']);
  });

  it('o rótulo do nome é só o nome; a regra do nome sugerido vira nota ligada ao campo', async () => {
    await openBuilder([], null);
    const field = root().querySelector('og-form-field[label="Nome da categoria"]')!;
    const input = field.querySelector('input')!;
    expect(field.querySelector('label')!.htmlFor).toBe(input.id);
    expect(input.getAttribute('aria-describedby')).toBe('cat-name-help');
    expect(root().querySelector('#cat-name-help')!.textContent).toContain('nome sugerido');
  });

  it('o resumo mostra o nome sugerido, sem "Editar", e acompanha nome, vagas e preço', async () => {
    await openBuilder([], null);
    const component = fixture.componentInstance;
    const suggested = component['suggestCategoryName'](cat());
    expect(summaryCard().querySelector('.og-category-card-name')!.textContent!.trim()).toBe(suggested);
    expect(summaryCard().textContent).not.toContain('Editar');
    expect(summaryText()).toContain('R$ 120,00');

    component['patchCat']({ name: 'Open misto', spots: 24, useDefaultPrice: false, priceCents: 9000 });
    await render();
    expect(summaryCard().querySelector('.og-category-card-name')!.textContent!.trim()).toBe('Open misto');
    expect(summaryText()).toContain('24 duplas');
    expect(summaryText()).toContain('R$ 90,00');
  });

  it('formato "em breve" fica indisponível e o clique não troca a chave', async () => {
    await openBuilder([], null);
    const before = cat().bracketSystem;
    const soon = radio('Todos contra todos');
    expect(soon.getAttribute('aria-disabled')).toBe('true');
    soon.click();
    await render();
    expect(cat().bracketSystem).toBe(before);
  });

  it('formatos suportados seguem escolhíveis pelo teclado', async () => {
    await openBuilder([], null);
    const single = radio('Mata-mata');
    single.dispatchEvent(new KeyboardEvent('keydown', { key: ' ', bubbles: true, cancelable: true }));
    await render();
    expect(cat().bracketSystem).toBe('singleElimination');
  });
});
