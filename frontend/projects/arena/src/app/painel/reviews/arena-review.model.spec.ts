import { ratingTone, reviewToneOf, splitReviewBody } from './arena-review.model';

describe('splitReviewBody', () => {
  it('usa `tags` e tira a linha "Destaques:" do texto', () => {
    const body = splitReviewBody({
      comment: 'Destaques: Bar e água, Iluminação\nQuadra impecável.',
      tags: ['Bar e água', 'Iluminação'],
    });
    expect(body).toEqual({ tags: ['Bar e água', 'Iluminação'], text: 'Quadra impecável.' });
  });

  it('avaliação antiga sem `tags`: lê as opções da linha "A melhorar:"', () => {
    const body = splitReviewBody({ comment: 'A melhorar: Vestiário, Falta de água', tags: [] });
    expect(body).toEqual({ tags: ['Vestiário', 'Falta de água'], text: null });
  });

  it('comentário só de texto fica inteiro e sem opções', () => {
    const body = splitReviewBody({ comment: 'Destaque para o atendimento.\nVoltarei.', tags: [] });
    expect(body).toEqual({ tags: [], text: 'Destaque para o atendimento.\nVoltarei.' });
  });

  it('sem comentário nem opções', () => {
    expect(splitReviewBody({ comment: null, tags: [] })).toEqual({ tags: [], text: null });
  });
});

describe('reviewToneOf / ratingTone', () => {
  it('4 e 5 são elogio; 1 a 3, o que melhorar', () => {
    expect(reviewToneOf(5)).toBe('praise');
    expect(reviewToneOf(4)).toBe('praise');
    expect(reviewToneOf(3)).toBe('improve');
  });

  it('cor por faixa de nota, inclusive média fracionada', () => {
    expect(ratingTone(4.6)).toBe('green');
    expect(ratingTone(3)).toBe('yellow');
    expect(ratingTone(3.9)).toBe('yellow');
    expect(ratingTone(2)).toBe('red');
  });
});
