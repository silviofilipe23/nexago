import { provideZonelessChangeDetection, signal, type WritableSignal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { ArenaAccessService } from '../data/arena-access.service';
import { ArenaContextService } from '../data/arena-context.service';
import type { ArenaFiscalConfigView, FiscalConfigStatus, FiscalServiceView } from './fiscal.model';
import { PanelFiscalComponent } from './panel-fiscal.component';

/** Membros protegidos que o teste precisa manipular — o passo 5 só existe depois que a config
 *  chega, e neste teste ela chega pela mão em vez de pelo listener do Firestore. */
interface FiscalInternals {
  configLoading: WritableSignal<boolean>;
  services: WritableSignal<FiscalServiceView[]>;
  config: WritableSignal<ArenaFiscalConfigView | null>;
  currentStep: WritableSignal<number>;
  maxVisitedStep: WritableSignal<number>;
  emitTestInvoice: () => Promise<void>;
}

function internals(fixture: ComponentFixture<PanelFiscalComponent>): FiscalInternals {
  return fixture.componentInstance as unknown as FiscalInternals;
}

function configView(status: FiscalConfigStatus): ArenaFiscalConfigView {
  return {
    cnpj: '12345678000199',
    razaoSocial: 'Arena X Ltda',
    inscricaoMunicipal: '123456',
    services: [{ id: 's1', codigoMunicipal: '3.03', descricao: 'Quadra', aliquotaIss: 2 }],
    defaultServiceIdBooking: 's1',
    defaultServiceIdClub: null,
    mode: 'off',
    status,
    statusMessage: status === 'error' ? 'Inscrição municipal inválida.' : null,
  };
}

/** `arenaId` é uma função COMUM, não um signal: o `effect` do construtor lê esse valor e, vendo
 *  `null`, retorna antes de tocar em `arenaFirestore()`. Como nada reativo foi lido, o efeito não
 *  reagenda — o componente renderiza sem nenhuma ida à rede. */
function contextStub() {
  return {
    arenaId: () => null,
    loading: () => false,
    notFound: () => false,
    arenaName: () => 'Arena X',
    managedArenas: () => [],
  };
}

function setup(status: FiscalConfigStatus): ComponentFixture<PanelFiscalComponent> {
  TestBed.resetTestingModule();
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      provideRouter([]),
      { provide: ArenaContextService, useValue: contextStub() },
      { provide: ArenaAccessService, useValue: { isOwner: () => true, canRead: () => true } },
      { provide: AuthService, useValue: { user: signal({ email: 'dono@example.com' }) } },
    ],
  });

  const fixture = TestBed.createComponent(PanelFiscalComponent);
  const state = internals(fixture);
  state.configLoading.set(false);
  state.config.set(configView(status));
  state.maxVisitedStep.set(5);
  state.currentStep.set(5);
  fixture.detectChanges();
  return fixture;
}

function primaryButton(fixture: ComponentFixture<PanelFiscalComponent>): HTMLButtonElement {
  const host = fixture.nativeElement as HTMLElement;
  const button = Array.from(host.querySelectorAll('button.ar-mini-btn-primary')).find((b) =>
    /Emitir nota de teste|Tentar novamente/.test(b.textContent ?? ''),
  );
  expect(button).withContext('o passo 5 precisa oferecer o botão de emissão').toBeDefined();
  return button as HTMLButtonElement;
}

describe('PanelFiscalComponent — botão de ativação do passo 5', () => {
  it('status "testing" oferece "Emitir nota de teste" e o clique chama emitTestInvoice', () => {
    const fixture = setup('testing');
    const spy = spyOn(internals(fixture), 'emitTestInvoice').and.resolveTo();

    const button = primaryButton(fixture);
    expect(button.textContent).toContain('Emitir nota de teste');
    expect(button.textContent).not.toContain('Tentar novamente');

    button.click();
    expect(spy).toHaveBeenCalled();
  });

  it('status "error" oferece "Tentar novamente" — mesmo método, é reemissão da MESMA nota', () => {
    const fixture = setup('error');
    const spy = spyOn(internals(fixture), 'emitTestInvoice').and.resolveTo();

    const button = primaryButton(fixture);
    expect(button.textContent).toContain('Tentar novamente');
    expect(button.textContent).not.toContain('Emitir nota de teste');

    button.click();
    expect(spy).toHaveBeenCalled();
  });

  it('status "active" não oferece mais emissão de teste — só o seletor de modo', () => {
    const fixture = setup('active');
    const host = fixture.nativeElement as HTMLElement;

    expect(host.textContent).not.toContain('Emitir nota de teste');
    expect(host.textContent).not.toContain('Tentar novamente');
    expect(host.textContent).toContain('Nota de teste aprovada');
  });
});

function setupStep2(services: FiscalServiceView[]): ComponentFixture<PanelFiscalComponent> {
  const fixture = setup('testing');
  const state = internals(fixture);
  state.services.set(services);
  state.currentStep.set(2);
  fixture.detectChanges();
  return fixture;
}

function advanceButton(fixture: ComponentFixture<PanelFiscalComponent>): HTMLButtonElement {
  const host = fixture.nativeElement as HTMLElement;
  const button = Array.from(host.querySelectorAll('.wizard-actions button.ar-mini-btn-primary')).find((b) =>
    /Avançar/.test(b.textContent ?? ''),
  );
  expect(button).withContext('o passo 2 precisa do botão Avançar').toBeDefined();
  return button as HTMLButtonElement;
}

function taxInput(fixture: ComponentFixture<PanelFiscalComponent>, rowIndex: number, field: string): HTMLInputElement {
  const host = fixture.nativeElement as HTMLElement;
  const row = host.querySelectorAll('.service-row')[rowIndex];
  const input = row?.querySelector<HTMLInputElement>(`ar-fiscal-service-tax-codes input[data-field="${field}"]`);
  expect(input).withContext(`campo ${field} do serviço ${rowIndex}`).toBeTruthy();
  return input!;
}

function typeInto(input: HTMLInputElement, text: string): void {
  input.value = text;
  input.dispatchEvent(new Event('input'));
}

const QUADRA: FiscalServiceView = { id: 's1', codigoMunicipal: '3.03', descricao: 'Quadra', aliquotaIss: 2 };
const AULA: FiscalServiceView = { id: 's2', codigoMunicipal: '6.04', descricao: 'Aula', aliquotaIss: 2 };

describe('PanelFiscalComponent — códigos da reforma no passo 2', () => {
  it('cada serviço do catálogo ganha o bloco de códigos IBS/CBS', () => {
    const fixture = setupStep2([QUADRA, AULA]);
    const host = fixture.nativeElement as HTMLElement;

    expect(host.querySelectorAll('.service-row ar-fiscal-service-tax-codes').length).toBe(2);
  });

  it('serviço sem códigos não trava o Avançar', () => {
    const fixture = setupStep2([QUADRA]);

    expect(advanceButton(fixture).disabled).toBeFalse();
  });

  it('digitar os códigos grava no serviço certo, com os nomes de campo do módulo fiscal', () => {
    const fixture = setupStep2([QUADRA, AULA]);

    typeInto(taxInput(fixture, 1, 'situacaoTributaria'), '200');
    typeInto(taxInput(fixture, 1, 'classificacaoTributaria'), '200041');
    fixture.detectChanges();

    const [quadra, aula] = internals(fixture).services();
    expect(quadra.ibsCbs).toBeUndefined();
    expect(aula.ibsCbs).toEqual({ situacaoTributaria: '200', classificacaoTributaria: '200041' });
    expect(advanceButton(fixture).disabled).toBeFalse();
  });

  it('código preenchido pela metade trava o Avançar até ser corrigido', () => {
    const fixture = setupStep2([QUADRA]);

    typeInto(taxInput(fixture, 0, 'situacaoTributaria'), '200');
    fixture.detectChanges();
    expect(advanceButton(fixture).disabled).toBeTrue();

    typeInto(taxInput(fixture, 0, 'classificacaoTributaria'), '200027');
    fixture.detectChanges();
    expect(advanceButton(fixture).disabled).toBeFalse();
  });

  it('apagar os códigos devolve o serviço ao estado sem classificação', () => {
    const fixture = setupStep2([{ ...QUADRA, ibsCbs: { situacaoTributaria: '2', classificacaoTributaria: '' } }]);

    typeInto(taxInput(fixture, 0, 'situacaoTributaria'), '');
    fixture.detectChanges();

    expect(internals(fixture).services()[0].ibsCbs).toBeNull();
    expect(advanceButton(fixture).disabled).toBeFalse();
  });
});
