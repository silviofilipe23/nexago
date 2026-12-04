import type { Prize, PrizeRequirement } from './prize-draw.model';
import {
  MAX_PRIZE_REQUIREMENTS,
  addRequirement,
  emptyPrizeDraft,
  moveRequirement,
  normalizeHandle,
  prizeDraftError,
  prizePayload,
  removeRequirement,
  requirementError,
  requirementsError,
  updateRequirement,
} from './prize-requirements';

function req(type: PrizeRequirement['type'], extra: Partial<PrizeRequirement> = {}): PrizeRequirement {
  return { id: `r-${type}`, type, handle: null, url: null, text: null, ...extra };
}

describe('prize-requirements', () => {
  it('normaliza o @perfil a partir de nome, @ ou link', () => {
    expect(normalizeHandle('apoio.oficial')).toBe('@apoio.oficial');
    expect(normalizeHandle('  @apoio ')).toBe('@apoio');
    expect(normalizeHandle('https://www.instagram.com/apoio_br/')).toBe('@apoio_br');
    expect(normalizeHandle('')).toBeNull();
  });

  it('seguir e postar exigem @perfil válido', () => {
    expect(requirementError(req('follow'))).toBe('Informe o @perfil do apoiador.');
    expect(requirementError(req('post_tag', { handle: '@com espaço' }))).toContain('Perfil inválido');
    expect(requirementError(req('follow', { handle: 'apoio' }))).toBeNull();
  });

  it('comentar pede o link do post', () => {
    expect(requirementError(req('comment'))).toBe('Cole o link do post.');
    expect(requirementError(req('comment', { url: 'instagram' }))).toContain('Link inválido');
    expect(requirementError(req('comment', { url: 'http://instagram.com/p/abc' }))).toContain('Link inválido');
    expect(requirementError(req('comment', { url: 'https://www.instagram.com/p/abc' }))).toBeNull();
  });

  it('outro exige texto', () => {
    expect(requirementError(req('custom', { text: '  ' }))).toBe('Descreva o requisito.');
    expect(requirementError(req('custom', { text: 'Passar no estande' }))).toBeNull();
  });

  it('limite de 5 requisitos', () => {
    let list: readonly PrizeRequirement[] = [];
    for (let i = 0; i < MAX_PRIZE_REQUIREMENTS + 2; i++) list = addRequirement(list, 'custom', `id${i}`);
    expect(list.length).toBe(MAX_PRIZE_REQUIREMENTS);
  });

  it('editar, mover e remover devolvem lista nova sem mexer na original', () => {
    const original: readonly PrizeRequirement[] = [req('follow', { id: 'a' }), req('custom', { id: 'b' })];
    const moved = moveRequirement(original, 'b', -1);
    expect(moved.map((r) => r.id)).toEqual(['b', 'a']);
    expect(original.map((r) => r.id)).toEqual(['a', 'b']);
    expect(moveRequirement(original, 'a', -1)).toBe(original);
    expect(updateRequirement(original, 'b', { text: 'x' })[1]!.text).toBe('x');
    expect(original[1]!.text).toBeNull();
    expect(removeRequirement(original, 'a').map((r) => r.id)).toEqual(['b']);
  });

  it('erro da lista aponta o número do requisito', () => {
    expect(requirementsError([req('custom', { text: 'ok' }), req('follow')])).toBe('Requisito 2: Informe o @perfil do apoiador.');
  });

  it('valida nome e unidades do brinde', () => {
    expect(prizeDraftError(emptyPrizeDraft())).toBe('Dê um nome ao brinde.');
    expect(prizeDraftError({ ...emptyPrizeDraft(), name: 'Bola', quantity: 0 })).toBe('Unidades: no mínimo 1.');
    expect(prizeDraftError({ ...emptyPrizeDraft(), name: 'Bola', quantity: 2 })).toBeNull();
  });

  it('brinde já sorteado só aumenta unidades', () => {
    const sorteado = { id: 'p1', quantity: 3, awards: [{ status: 'pending' }] } as unknown as Prize;
    const draft = { ...emptyPrizeDraft(), id: 'p1', name: 'Bola', quantity: 2 };
    expect(prizeDraftError(draft, sorteado)).toContain('só podem aumentar');
    expect(prizeDraftError({ ...draft, quantity: 4 }, sorteado)).toBeNull();
  });

  it('payload limpa campos que não pertencem ao tipo e apara textos', () => {
    const payload = prizePayload(
      {
        ...emptyPrizeDraft(),
        name: '  Bola  ',
        sponsorName: ' ',
        requirements: [req('follow', { handle: 'apoio', url: 'https://x.y', text: ' ' }), req('custom', { handle: '@x', text: ' Estande ' })],
      },
      'published',
    );
    expect(payload.name).toBe('Bola');
    expect(payload.sponsorName).toBeNull();
    expect(payload.status).toBe('published');
    expect('id' in payload).toBeFalse();
    expect(payload.requirements[0]).toEqual({ id: 'r-follow', type: 'follow', handle: '@apoio', url: null, text: null });
    expect(payload.requirements[1]).toEqual({ id: 'r-custom', type: 'custom', handle: null, url: null, text: 'Estande' });
  });
});
