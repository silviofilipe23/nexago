import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { DEFAULT_ORGANIZER_EVENT_DEFAULTS, type OrganizerEventDefaults } from '../data/organizer-settings.model';
import { OgConfigRegrasCardComponent } from './regras-card.component';

/** "Classificação para o mata-mata" nas regras padrão: por grupo ou as K melhores campanhas. O
 *  que sai daqui é o `overallQualifiers` com que a categoria nova nasce no wizard (0 = por grupo). */
describe('OgConfigRegrasCardComponent · classificação para o mata-mata', () => {
  let fixture: ComponentFixture<OgConfigRegrasCardComponent>;

  beforeEach(async () => {
    // O portal roda zoneless: sem este provider o TestBed falha com NG0908.
    await TestBed.configureTestingModule({
      imports: [OgConfigRegrasCardComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(OgConfigRegrasCardComponent);
  });

  async function render(): Promise<void> {
    fixture.detectChanges();
    await fixture.whenStable();
  }

  async function startEditWith(over: Partial<OrganizerEventDefaults>): Promise<void> {
    fixture.componentRef.setInput('uid', 'organizador-1');
    fixture.componentRef.setInput('defaults', { ...DEFAULT_ORGANIZER_EVENT_DEFAULTS, ...over });
    fixture.detectChanges();
    fixture.componentInstance['startEdit']();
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

  const draft = () => fixture.componentInstance['draft']();
  const text = () => (fixture.nativeElement as HTMLElement).textContent ?? '';
  const fieldLabels = () => [...(fixture.nativeElement as HTMLElement).querySelectorAll('.og-field-label')].map((l) => l.textContent?.trim());

  const MODE = 'Classificação para o mata-mata';
  const TOTAL = 'Classificam no total';

  it('abre "Por grupo" para quem nunca escolheu, com o stepper de sempre', async () => {
    await startEditWith({});
    expect(chips(MODE).map((c) => c.textContent?.trim())).toEqual(['Por grupo', 'Melhores campanhas']);
    expect(activeChip(MODE)).toBe('Por grupo');
    expect(fieldLabels()).toContain('Classificam');
    expect(chips(TOTAL).length).toBe(0);
  });

  it('"Melhores campanhas" troca o stepper pelos totais e explica o modo', async () => {
    await startEditWith({ spots: 32 });
    await tap(MODE, 'Melhores campanhas');
    expect(chips(TOTAL).map((c) => c.textContent?.trim())).toEqual(['4', '8', '16', '32']);
    // 32 vagas por categoria: as 16 melhores.
    expect(draft().overallQualifiers).toBe(16);
    expect(activeChip(TOTAL)).toBe('16');
    expect(fieldLabels()).not.toContain('Classificam');
    expect(text()).toContain('As 16 melhores campanhas entre todos os grupos avançam; os confrontos seguem a ordem da campanha (1ª × 16ª…).');

    await tap(TOTAL, '8');
    expect(draft().overallQualifiers).toBe(8);
  });

  it('abre com o total gravado já marcado', async () => {
    await startEditWith({ overallQualifiers: 16 });
    expect(activeChip(MODE)).toBe('Melhores campanhas');
    expect(activeChip(TOTAL)).toBe('16');
  });

  it('voltar para "Por grupo" zera o total', async () => {
    await startEditWith({ overallQualifiers: 16 });
    await tap(MODE, 'Por grupo');
    expect(draft().overallQualifiers).toBe(0);
    expect(fieldLabels()).toContain('Classificam');
  });

  it('formato sem fase de grupos não mostra a escolha', async () => {
    await startEditWith({ bracketSystem: 'singleElimination', overallQualifiers: 16 });
    expect(chips(MODE).length).toBe(0);
    expect(chips(TOTAL).length).toBe(0);
  });
});
