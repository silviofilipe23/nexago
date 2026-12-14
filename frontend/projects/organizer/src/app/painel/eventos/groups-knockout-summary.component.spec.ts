import { provideZonelessChangeDetection } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { GroupsKnockoutSummaryComponent, type GroupFormatChoice } from './groups-knockout-summary.component';

describe('GroupsKnockoutSummaryComponent', () => {
  let fixture: ComponentFixture<GroupsKnockoutSummaryComponent>;

  async function mount(inputs: { teams: number; groupCount: number; qualifiersPerGroup: number; overallQualifiers?: number; extraQualifiers?: number; courts?: number; matchDurationMin?: number }): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [GroupsKnockoutSummaryComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(GroupsKnockoutSummaryComponent);
    fixture.componentRef.setInput('teams', inputs.teams);
    fixture.componentRef.setInput('groupCount', inputs.groupCount);
    fixture.componentRef.setInput('qualifiersPerGroup', inputs.qualifiersPerGroup);
    if (inputs.overallQualifiers !== undefined) fixture.componentRef.setInput('overallQualifiers', inputs.overallQualifiers);
    if (inputs.extraQualifiers !== undefined) fixture.componentRef.setInput('extraQualifiers', inputs.extraQualifiers);
    fixture.componentRef.setInput('courts', inputs.courts ?? 4);
    fixture.componentRef.setInput('matchDurationMin', inputs.matchDurationMin ?? 30);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  function text(el: HTMLElement, selector: string): string {
    return (el.querySelector(selector)?.textContent ?? '').replace(/\s+/g, ' ').trim();
  }

  /** Texto de cada linha juntando as células com espaço — o Angular remove o
   *  espaço entre elementos irmãos, então `textContent` cola tudo. */
  function rows(el: HTMLElement, selector: string): string[] {
    return Array.from(el.querySelectorAll(selector)).map((row) =>
      Array.from(row.children).map((cell) => (cell.textContent ?? '').trim()).join(' '),
    );
  }

  it('16 duplas em 4 grupos × 2: mostra jogos de cada fase e o total', async () => {
    const el = await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2 });
    expect(text(el, '[data-block="groups"]')).toContain('24 jogos');
    expect(text(el, '[data-block="groups"]')).toContain('4 grupos de 4');
    expect(text(el, '[data-block="groups"]')).toContain('6 jogos por grupo');
    expect(text(el, '[data-block="knockout"]')).toContain('8 jogos');
    expect(text(el, '[data-block="knockout"]')).toContain('8 classificados');
    expect(text(el, '[data-block="total"]')).toContain('32 jogos');
    expect(text(el, '[data-block="total"]')).toContain('de 3 a 6 partidas');
    expect(text(el, '[data-block="total"]')).toContain('8 duplas saem na fase de grupos');
  });

  it('lista as fases do mata-mata em ordem, com o 3º lugar', async () => {
    const el = await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2 });
    expect(rows(el, '.og-gk-phase')).toEqual(['Quartas 4 jogos', 'Semifinais 2 jogos', 'Final 1 jogo', '3º lugar 1 jogo']);
  });

  it('estima a duração com as quadras e a duração de partida do torneio', async () => {
    const el = await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2, courts: 4, matchDurationMin: 30 });
    expect(text(el, '[data-block="total"]')).toContain('4h com 4 quadras');
  });

  it('grupos desiguais: mostra os jogos de cada tamanho de grupo', async () => {
    const el = await mount({ teams: 10, groupCount: 3, qualifiersPerGroup: 2 });
    expect(text(el, '[data-block="groups"]')).toContain('1 grupo de 4 e 2 de 3');
    expect(text(el, '[data-block="groups"]')).toContain('6 jogos no grupo de 4');
    expect(text(el, '[data-block="groups"]')).toContain('3 no de 3');
  });

  it('3 grupos: explica as folgas e quem as recebe', async () => {
    const el = await mount({ teams: 10, groupCount: 3, qualifiersPerGroup: 2 });
    expect(rows(el, '.og-gk-phase')[0]).toBe('Quartas 2 jogos + 2 folgas');
    expect(text(el, '[data-block="knockout"]')).toContain('os 2 melhores 1ºs colocados');
    expect(el.querySelector('.og-gk-error')).toBeNull();
  });

  it('chave por campanha: avisa que reencontro de grupo é desfeito por troca de vaga', async () => {
    const el = await mount({ teams: 10, groupCount: 3, qualifiersPerGroup: 2 });
    expect(text(el, '[data-note="rematch"]')).toContain('duplas da mesma colocação trocam de vaga');
  });

  it('cruzamento fixo e grupo único não têm o aviso de troca de vaga', async () => {
    const fixed = await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2 });
    expect(fixed.querySelector('[data-note="rematch"]')).toBeNull();
    TestBed.resetTestingModule();
    const single = await mount({ teams: 5, groupCount: 1, qualifiersPerGroup: 3 });
    expect(single.querySelector('[data-note="rematch"]')).toBeNull();
  });

  it('mostra os confrontos da 1ª fase, com a folga marcada', async () => {
    const el = await mount({ teams: 10, groupCount: 3, qualifiersPerGroup: 2 });
    expect(rows(el, '.og-gk-pairing')).toEqual(['1º · melhor campanha folga', '2º · melhor campanha × 2º · 2ª melhor campanha', '1º · 2ª melhor campanha folga', '1º · 3ª melhor campanha × 2º · 3ª melhor campanha']);
  });

  it('grupo único × 3: fala do próprio grupo, não de comparação entre grupos', async () => {
    const el = await mount({ teams: 5, groupCount: 1, qualifiersPerGroup: 3 });
    expect(text(el, '[data-block="knockout"]')).toContain('Folga na 1ª fase para o 1º colocado do grupo.');
    expect(rows(el, '.og-gk-pairing')).toEqual(['1º Grupo A folga', '2º Grupo A × 3º Grupo A']);
  });

  it('cruzamento fixo quando o total é potência de 2', async () => {
    const el = await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2 });
    const pairings = rows(el, '.og-gk-pairing');
    expect(pairings[0]).toBe('1º Grupo A × 2º Grupo D');
    expect(pairings.length).toBe(4);
  });

  it('marca a sugestão que está em uso e emite a escolhida', async () => {
    const el = await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2 });
    const options = Array.from(el.querySelectorAll<HTMLButtonElement>('.og-gk-option'));
    expect(options.length).toBeGreaterThan(1);
    expect(options.filter((o) => o.classList.contains('active')).length).toBe(1);
    expect(options[0]!.classList.contains('active')).toBeTrue();

    const chosen: GroupFormatChoice[] = [];
    fixture.componentInstance.formatChosen.subscribe((c) => chosen.push(c));
    const other = options.find((o) => !o.classList.contains('active'))!;
    other.click();
    expect(chosen.length).toBe(1);
    expect(chosen[0]!.groupCount * chosen[0]!.qualifiersPerGroup).toBeGreaterThanOrEqual(2);
  });

  it('formato inválido: diz o motivo, oferece o mais próximo e esconde as contas', async () => {
    const el = await mount({ teams: 6, groupCount: 1, qualifiersPerGroup: 1 });
    expect(text(el, '.og-gk-error')).toContain('1 classificado não forma um mata-mata');
    expect(el.querySelector('[data-block="total"]')).toBeNull();

    const chosen: GroupFormatChoice[] = [];
    fixture.componentInstance.formatChosen.subscribe((c) => chosen.push(c));
    const fix = el.querySelector<HTMLButtonElement>('.og-gk-fix')!;
    expect(fix.textContent).toContain('1 grupo × 2 classificados');
    fix.click();
    expect(chosen).toEqual([{ groupCount: 1, qualifiersPerGroup: 2 }]);
  });

  describe('melhores campanhas', () => {
    it('33 duplas em 6 grupos, 16 melhores campanhas: oitavas cheias e o total do dia', async () => {
      const el = await mount({ teams: 33, groupCount: 6, qualifiersPerGroup: 2, overallQualifiers: 16 });
      expect(el.querySelector('.og-gk-error')).toBeNull();
      expect(text(el, '[data-block="groups"]')).toContain('75 jogos');
      expect(text(el, '[data-block="knockout"]')).toContain('16 jogos');
      expect(text(el, '[data-block="knockout"]')).toContain('16 melhores campanhas entre todos os grupos');
      expect(text(el, '[data-block="knockout"]')).not.toContain('6 × 2');
      expect(rows(el, '.og-gk-phase')).toEqual(['Oitavas 8 jogos', 'Quartas 4 jogos', 'Semifinais 2 jogos', 'Final 1 jogo', '3º lugar 1 jogo']);
      expect(text(el, '[data-block="total"]')).toContain('91 jogos');
      expect(text(el, '[data-block="total"]')).toContain('17 duplas saem na fase de grupos');
    });

    it('explica a chave pela classificação geral, sem folga e sem troca de vaga', async () => {
      const el = await mount({ teams: 33, groupCount: 6, qualifiersPerGroup: 2, overallQualifiers: 16 });
      expect(text(el, '[data-block="knockout"]')).toContain('Chave montada pela classificação geral (médias por jogo): 1ª × 16ª, 2ª × 15ª… A colocação no grupo não conta.');
      expect(text(el, '[data-block="knockout"]').toLowerCase()).not.toContain('folga');
      expect(el.querySelector('[data-note="rematch"]')).toBeNull();
      expect(el.querySelector('.og-gk-bye')).toBeNull();
    });

    it('confrontos da 1ª fase na ordem da chave, com o texto que o servidor grava', async () => {
      const el = await mount({ teams: 33, groupCount: 6, qualifiersPerGroup: 2, overallQualifiers: 16 });
      expect(Array.from(el.querySelectorAll('.og-gk-label')).map((l) => (l.textContent ?? '').trim())).toContain('Confrontos da 1ª fase · Oitavas');
      expect(rows(el, '.og-gk-pairing')).toEqual([
        'Melhor campanha × 16ª melhor campanha',
        '8ª melhor campanha × 9ª melhor campanha',
        '4ª melhor campanha × 13ª melhor campanha',
        '5ª melhor campanha × 12ª melhor campanha',
        '2ª melhor campanha × 15ª melhor campanha',
        '7ª melhor campanha × 10ª melhor campanha',
        '3ª melhor campanha × 14ª melhor campanha',
        '6ª melhor campanha × 11ª melhor campanha',
      ]);
    });

    it('não oferece os formatos sugeridos por grupo', async () => {
      const el = await mount({ teams: 33, groupCount: 6, qualifiersPerGroup: 2, overallQualifiers: 16 });
      expect(el.querySelectorAll('.og-gk-option').length).toBe(0);
    });

    it('grupo menor que os classificados por grupo não bloqueia este modo', async () => {
      const el = await mount({ teams: 6, groupCount: 3, qualifiersPerGroup: 3, overallQualifiers: 4 });
      expect(el.querySelector('.og-gk-error')).toBeNull();
      expect(text(el, '[data-block="knockout"]')).toContain('4 melhores campanhas');
    });

    it('K maior que as duplas: bloqueia com o motivo, sem correção por grupo', async () => {
      const el = await mount({ teams: 12, groupCount: 3, qualifiersPerGroup: 2, overallQualifiers: 16 });
      expect(text(el, '.og-gk-error')).toBe('Há 12 duplas — não dá para classificar as 16 melhores campanhas. Escolha um total menor.');
      expect(el.querySelector('.og-gk-fix')).toBeNull();
      expect(el.querySelector('[data-block="total"]')).toBeNull();
      expect(el.querySelectorAll('.og-gk-pairing').length).toBe(0);
    });

    it('0 é o modo por grupo: a tela fica igual à de antes', async () => {
      const before = (await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2 })).innerHTML;
      TestBed.resetTestingModule();
      const zero = (await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2, overallQualifiers: 0 })).innerHTML;
      expect(zero).toBe(before);
    });
  });

  describe('vagas extras (N por grupo + os melhores X-ésimos)', () => {
    it('33 duplas em 6 grupos, 2 por grupo + 4 melhores 3ºs: oitavas cheias e o total do dia', async () => {
      const el = await mount({ teams: 33, groupCount: 6, qualifiersPerGroup: 3, extraQualifiers: 4 });
      expect(el.querySelector('.og-gk-error')).toBeNull();
      expect(text(el, '[data-block="groups"]')).toContain('75 jogos');
      expect(text(el, '[data-block="knockout"]')).toContain('16 classificados (2 por grupo + 4 melhores 3ºs)');
      expect(rows(el, '.og-gk-phase')).toEqual(['Oitavas 8 jogos', 'Quartas 4 jogos', 'Semifinais 2 jogos', 'Final 1 jogo', '3º lugar 1 jogo']);
      expect(text(el, '[data-block="total"]')).toContain('91 jogos');
      expect(text(el, '[data-block="total"]')).toContain('17 duplas saem na fase de grupos');
      expect(el.querySelectorAll('.og-gk-option').length).toBe(0);
    });

    it('confrontos da 1ª fase com o texto que o servidor grava', async () => {
      const el = await mount({ teams: 33, groupCount: 6, qualifiersPerGroup: 3, extraQualifiers: 4 });
      expect(rows(el, '.og-gk-pairing')[0]).toBe('1º · melhor campanha × 3º · 4ª melhor campanha');
      expect(rows(el, '.og-gk-pairing').length).toBe(8);
      expect(el.querySelector('.og-gk-bye')).toBeNull();
    });

    it('combinação que não fecha a chave: bloqueia com o motivo, sem correção por grupo', async () => {
      const el = await mount({ teams: 33, groupCount: 6, qualifiersPerGroup: 3, extraQualifiers: 3 });
      expect(text(el, '.og-gk-error')).toBe('6 grupos × 2 + 3 = 15 classificados: o total precisa ser 4, 8, 16 ou 32 para o mata-mata fechar sem folgas.');
      expect(el.querySelector('.og-gk-fix')).toBeNull();
      expect(el.querySelectorAll('.og-gk-pairing').length).toBe(0);
    });
  });

  it('sem duração de partida configurada não inventa estimativa', async () => {
    const el = await mount({ teams: 16, groupCount: 4, qualifiersPerGroup: 2, matchDurationMin: 0 });
    expect(text(el, '[data-block="total"]')).not.toContain('quadra');
  });
});
