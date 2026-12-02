import { brl } from '../data/plan-contracts';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import { qualifySideMoveConfirm, qualifySideMoveFor } from './qualify-side-move';

function category(id: string, over: Partial<OrganizerTournamentCategory> = {}): OrganizerTournamentCategory {
  return { id, name: id, bracketStatus: null, ...over } as OrganizerTournamentCategory;
}

const link = { qualifyCategoryId: 'open-q', mainCategoryId: 'open', spots: 4, directSpots: 4, promotedCount: 0 };

function tournament(over: { main?: Partial<OrganizerTournamentCategory>; qualify?: Partial<OrganizerTournamentCategory> } = {}) {
  return {
    qualifyLinks: [link],
    categories: [category('open', over.main), category('open-q', over.qualify), category('inic')],
  };
}

const base = { categoryId: 'open', viaQualify: false, paymentStatus: 'paid' };

describe('qualifySideMoveFor — quando o botão aparece', () => {
  it('dupla da principal: "Mover para o qualify"', () => {
    expect(qualifySideMoveFor(base, tournament())).toEqual({
      toSide: 'qualify',
      toCategoryId: 'open-q',
      label: 'Mover para o qualify',
    });
  });

  it('dupla do qualify: "Mover para a principal"', () => {
    expect(qualifySideMoveFor({ ...base, categoryId: 'open-q' }, tournament())).toEqual({
      toSide: 'main',
      toCategoryId: 'open',
      label: 'Mover para a principal',
    });
  });

  it('categoria sem qualify: nada', () => {
    expect(qualifySideMoveFor({ ...base, categoryId: 'inic' }, tournament())).toBeNull();
  });

  it('vaga conquistada no qualify: nada', () => {
    expect(qualifySideMoveFor({ ...base, viaQualify: true }, tournament())).toBeNull();
  });

  it('lista de espera: nada', () => {
    expect(qualifySideMoveFor({ ...base, paymentStatus: 'waitlist' }, tournament())).toBeNull();
  });

  it('chave publicada em qualquer um dos lados: nada', () => {
    expect(qualifySideMoveFor(base, tournament({ qualify: { bracketStatus: 'published' } }))).toBeNull();
    expect(qualifySideMoveFor(base, tournament({ main: { bracketStatus: 'completed' } }))).toBeNull();
  });

  it('rascunho de chave não esconde', () => {
    expect(qualifySideMoveFor(base, tournament({ qualify: { bracketStatus: 'draft' } }))).not.toBeNull();
  });

  it('sem torneio carregado: nada', () => {
    expect(qualifySideMoveFor(base, null)).toBeNull();
  });
});

describe('qualifySideMoveConfirm — texto da confirmação', () => {
  const params = {
    teamName: 'Ana / Bia',
    toSide: 'qualify' as const,
    mainName: 'Open Masculino',
    capacity: 12,
    occupied: 5,
    paidAmount: 0,
    targetFee: 120,
  };

  it('diz o destino e as vagas ocupadas lá', () => {
    const c = qualifySideMoveConfirm(params);
    expect(c.title).toBe('Mover para o qualify');
    expect(c.confirmLabel).toBe('Mover para o qualify');
    expect(c.message).toContain('Ana / Bia sai das vagas diretas e passa a jogar o qualify de Open Masculino.');
    expect(c.message).toContain('Vagas ocupadas no qualify: 5 de 12.');
  });

  it('para a principal fala das vagas diretas', () => {
    const c = qualifySideMoveConfirm({ ...params, toSide: 'main', capacity: 4, occupied: 3 });
    expect(c.title).toBe('Mover para a principal');
    expect(c.message).toContain('Ana / Bia sai do qualify e entra direto na chave principal de Open Masculino.');
    expect(c.message).toContain('Vagas diretas ocupadas: 3 de 4.');
  });

  it('destino lotado avisa antes do clique', () => {
    const c = qualifySideMoveConfirm({ ...params, occupied: 12 });
    expect(c.message).toContain('O qualify está lotado');
  });

  it('pagou menos que a taxa do novo lado: diferença a cobrar', () => {
    const c = qualifySideMoveConfirm({ ...params, paidAmount: 100, targetFee: 120 });
    expect(c.message).toContain(`Já pago: ${brl(10000)}. Taxa do qualify: ${brl(12000)}.`);
    expect(c.message).toContain(`Diferença de ${brl(2000)} a cobrar à parte`);
    expect(c.message).toContain('O valor pago fica como está');
  });

  it('pagou mais que a taxa do novo lado: diferença a devolver', () => {
    const c = qualifySideMoveConfirm({ ...params, toSide: 'main', paidAmount: 120, targetFee: 100 });
    expect(c.message).toContain(`Taxa da chave principal: ${brl(10000)}.`);
    expect(c.message).toContain(`Diferença de ${brl(2000)} a devolver à parte`);
  });

  it('taxa igual ou nada pago: sem aviso de diferença', () => {
    expect(qualifySideMoveConfirm({ ...params, paidAmount: 120 }).message).not.toContain('Diferença');
    expect(qualifySideMoveConfirm(params).message).not.toContain('Diferença');
  });
});
