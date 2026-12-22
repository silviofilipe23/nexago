import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import type { AthleteSearchResult } from '../data/athlete-search-repository';
import { EscadaImportarApi } from './escada-importar.api';
import { EscadaImportarComponent } from './escada-importar.component';

const BIA: AthleteSearchResult = { uid: 'u-bia', displayName: 'Beatriz Lima', nickname: 'Bia', photoUrl: null };
const ANA: AthleteSearchResult = { uid: 'u-ana', displayName: 'Ana Souza', nickname: '', photoUrl: null };

/** Todo atleta entra pela conta nexaGO: a linha colada só com nome não deixa importar, e o
 *  envio leva a conta de cada um. A busca e o envio são falsos (sem Firebase). */
describe('EscadaImportarComponent', () => {
  let fixture: ComponentFixture<EscadaImportarComponent>;
  let host: HTMLElement;
  let api: jasmine.SpyObj<EscadaImportarApi>;

  beforeEach(async () => {
    api = jasmine.createSpyObj<EscadaImportarApi>('EscadaImportarApi', ['search', 'importEntries']);
    api.search.and.resolveTo([BIA, ANA]);
    api.importEntries.and.resolveTo({ imported: 1, invites: [] });
    await TestBed.configureTestingModule({
      imports: [EscadaImportarComponent],
      providers: [provideZonelessChangeDetection(), { provide: EscadaImportarApi, useValue: api }],
    }).compileComponents();
    fixture = TestBed.createComponent(EscadaImportarComponent);
    fixture.componentRef.setInput('ladderId', 'l1');
    fixture.componentRef.setInput('division', { id: 'masculino', label: 'Masculino', categories: ['A', 'B'] });
    await fixture.whenStable();
    host = fixture.nativeElement as HTMLElement;
  });

  function button(text: string): HTMLButtonElement {
    const found = [...host.querySelectorAll('button')].find((b) => b.textContent!.trim() === text);
    if (!found) throw new Error(`botão "${text}" não achado`);
    return found as HTMLButtonElement;
  }

  function importButton(): HTMLButtonElement {
    return host.querySelector('.og-imp-actions .og-mini-btn-primary') as HTMLButtonElement;
  }

  async function paste(text: string): Promise<void> {
    const area = host.querySelector('textarea') as HTMLTextAreaElement;
    area.value = text;
    area.dispatchEvent(new Event('input'));
    await fixture.whenStable();
    button('Conferir lista').click();
    await fixture.whenStable();
  }

  async function settle(): Promise<void> {
    await fixture.whenStable();
    await new Promise((r) => setTimeout(r));
    await fixture.whenStable();
  }

  it('linha colada sem conta trava a importação e diz quantas faltam', async () => {
    await paste('Bia ; A');

    expect(importButton().disabled).toBeTrue();
    expect(host.querySelector('.og-imp-summary')!.textContent).toContain('1 sem conta');
    expect(host.querySelector('.og-imp-row')!.textContent).toContain('Sem conta nexaGO');
  });

  it('escolher a conta da linha libera e envia só a conta', async () => {
    await paste('Bia ; A ; novato');
    button('Escolher conta').click();
    await settle();

    expect(api.search).toHaveBeenCalledWith('Bia', []);
    (host.querySelector('.og-imp-result') as HTMLButtonElement).click();
    await fixture.whenStable();
    expect(importButton().disabled).toBeFalse();

    importButton().click();
    await settle();
    expect(api.importEntries).toHaveBeenCalledWith('l1', 'masculino', [
      { athleteId: 'u-bia', category: 'A', newcomer: true },
    ]);
  });

  it('tirar da lista quem não tem conta libera o resto', async () => {
    await paste('Bia ; A\nSem Conta ; B');
    button('Escolher conta').click();
    await settle();
    (host.querySelector('.og-imp-result') as HTMLButtonElement).click();
    await fixture.whenStable();
    expect(importButton().disabled).toBeTrue();

    (host.querySelector('[aria-label="Tirar Sem Conta da lista"]') as HTMLButtonElement).click();
    await fixture.whenStable();

    expect(host.querySelectorAll('.og-imp-row').length).toBe(1);
    expect(importButton().disabled).toBeFalse();
  });

  it('monta a lista só pela busca, sem colar nada', async () => {
    button('Escolher atletas pela conta').click();
    await fixture.whenStable();

    const term = host.querySelector('.og-imp-search input') as HTMLInputElement;
    term.value = 'ana';
    term.dispatchEvent(new Event('input'));
    await fixture.whenStable();
    button('Buscar').click();
    await settle();

    const ana = [...host.querySelectorAll('.og-imp-result')].find((b) => b.textContent!.includes('Ana Souza'));
    (ana as HTMLButtonElement).click();
    await fixture.whenStable();

    const rows = host.querySelectorAll('.og-imp-row');
    expect(rows.length).toBe(1);
    expect(rows[0]!.textContent).toContain('Ana Souza');
    // Duas categorias: o organizador escolhe antes de importar.
    expect(importButton().disabled).toBeTrue();
    const cat = rows[0]!.querySelector('select') as HTMLSelectElement;
    cat.value = 'B';
    cat.dispatchEvent(new Event('change'));
    await fixture.whenStable();
    expect(importButton().disabled).toBeFalse();
  });

  describe('busca sem resultado', () => {
    async function searchNew(term: string): Promise<void> {
      if (!host.querySelector('.og-imp-search')) button('Adicionar atleta').click();
      await fixture.whenStable();
      const field = host.querySelector('.og-imp-search input') as HTMLInputElement;
      field.value = term;
      field.dispatchEvent(new Event('input'));
      await fixture.whenStable();
      button('Buscar').click();
      await settle();
    }

    function searchText(): string {
      return host.querySelector('.og-imp-results')!.textContent!.replace(/\s+/g, ' ').trim();
    }

    /** Como a busca de verdade: tira da resposta as contas excluídas. */
    function searchFinds(...found: AthleteSearchResult[]): void {
      api.search.and.callFake((_term, exclude) => Promise.resolve(found.filter((a) => !exclude.includes(a.uid))));
    }

    beforeEach(async () => {
      button('Escolher atletas pela conta').click();
      await fixture.whenStable();
    });

    it('diz que não há conta só quando ninguém tem esse nome', async () => {
      searchFinds();
      await searchNew('Joaquim');

      expect(searchText()).toContain('Nenhuma conta com esse nome');
    });

    it('avisa que o atleta já está na lista em conferência', async () => {
      searchFinds(BIA);
      await searchNew('Bia');
      (host.querySelector('.og-imp-result') as HTMLButtonElement).click();
      await fixture.whenStable();
      await searchNew('Bia');

      expect(searchText()).toContain('Beatriz Lima “Bia” já está na lista');
      expect(searchText()).not.toContain('Nenhuma conta');
    });

    it('avisa que o atleta já foi importado para a divisão', async () => {
      fixture.componentRef.setInput('takenUids', ['u-ana']);
      searchFinds(ANA);
      await searchNew('Ana');

      expect(searchText()).toContain('Ana Souza já está na lista');
    });

    it('mostra o erro quando a busca falha, sem dizer que não há conta', async () => {
      api.search.and.callFake(() => Promise.reject(new Error('offline')));
      await searchNew('Bia');

      expect(searchText()).toContain('Não foi possível buscar');
      expect(searchText()).not.toContain('Nenhuma conta');

      searchFinds(BIA);
      await searchNew('Bia');
      expect(searchText()).toContain('Beatriz Lima');
      expect(searchText()).not.toContain('Não foi possível');
    });
  });
});
