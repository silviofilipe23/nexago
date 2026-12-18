import { provideZonelessChangeDetection, signal, type WritableSignal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { ArenaAccessService } from '../data/arena-access.service';
import { ArenaContextService } from '../data/arena-context.service';
import { FISCAL_SERVICES_SAVER, type SaveArenaFiscalServicesInput } from './fiscal-repository';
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
  defaultServiceIdBooking: WritableSignal<string | null>;
  defaultServiceIdClub: WritableSignal<string | null>;
  saveServices: () => Promise<void>;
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

/** Passo 2 com `saveArenaFiscalServices` trocado por um dublê. O `arenaId` começa `null` para o
 *  `effect` do construtor não abrir o listener do Firestore (ver `contextStub`) e só depois passa a
 *  valer: como é função comum, o efeito não roda de novo. */
function setupCatalog(
  config: ArenaFiscalConfigView | null,
  saver: (input: SaveArenaFiscalServicesInput) => Promise<void>,
): ComponentFixture<PanelFiscalComponent> {
  let arenaId: string | null = null;
  TestBed.resetTestingModule();
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      provideRouter([]),
      { provide: ArenaContextService, useValue: { ...contextStub(), arenaId: () => arenaId } },
      { provide: ArenaAccessService, useValue: { isOwner: () => true, canRead: () => true } },
      { provide: AuthService, useValue: { user: signal({ email: 'dono@example.com' }) } },
      { provide: FISCAL_SERVICES_SAVER, useValue: saver },
    ],
  });

  const fixture = TestBed.createComponent(PanelFiscalComponent);
  fixture.detectChanges();
  arenaId = 'arena1';
  const state = internals(fixture);
  state.configLoading.set(false);
  state.config.set(config);
  state.services.set(config?.services ?? [QUADRA]);
  state.defaultServiceIdBooking.set(config?.defaultServiceIdBooking ?? null);
  state.defaultServiceIdClub.set(config?.defaultServiceIdClub ?? null);
  state.maxVisitedStep.set(5);
  state.currentStep.set(2);
  fixture.detectChanges();
  return fixture;
}

function activeConfig(): ArenaFiscalConfigView {
  return { ...configView('active'), mode: 'always', services: [QUADRA, AULA], defaultServiceIdClub: 's2' };
}

function saveServicesButton(fixture: ComponentFixture<PanelFiscalComponent>): HTMLButtonElement | null {
  return (fixture.nativeElement as HTMLElement).querySelector<HTMLButtonElement>('.wizard-actions .save-services-btn');
}

function codigoInput(fixture: ComponentFixture<PanelFiscalComponent>, rowIndex: number): HTMLInputElement {
  const row = (fixture.nativeElement as HTMLElement).querySelectorAll('.service-row')[rowIndex];
  return row.querySelector<HTMLInputElement>('input[placeholder^="Código municipal"]')!;
}

/** Espera o `saveServices` assíncrono terminar e redesenha. */
async function settle(fixture: ComponentFixture<PanelFiscalComponent>): Promise<void> {
  await fixture.whenStable();
  fixture.detectChanges();
}

describe('PanelFiscalComponent — "Salvar serviços" no passo 2', () => {
  it('arena sem cadastro fiscal não vê o botão: o catálogo só sai no envio completo', () => {
    const fixture = setupCatalog(null, jasmine.createSpy('saver').and.resolveTo());

    expect(saveServicesButton(fixture)).toBeNull();
  });

  it('arena já configurada vê o botão ao lado do Avançar, com a explicação', () => {
    const fixture = setupCatalog(activeConfig(), jasmine.createSpy('saver').and.resolveTo());

    const button = saveServicesButton(fixture);
    expect(button?.textContent?.trim()).toBe('Salvar serviços');
    expect(button?.disabled).toBeFalse();
    expect((fixture.nativeElement as HTMLElement).textContent).toContain('a emissão continua como está');
  });

  it('o botão só existe no passo 2', () => {
    const fixture = setupCatalog(activeConfig(), jasmine.createSpy('saver').and.resolveTo());
    internals(fixture).currentStep.set(1);
    fixture.detectChanges();

    expect(saveServicesButton(fixture)).toBeNull();
  });

  it('clicar envia só o catálogo e os padrões, sem certificado nem dados da empresa', async () => {
    const saver = jasmine.createSpy('saver').and.resolveTo();
    const fixture = setupCatalog(activeConfig(), saver);

    saveServicesButton(fixture)!.click();
    await settle(fixture);

    expect(saver).toHaveBeenCalledOnceWith({
      arenaId: 'arena1',
      services: [QUADRA, AULA],
      defaultServiceIdBooking: 's1',
      defaultServiceIdClub: 's2',
    });
    const sent = saver.calls.mostRecent().args[0] as unknown as Record<string, unknown>;
    expect(Object.keys(sent).sort()).toEqual(['arenaId', 'defaultServiceIdBooking', 'defaultServiceIdClub', 'services']);
  });

  it('serviço sem códigos vai sem a chave ibsCbs; com códigos, vai com eles sem espaços', async () => {
    const saver = jasmine.createSpy('saver').and.resolveTo();
    const config = {
      ...activeConfig(),
      services: [
        { ...QUADRA, ibsCbs: null },
        { ...AULA, ibsCbs: { situacaoTributaria: '200 ', classificacaoTributaria: ' 200041' } },
      ],
    };
    const fixture = setupCatalog(config, saver);

    saveServicesButton(fixture)!.click();
    await settle(fixture);

    const [quadra, aula] = (saver.calls.mostRecent().args[0] as SaveArenaFiscalServicesInput).services;
    expect(quadra).toEqual(QUADRA);
    expect('ibsCbs' in quadra).toBeFalse();
    expect(aula.ibsCbs).toEqual({ situacaoTributaria: '200', classificacaoTributaria: '200041' });
  });

  it('não mexe no status nem no passo do assistente: continua no passo 2', async () => {
    const fixture = setupCatalog(activeConfig(), jasmine.createSpy('saver').and.resolveTo());

    saveServicesButton(fixture)!.click();
    await settle(fixture);

    expect(internals(fixture).currentStep()).toBe(2);
    expect(internals(fixture).config()?.status).toBe('active');
  });

  it('depois de salvar mostra a confirmação e trava o botão até a próxima edição', async () => {
    const saver = jasmine.createSpy('saver').and.resolveTo();
    const fixture = setupCatalog(activeConfig(), saver);

    saveServicesButton(fixture)!.click();
    await settle(fixture);

    const host = fixture.nativeElement as HTMLElement;
    expect(host.querySelector('.success-banner')?.textContent).toContain('Serviços salvos');
    expect(saveServicesButton(fixture)!.disabled).toBeTrue();

    const input = codigoInput(fixture, 0);
    input.value = '3.04';
    input.dispatchEvent(new Event('input'));
    fixture.detectChanges();

    expect(host.querySelector('.success-banner')).toBeNull();
    expect(saveServicesButton(fixture)!.disabled).toBeFalse();
  });

  it('mostra "Salvando…" e ignora o segundo clique enquanto o primeiro não volta', async () => {
    let release!: () => void;
    const saver = jasmine.createSpy('saver').and.returnValue(new Promise<void>((resolve) => (release = resolve)));
    const fixture = setupCatalog(activeConfig(), saver);

    const first = internals(fixture).saveServices();
    void internals(fixture).saveServices();
    fixture.detectChanges();

    expect(saveServicesButton(fixture)!.textContent?.trim()).toBe('Salvando…');
    expect(saveServicesButton(fixture)!.disabled).toBeTrue();
    release();
    await first;
    expect(saver).toHaveBeenCalledTimes(1);
  });

  it('erro do callable aparece na tela e o botão volta a funcionar', async () => {
    const saver = jasmine
      .createSpy('saver')
      .and.rejectWith(new Error('INVALID_DEFAULT_SERVICE: o serviço padrão de reserva não está no catálogo.'));
    const fixture = setupCatalog(activeConfig(), saver);

    saveServicesButton(fixture)!.click();
    await settle(fixture);

    const host = fixture.nativeElement as HTMLElement;
    expect(host.querySelector('.error-banner')?.textContent).toContain('serviço padrão de reserva');
    expect(host.querySelector('.success-banner')).toBeNull();
    expect(saveServicesButton(fixture)!.disabled).toBeFalse();
  });

  it('código de IBS/CBS pela metade trava o botão, como trava o Avançar', () => {
    const saver = jasmine.createSpy('saver').and.resolveTo();
    const config = {
      ...activeConfig(),
      services: [{ ...QUADRA, ibsCbs: { situacaoTributaria: '200', classificacaoTributaria: '' } }],
    };
    const fixture = setupCatalog(config, saver);

    expect(saveServicesButton(fixture)!.disabled).toBeTrue();
    void internals(fixture).saveServices();
    expect(saver).not.toHaveBeenCalled();
  });

  it('padrão que saiu do catálogo vai como null, para o backend não manter um serviço removido', async () => {
    const saver = jasmine.createSpy('saver').and.resolveTo();
    const fixture = setupCatalog(activeConfig(), saver);
    const removeButtons = (fixture.nativeElement as HTMLElement).querySelectorAll<HTMLButtonElement>('.remove-service-btn');
    removeButtons[1].click();
    fixture.detectChanges();

    saveServicesButton(fixture)!.click();
    await settle(fixture);

    expect(saver).toHaveBeenCalledOnceWith({
      arenaId: 'arena1',
      services: [QUADRA],
      defaultServiceIdBooking: 's1',
      defaultServiceIdClub: null,
    });
  });

  describe('padrão de reserva com a emissão ligada', () => {
    const SEM_PADRAO_RESERVA = 'marque um serviço como "Padrão reserva"';

    function bookingError(fixture: ComponentFixture<PanelFiscalComponent>): Element | null {
      return (fixture.nativeElement as HTMLElement).querySelector('.booking-default-error');
    }

    for (const mode of ['always', 'on_demand'] as const) {
      it(`modo "${mode}" sem padrão de reserva: trava o botão e mostra o erro`, () => {
        const saver = jasmine.createSpy('saver').and.resolveTo();
        const fixture = setupCatalog({ ...activeConfig(), mode, defaultServiceIdBooking: null }, saver);

        expect(saveServicesButton(fixture)!.disabled).toBeTrue();
        expect(bookingError(fixture)?.textContent).toContain(SEM_PADRAO_RESERVA);
        expect(bookingError(fixture)?.getAttribute('role')).toBe('alert');
      });
    }

    it('não chama o callable nem por chamada direta', async () => {
      const saver = jasmine.createSpy('saver').and.resolveTo();
      const fixture = setupCatalog({ ...activeConfig(), defaultServiceIdBooking: null }, saver);

      await internals(fixture).saveServices();

      expect(saver).not.toHaveBeenCalled();
    });

    it('remover o serviço que era o padrão de reserva trava o salvamento', () => {
      const saver = jasmine.createSpy('saver').and.resolveTo();
      const fixture = setupCatalog(activeConfig(), saver);
      expect(bookingError(fixture)).toBeNull();

      (fixture.nativeElement as HTMLElement).querySelectorAll<HTMLButtonElement>('.remove-service-btn')[0].click();
      fixture.detectChanges();

      expect(saveServicesButton(fixture)!.disabled).toBeTrue();
      expect(bookingError(fixture)?.textContent).toContain(SEM_PADRAO_RESERVA);
    });

    it('marcar um padrão de reserva some com o erro e libera o salvamento', async () => {
      const saver = jasmine.createSpy('saver').and.resolveTo();
      const fixture = setupCatalog({ ...activeConfig(), defaultServiceIdBooking: null }, saver);

      const bookingChip = Array.from(
        (fixture.nativeElement as HTMLElement).querySelectorAll<HTMLButtonElement>('.service-row .ar-chip'),
      ).find((b) => b.textContent?.includes('Padrão reserva'))!;
      bookingChip.click();
      fixture.detectChanges();

      expect(bookingError(fixture)).toBeNull();
      saveServicesButton(fixture)!.click();
      await settle(fixture);
      expect(saver).toHaveBeenCalledOnceWith(jasmine.objectContaining({ defaultServiceIdBooking: 's1' }));
    });

    it('emissão desligada salva sem padrão de reserva, como antes', async () => {
      const saver = jasmine.createSpy('saver').and.resolveTo();
      const fixture = setupCatalog({ ...activeConfig(), mode: 'off', defaultServiceIdBooking: null }, saver);

      expect(bookingError(fixture)).toBeNull();
      saveServicesButton(fixture)!.click();
      await settle(fixture);
      expect(saver).toHaveBeenCalledOnceWith(jasmine.objectContaining({ defaultServiceIdBooking: null }));
    });

    it('o "Avançar" (reenvio completo) não muda: só o "Salvar serviços" trava', () => {
      const fixture = setupCatalog({ ...activeConfig(), defaultServiceIdBooking: null }, jasmine.createSpy('saver'));

      expect(advanceButton(fixture).disabled).toBeFalse();
    });
  });
});
