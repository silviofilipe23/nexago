import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import type { FiscalServiceIbsCbsView } from './fiscal.model';
import { FiscalServiceTaxCodesComponent, type TaxCodeEdit } from './fiscal-service-tax-codes.component';

function setup(value: FiscalServiceIbsCbsView | null): {
  fixture: ComponentFixture<FiscalServiceTaxCodesComponent>;
  emitted: TaxCodeEdit[];
} {
  TestBed.resetTestingModule();
  TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection()] });
  const fixture = TestBed.createComponent(FiscalServiceTaxCodesComponent);
  const emitted: TaxCodeEdit[] = [];
  fixture.componentInstance.edit.subscribe((e) => emitted.push(e));
  fixture.componentRef.setInput('value', value);
  fixture.detectChanges();
  return { fixture, emitted };
}

function host(fixture: ComponentFixture<FiscalServiceTaxCodesComponent>): HTMLElement {
  return fixture.nativeElement as HTMLElement;
}

function field(fixture: ComponentFixture<FiscalServiceTaxCodesComponent>, name: string): HTMLInputElement {
  const input = host(fixture).querySelector<HTMLInputElement>(`input[data-field="${name}"]`);
  expect(input).withContext(`campo ${name}`).not.toBeNull();
  return input!;
}

function type(input: HTMLInputElement, text: string): void {
  input.value = text;
  input.dispatchEvent(new Event('input'));
}

describe('FiscalServiceTaxCodesComponent', () => {
  it('mostra os quatro campos da reforma, com NBS e cIndOp como opcionais', () => {
    const { fixture } = setup(null);
    const labels = Array.from(host(fixture).querySelectorAll('.field-label')).map((l) => l.textContent?.trim());

    expect(labels).toEqual(['CST IBS/CBS', 'cClassTrib', 'NBS (opcional)', 'cIndOp (opcional)']);
  });

  it('serviço sem códigos aparece como "Sem códigos", fechado e sem erro', () => {
    const { fixture } = setup(null);

    expect(host(fixture).querySelector('.summary-state')?.textContent).toContain('Sem códigos');
    expect(host(fixture).querySelector('details')?.open).toBeFalse();
    expect(host(fixture).querySelectorAll('.field-error').length).toBe(0);
  });

  it('preenche os campos com os códigos já salvos', () => {
    const { fixture } = setup({ situacaoTributaria: '200', classificacaoTributaria: '200041', codigoNbs: '1.2205.12.00' });

    expect(field(fixture, 'situacaoTributaria').value).toBe('200');
    expect(field(fixture, 'classificacaoTributaria').value).toBe('200041');
    expect(field(fixture, 'codigoNbs').value).toBe('1.2205.12.00');
    expect(field(fixture, 'codigoIndicadorOperacao').value).toBe('');
    expect(host(fixture).querySelector('.summary-state')?.textContent).toContain('Códigos informados');
  });

  it('digitar emite o campo e o texto, com o nome de campo do módulo fiscal', () => {
    const { fixture, emitted } = setup({ situacaoTributaria: '200', classificacaoTributaria: '' });

    type(field(fixture, 'classificacaoTributaria'), '200027');
    type(field(fixture, 'codigoNbs'), '1.2205.12.00');

    expect(emitted).toEqual([
      { field: 'classificacaoTributaria', value: '200027' },
      { field: 'codigoNbs', value: '1.2205.12.00' },
    ]);
  });

  it('mostra o erro no campo e marca o resumo quando o cClassTrib não começa pelo CST', () => {
    const { fixture } = setup({ situacaoTributaria: '000', classificacaoTributaria: '200027' });

    const cClassTrib = field(fixture, 'classificacaoTributaria');
    expect(cClassTrib.getAttribute('aria-invalid')).toBe('true');
    expect(host(fixture).textContent).toContain('O cClassTrib deve começar pelos 3 dígitos do CST.');
    expect(host(fixture).querySelector('.summary-state')?.textContent).toContain('Códigos com erro');
  });
});
