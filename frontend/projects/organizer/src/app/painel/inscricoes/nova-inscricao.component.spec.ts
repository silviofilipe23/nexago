import { provideZonelessChangeDetection } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import type { AthleteSearchResult } from '../data/athlete-search-repository';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import type { UniformCategoryConfig } from '../data/uniforms';
import { OgNovaInscricaoComponent, rosterSizeOf, type NovaInscricaoSubmit } from './nova-inscricao.component';

function uniformConfig(over: Partial<UniformCategoryConfig> = {}): UniformCategoryConfig {
  return {
    categoryId: 'c1',
    name: 'Feminina B',
    requiresUniform: true,
    requiresShorts: false,
    numberOnShirt: false,
    nameOnShirt: false,
    sizeOptionsTop: ['P', 'M', 'G'],
    sizeOptionsShorts: ['P', 'M', 'G'],
    modelLabel: 'Regata',
    ...over,
  };
}

function category(over: Partial<OrganizerTournamentCategory> = {}): OrganizerTournamentCategory {
  return {
    id: 'c1',
    name: 'Feminina B',
    gender: 'female',
    maxTeams: null,
    entryFee: 120,
    teamSize: null,
    bracketFormat: null,
    teamsPerGroup: 4,
    qualifiersPerGroup: 2,
    kocTeamsPerCourt: 4,
    kocRoundsPerBracket: 1,
    kocQualifiersPerRound: 2,
    kocPhases: null,
    kocMaxTeamsPerRound: 5,
    kocRoundDurationSec: 900,
    bestOf: null,
    uniformType: null,
    uniformNumberOnShirt: false,
    uniformNameOnShirt: false,
    uniformSizeOptionsTop: [],
    uniformSizeOptionsShorts: [],
    ...over,
  };
}

function athlete(uid: string, name: string): AthleteSearchResult {
  return { uid, displayName: name, nickname: '', photoUrl: null };
}

/** A busca em `public_profiles` não é exercitada aqui: os testes cobrem o que o formulário
 *  DECIDE (categoria, dupla completa, pagamento), que é o que vira payload da Cloud Function. */
describe('OgNovaInscricaoComponent', () => {
  let fixture: ComponentFixture<OgNovaInscricaoComponent>;

  beforeEach(async () => {
    // O portal roda zoneless: sem este provider o TestBed falha com NG0908.
    await TestBed.configureTestingModule({
      imports: [OgNovaInscricaoComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(OgNovaInscricaoComponent);
  });

  async function render(
    categorias: OrganizerTournamentCategory[],
    categoriaInicial: string | null = null,
    uniformConfigs: UniformCategoryConfig[] = [],
    capacity: { occupancy?: Record<string, number>; waitlistEnabled?: boolean } = {},
  ): Promise<HTMLElement> {
    fixture.componentRef.setInput('categorias', categorias);
    fixture.componentRef.setInput('categoriaInicial', categoriaInicial);
    fixture.componentRef.setInput('uniformConfigs', uniformConfigs);
    fixture.componentRef.setInput('occupancyByCategory', capacity.occupancy ?? {});
    fixture.componentRef.setInput('waitlistEnabled', capacity.waitlistEnabled ?? true);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  /** `select`/`markAsPaid` são protegidos — o teste chega neles como a view chegaria. */
  function internals(): {
    select(a: AthleteSearchResult): void;
    markAsPaid: { set(v: boolean): void };
    categoryId: { set(v: string): void };
    teamName: { set(v: string): void };
  } {
    return fixture.componentInstance as unknown as ReturnType<typeof internals>;
  }

  async function pickPair(): Promise<void> {
    internals().select(athlete('uid-a', 'Ana Paula'));
    internals().select(athlete('uid-b', 'Beatriz Costa'));
    await fixture.whenStable();
  }

  function submitButton(el: HTMLElement): HTMLButtonElement {
    return el.querySelector<HTMLButtonElement>('.og-ni-actions .og-mini-btn-primary')!;
  }

  /** Busca e dupla escolhida: o organizador precisa ver QUEM é (nome completo + apelido) e poder
   *  ampliar a foto antes de escolher — sem que a foto vire botão dentro do botão de escolher. */
  describe('identificação do atleta na busca', () => {
    const bia: AthleteSearchResult = {
      uid: 'uid-bia',
      displayName: 'Beatriz Lima',
      nickname: 'Bia',
      photoUrl: 'https://exemplo.com/bia.jpg',
    };

    async function showResults(results: AthleteSearchResult[]): Promise<HTMLElement> {
      const el = await render([category()]);
      (fixture.componentInstance as unknown as { candidates: { set(v: AthleteSearchResult[]): void } }).candidates.set(
        results,
      );
      await fixture.whenStable();
      return el;
    }

    it('resultado mostra nome completo e apelido', async () => {
      const el = await showResults([bia]);
      const pick = el.querySelector('.og-ni-result-pick') as HTMLButtonElement;

      expect(pick.textContent?.replace(/\s+/g, ' ').trim()).toBe('Beatriz Lima “Bia”');
      expect(pick.title).toBe('Beatriz Lima “Bia”');
    });

    it('a foto amplia e fica fora do botão de escolher', async () => {
      const el = await showResults([bia]);
      const avatar = el.querySelector('.og-ni-result og-avatar') as HTMLElement;

      expect(avatar.getAttribute('role')).toBe('button');
      expect(avatar.closest('button')).toBeNull();
    });

    it('clicar no nome escolhe o atleta', async () => {
      const el = await showResults([bia]);
      (el.querySelector('.og-ni-result-pick') as HTMLButtonElement).click();
      await fixture.whenStable();

      const slot = el.querySelector('.og-ni-slot.filled .og-ni-slot-name') as HTMLElement;
      expect(slot.textContent?.replace(/\s+/g, ' ').trim()).toBe('Beatriz Lima “Bia”');
      expect(el.querySelector('.og-ni-slot.filled og-avatar')?.getAttribute('role')).toBe('button');
    });
  });

  it('categoria única é escolhida sozinha, sem chips para clicar', async () => {
    const el = await render([category()]);
    expect(el.querySelectorAll('.og-chip').length).toBe(0);

    const emitted: NovaInscricaoSubmit[] = [];
    fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));
    await pickPair();
    submitButton(el).click();

    expect(emitted[0].categoryId).toBe('c1');
  });

  it('aproveita a categoria que a lista já está filtrando', async () => {
    const el = await render(
      [category(), category({ id: 'c2', name: 'Masculina A' })],
      'c2',
    );
    const active = el.querySelector('.og-chip.active');
    expect(active?.textContent?.trim()).toBe('Masculina A');
  });

  it('sem categoria escolhida entre várias, não dá pra inscrever', async () => {
    const el = await render([category(), category({ id: 'c2', name: 'Masculina A' })]);
    await pickPair();
    expect(submitButton(el).disabled).toBeTrue();
  });

  // O servidor grava o aceite do termo de imagem pelo elenco: quem inscreve tem de ler isso antes.
  it('avisa que inscrever aceita o termo de imagem em nome dos atletas', async () => {
    const el = await render([category()]);
    expect(el.querySelector('.og-ni-consent')?.textContent?.replace(/\s+/g, ' ').trim()).toBe(
      'Ao inscrever, você aceita o termo de uso de imagem em nome dos atletas.',
    );

    const solo = await render([category({ teamSize: 1 })]);
    expect(solo.querySelector('.og-ni-consent')?.textContent).toContain('em nome do atleta.');
  });

  it('exige a dupla completa antes de inscrever', async () => {
    const el = await render([category()]);
    expect(submitButton(el).disabled).toBeTrue();

    internals().select(athlete('uid-a', 'Ana Paula'));
    await fixture.whenStable();
    expect(submitButton(el).disabled).toBeTrue();

    internals().select(athlete('uid-b', 'Beatriz Costa'));
    await fixture.whenStable();
    expect(submitButton(el).disabled).toBeFalse();
  });

  it('dupla completa fecha a busca — não há terceiro atleta pra escolher', async () => {
    const el = await render([category()]);
    expect(el.querySelector('.og-ni-search')).not.toBeNull();
    await pickPair();
    expect(el.querySelector('.og-ni-search')).toBeNull();
  });

  it('trocar um atleta devolve a busca e o botão volta a travar', async () => {
    const el = await render([category()]);
    await pickPair();

    const trocar = el.querySelector<HTMLButtonElement>('.og-ni-slot.filled .og-ghost-btn')!;
    trocar.click();
    await fixture.whenStable();

    expect(el.querySelector('.og-ni-search')).not.toBeNull();
    expect(submitButton(el).disabled).toBeTrue();
  });

  it('emite os dois uids e o pagamento declarado', async () => {
    const el = await render([category()]);
    const emitted: NovaInscricaoSubmit[] = [];
    fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));

    await pickPair();
    internals().markAsPaid.set(true);
    await fixture.whenStable();
    submitButton(el).click();

    expect(emitted[0]).toEqual({
      categoryId: 'c1',
      athleteUids: ['uid-a', 'uid-b'],
      markAsPaid: true,
      uniforms: {},
      teamName: null,
      allowCapacityExpansion: false,
    });
  });

  /** A vaga extra é a saída para o atleta CONVIDADO: a categoria já lotou, mas o organizador
   *  precisa colocar a equipe. Subir o teto muda o torneio (o atleta e o site passam a ver uma
   *  vaga a mais), então é escolha explícita — nunca efeito colateral do botão Inscrever. */
  describe('categoria lotada', () => {
    const lotada = () => category({ maxTeams: 16 });
    const cheia = { occupancy: { c1: 16 } };

    function expandToggle(el: HTMLElement): HTMLElement | null {
      return [...el.querySelectorAll<HTMLElement>('og-toggle-row')].find((row) =>
        row.textContent?.includes('Abrir uma vaga extra'),
      ) ?? null;
    }

    it('categoria com vaga não fala em lotação', async () => {
      const el = await render([lotada()], null, [], { occupancy: { c1: 15 } });
      expect(el.textContent).not.toContain('Categoria lotada');
      expect(expandToggle(el)).toBeNull();
    });

    it('categoria sem teto nunca lota', async () => {
      const el = await render([category()], null, [], { occupancy: { c1: 99 } });
      expect(expandToggle(el)).toBeNull();
    });

    it('avisa a lotação e oferece a vaga extra, desligada por padrão', async () => {
      const el = await render([lotada()], null, [], cheia);
      expect(el.querySelector('.og-ni-alert')?.textContent).toContain('16/16');
      const toggle = expandToggle(el)!;
      expect(toggle.textContent).toContain('passa de 16 para 17 vagas');
      expect(toggle.textContent).toContain('entra na lista de espera');
      expect(toggle.querySelector('.og-toggle.on')).toBeNull();
    });

    it('sem a vaga extra, a inscrição segue pra fila — e o botão continua liberado', async () => {
      const el = await render([lotada()], null, [], cheia);
      const emitted: NovaInscricaoSubmit[] = [];
      fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));

      await pickPair();
      expect(submitButton(el).disabled).toBeFalse();
      submitButton(el).click();

      expect(emitted[0].allowCapacityExpansion).toBeFalse();
    });

    it('marcar a vaga extra manda a autorização', async () => {
      const el = await render([lotada()], null, [], cheia);
      const emitted: NovaInscricaoSubmit[] = [];
      fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));

      await pickPair();
      expandToggle(el)!.click();
      await fixture.whenStable();
      submitButton(el).click();

      expect(emitted[0].allowCapacityExpansion).toBeTrue();
    });

    it('sem lista de espera, a vaga extra é a única saída: o botão trava com o motivo', async () => {
      const el = await render([lotada()], null, [], { ...cheia, waitlistEnabled: false });
      await pickPair();

      expect(expandToggle(el)!.textContent).toContain('não pode ser criada');
      expect(el.textContent).toContain('Este torneio não tem lista de espera');
      expect(submitButton(el).disabled).toBeTrue();

      expandToggle(el)!.click();
      await fixture.whenStable();
      expect(submitButton(el).disabled).toBeFalse();
    });

    it('trocar de categoria não carrega junto a autorização da anterior', async () => {
      const el = await render(
        [lotada(), category({ id: 'c2', name: 'Masculina A', maxTeams: 16 })],
        'c1',
        [],
        { occupancy: { c1: 16, c2: 16 } },
      );
      expandToggle(el)!.click();
      await fixture.whenStable();
      expect(expandToggle(el)!.querySelector('.og-toggle.on')).not.toBeNull();

      const chipC2 = [...el.querySelectorAll<HTMLButtonElement>('.og-chip')].find(
        (c) => c.textContent?.trim() === 'Masculina A',
      )!;
      chipC2.click();
      await fixture.whenStable();

      expect(expandToggle(el)!.querySelector('.og-toggle.on')).toBeNull();
    });
  });

  describe('uniforme', () => {
    /** Clica no chip de tamanho do bloco de uniforme do atleta na posição `index`. */
    function pickSize(el: HTMLElement, index: number, size: string, row = 0): void {
      const block = el.querySelectorAll('og-nova-inscricao-uniforme')[index]!;
      const group = block.querySelectorAll('.og-filter-bar')[row]!;
      const chip = [...group.querySelectorAll<HTMLButtonElement>('.og-chip')].find(
        (c) => c.textContent?.trim() === size,
      )!;
      chip.click();
    }

    it('sem a dupla escolhida, avisa em vez de mostrar campos vazios', async () => {
      const el = await render([category()], null, [uniformConfig()]);
      expect(el.querySelectorAll('og-nova-inscricao-uniforme').length).toBe(0);
      expect(el.textContent).toContain('Esta categoria tem uniforme');
    });

    it('trava a inscrição até os DOIS terem tamanho', async () => {
      const el = await render([category()], null, [uniformConfig()]);
      await pickPair();
      expect(el.querySelectorAll('og-nova-inscricao-uniforme').length).toBe(2);
      expect(submitButton(el).disabled).toBeTrue();

      pickSize(el, 0, 'M');
      await fixture.whenStable();
      expect(submitButton(el).disabled).toBeTrue();

      pickSize(el, 1, 'G');
      await fixture.whenStable();
      expect(submitButton(el).disabled).toBeFalse();
    });

    it('emite o uniforme indexado por uid', async () => {
      const el = await render([category()], null, [uniformConfig()]);
      const emitted: NovaInscricaoSubmit[] = [];
      fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));

      await pickPair();
      pickSize(el, 0, 'M');
      pickSize(el, 1, 'G');
      await fixture.whenStable();
      submitButton(el).click();

      expect(emitted[0].uniforms).toEqual({
        'uid-a': { sizeTop: 'M' },
        'uid-b': { sizeTop: 'G' },
      });
    });

    it('categoria full também exige o shorts dos dois', async () => {
      const el = await render([category()], null, [
        uniformConfig({ requiresShorts: true, modelLabel: 'Regata + shorts' }),
      ]);
      const emitted: NovaInscricaoSubmit[] = [];
      fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));

      await pickPair();
      pickSize(el, 0, 'M');
      pickSize(el, 1, 'G');
      await fixture.whenStable();
      // Só a regata não basta quando a categoria é regata + shorts.
      expect(submitButton(el).disabled).toBeTrue();

      pickSize(el, 0, 'P', 1);
      pickSize(el, 1, 'M', 1);
      await fixture.whenStable();
      expect(submitButton(el).disabled).toBeFalse();

      submitButton(el).click();
      expect(emitted[0].uniforms['uid-a']).toEqual({ sizeTop: 'M', sizeShorts: 'P' });
    });

    /** Regressão: o filho emitia o slot inteiro a partir do input, então dois cliques no MESMO
     *  atleta no mesmo ciclo liam o valor velho e o segundo apagava o primeiro. */
    it('escolher regata e shorts em seguida não perde a regata', async () => {
      const el = await render([category()], null, [
        uniformConfig({ requiresShorts: true, modelLabel: 'Regata + shorts' }),
      ]);
      const emitted: NovaInscricaoSubmit[] = [];
      fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));
      await pickPair();

      // Sem `await` entre os cliques do mesmo atleta — é o caso que quebrava.
      pickSize(el, 0, 'M');
      pickSize(el, 0, 'P', 1);
      pickSize(el, 1, 'G');
      pickSize(el, 1, 'M', 1);
      await fixture.whenStable();

      expect(submitButton(el).disabled).toBeFalse();
      submitButton(el).click();
      expect(emitted[0].uniforms).toEqual({
        'uid-a': { sizeTop: 'M', sizeShorts: 'P' },
        'uid-b': { sizeTop: 'G', sizeShorts: 'M' },
      });
    });

    it('número fora de 1–99 não passa como escolha válida', async () => {
      const el = await render([category()], null, [uniformConfig({ numberOnShirt: true })]);
      await pickPair();
      pickSize(el, 0, 'M');
      pickSize(el, 1, 'G');
      await fixture.whenStable();

      const inputs = el.querySelectorAll<HTMLInputElement>('.og-niu-input.num');
      const type = async (input: HTMLInputElement, value: string) => {
        input.value = value;
        input.dispatchEvent(new Event('input'));
        await fixture.whenStable();
      };

      await type(inputs[0], '7');
      await type(inputs[1], '0');
      expect(submitButton(el).disabled).toBeTrue();

      await type(inputs[1], '10');
      expect(submitButton(el).disabled).toBeFalse();
    });

    it('trocar um atleta descarta o uniforme dele', async () => {
      const el = await render([category()], null, [uniformConfig()]);
      await pickPair();
      pickSize(el, 0, 'M');
      pickSize(el, 1, 'G');
      await fixture.whenStable();

      el.querySelector<HTMLButtonElement>('.og-ni-slot.filled .og-ghost-btn')!.click();
      await fixture.whenStable();
      internals().select({ uid: 'uid-c', displayName: 'Carla Dias', nickname: '', photoUrl: null });
      await fixture.whenStable();

      // O novo atleta entra sem tamanho — o do anterior não pode ser reaproveitado.
      expect(submitButton(el).disabled).toBeTrue();
    });

    it('categoria sem uniforme não mostra a seção', async () => {
      const el = await render([category()], null, [uniformConfig({ requiresUniform: false })]);
      await pickPair();
      expect(el.querySelectorAll('og-nova-inscricao-uniforme').length).toBe(0);
      expect(submitButton(el).disabled).toBeFalse();
    });
  });

  it('categoria gratuita não pergunta de pagamento nem manda markAsPaid', async () => {
    const el = await render([
      category({ entryFee: 120 }),
      category({ id: 'c2', name: 'Estreante', entryFee: 0 }),
    ]);
    const emitted: NovaInscricaoSubmit[] = [];
    fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));

    // Liga o pagamento na categoria paga e depois troca para a gratuita: o estado antigo do
    // toggle não pode vazar como declaração de um dinheiro que não existe.
    internals().categoryId.set('c1');
    await fixture.whenStable();
    expect(el.querySelector('og-toggle-row')).not.toBeNull();
    internals().markAsPaid.set(true);

    internals().categoryId.set('c2');
    await fixture.whenStable();
    expect(el.querySelector('og-toggle-row')).toBeNull();

    await pickPair();
    submitButton(el).click();
    expect(emitted[0].markAsPaid).toBeFalse();
  });

  describe('categoria individual (fase 4b1)', () => {
    it('pede 1 atleta, sem nome de equipe, e fala em atleta', async () => {
      expect(rosterSizeOf(category({ teamSize: 1 }))).toBe(1);
      const el = await render([category({ teamSize: 1, name: 'Simples' })]);
      expect(el.querySelectorAll('.og-ni-slot').length).toBe(1);
      expect(el.textContent).toContain('Atleta · 1 atleta');
      expect(el.textContent).toContain('Inscrever atleta');
      expect(el.textContent).not.toContain('uma atleta');
      expect(el.textContent).not.toContain('Nome da equipe');
    });
  });

  describe('categoria de equipe (trio+)', () => {
    it('rosterSizeOf usa teamSize 3–5 e cai em 2 fora disso', () => {
      expect(rosterSizeOf(category({ teamSize: 3 }))).toBe(3);
      expect(rosterSizeOf(category({ teamSize: 4 }))).toBe(4);
      expect(rosterSizeOf(category({ teamSize: 5 }))).toBe(5);
      expect(rosterSizeOf(category({ teamSize: null }))).toBe(2);
      expect(rosterSizeOf(category({ teamSize: 2 }))).toBe(2);
    });

    it('trio mostra 3 slots e o campo de nome da equipe', async () => {
      const el = await render([category({ teamSize: 3, name: 'Misto Trio' })]);
      expect(el.querySelectorAll('.og-ni-slot').length).toBe(3);
      expect(el.textContent).toContain('Equipe · 3 atletas');
      expect(el.textContent).toContain('Inscrever uma equipe');
      expect(el.textContent).toContain('Nome da equipe');
      expect(el.querySelector('#og-ni-team-name')).not.toBeNull();
      expect(submitButton(el).textContent).toContain('Inscrever equipe');
    });

    it('exige os 3 atletas e o nome antes de liberar o submit', async () => {
      const el = await render([category({ teamSize: 3 })]);
      expect(submitButton(el).disabled).toBeTrue();

      internals().select(athlete('uid-a', 'Ana Paula'));
      internals().select(athlete('uid-b', 'Beatriz Costa'));
      await fixture.whenStable();
      expect(submitButton(el).disabled).toBeTrue();
      expect(el.querySelector('.og-ni-search:not(#og-ni-team-name)')).not.toBeNull();

      internals().select(athlete('uid-c', 'Carla Dias'));
      await fixture.whenStable();
      // Elenco completo sem nome ainda trava.
      expect(submitButton(el).disabled).toBeTrue();
      expect(el.querySelector('.og-ni-search:not(#og-ni-team-name)')).toBeNull();

      internals().teamName.set('Os Feras');
      await fixture.whenStable();
      expect(submitButton(el).disabled).toBeFalse();
    });

    it('emite os 3 uids e o nome da equipe', async () => {
      const el = await render([category({ teamSize: 3 })]);
      const emitted: NovaInscricaoSubmit[] = [];
      fixture.componentInstance.submitted.subscribe((e) => emitted.push(e));

      internals().select(athlete('uid-a', 'Ana Paula'));
      internals().select(athlete('uid-b', 'Beatriz Costa'));
      internals().select(athlete('uid-c', 'Carla Dias'));
      internals().teamName.set('  Os   Feras  ');
      await fixture.whenStable();
      submitButton(el).click();

      expect(emitted[0].athleteUids).toEqual(['uid-a', 'uid-b', 'uid-c']);
      expect(emitted[0].teamName).toBe('Os Feras');
    });

    it('dupla não mostra o campo de nome', async () => {
      const el = await render([category({ teamSize: null })]);
      expect(el.querySelector('#og-ni-team-name')).toBeNull();
    });

    it('trocar de quarteto pra dupla corta o elenco e os slots', async () => {
      const el = await render([
        category({ id: 'c-q', teamSize: 4, name: 'Quarteto' }),
        category({ id: 'c-d', teamSize: null, name: 'Dupla' }),
      ]);
      internals().categoryId.set('c-q');
      await fixture.whenStable();
      expect(el.querySelectorAll('.og-ni-slot').length).toBe(4);
      expect(el.querySelector('#og-ni-team-name')).not.toBeNull();

      for (const a of [
        athlete('uid-a', 'Ana'),
        athlete('uid-b', 'Bia'),
        athlete('uid-c', 'Carla'),
        athlete('uid-d', 'Duda'),
      ]) {
        internals().select(a);
      }
      await fixture.whenStable();
      expect(el.querySelectorAll('.og-ni-slot.filled').length).toBe(4);

      internals().categoryId.set('c-d');
      await fixture.whenStable();
      expect(el.querySelectorAll('.og-ni-slot').length).toBe(2);
      expect(el.querySelectorAll('.og-ni-slot.filled').length).toBe(2);
      expect(el.querySelector('#og-ni-team-name')).toBeNull();
      expect(el.textContent).toContain('Dupla · 2 atletas');
    });
  });
});
