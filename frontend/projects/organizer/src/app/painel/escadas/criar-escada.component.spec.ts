import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { CriarEscadaComponent } from './criar-escada.component';

/** O wizard não chama o servidor até o último passo: aqui só se confere que o CTA segura o
 *  organizador enquanto o passo tem erro e que avança quando o passo fica válido. */
describe('CriarEscadaComponent', () => {
  let fixture: ComponentFixture<CriarEscadaComponent>;
  let host: HTMLElement;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [CriarEscadaComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(CriarEscadaComponent);
    await fixture.whenStable();
    host = fixture.nativeElement as HTMLElement;
  });

  function cta(): HTMLButtonElement {
    return host.querySelector('.og-wizard-top .og-mini-btn-primary') as HTMLButtonElement;
  }

  function flowText(): string {
    return host.querySelector('.og-wizard-flow')!.textContent!.trim();
  }

  it('começa no passo 1 com o CTA travado até ter nome', async () => {
    expect(flowText()).toBe('Ranking Escada · Passo 1 de 4');
    expect(cta().disabled).toBeTrue();

    const name = host.querySelector('#og-escada-name') as HTMLInputElement;
    name.value = 'Ranking PVA 2027';
    name.dispatchEvent(new Event('input'));
    await fixture.whenStable();

    expect(cta().disabled).toBeFalse();
    cta().click();
    await fixture.whenStable();
    expect(flowText()).toBe('Ranking Escada · Passo 2 de 4');
  });

  it('oferece só os esportes de raquete em duplas, com padel marcado', () => {
    const chips = [...host.querySelectorAll('.og-select-chip')].map((c) => c.textContent!.trim());
    expect(chips).toEqual(['Padel', 'Beach tennis', 'Tênis']);
    expect(host.querySelector('.og-select-chip.active')!.textContent!.trim()).toBe('Padel');
  });
});
