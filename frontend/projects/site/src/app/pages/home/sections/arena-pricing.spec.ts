import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ArenaPricingSection, PRICING_FEES } from './arena-pricing';

function render(): HTMLElement {
  TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection()] });
  const fixture = TestBed.createComponent(ArenaPricingSection);
  fixture.detectChanges();
  return fixture.nativeElement as HTMLElement;
}

describe('ArenaPricingSection', () => {
  it('anuncia mensalidade zero, sem ativação e sem fidelidade', () => {
    const text = render().textContent ?? '';
    expect(text).toContain('R$ 0');
    expect(text).toContain('Sem taxa de ativação');
    expect(text).toContain('Sem fidelidade');
    expect(text).toContain('Todas as funções liberadas');
  });

  it('cita as taxas só sobre o que se recebe pelo app, com o piso de R$ 1,50', () => {
    const text = render().textContent ?? '';
    expect(text).toContain('só sobre o que você recebe pelo app');
    expect(text).toContain('R$ 1,50');
    for (const fee of PRICING_FEES) {
      expect(text).toContain(fee.rate);
      expect(text).toContain(fee.title);
    }
  });

  it('não mostra preço de plano antigo', () => {
    const text = render().textContent ?? '';
    for (const old of ['Starter', 'Elite', 'R$ 97', 'R$ 99', 'R$ 249', 'R$ 499', 'Anual']) {
      expect(text).not.toContain(old);
    }
  });

  it('leva o CTA ao formulário de contato da página', () => {
    const cta = render().querySelector<HTMLAnchorElement>('a[href="#contato"]');
    expect(cta?.textContent).toContain('Quero cadastrar grátis');
  });
});
