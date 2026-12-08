import type { RaffleRequirement } from './raffle';
import { isAutoKind, joinWithOr, requirementLabel } from './raffle-requirements';

function req(over: Partial<RaffleRequirement>): RaffleRequirement {
  return {
    id: 'r',
    kind: 'custom',
    sports: null,
    state: null,
    city: null,
    min: null,
    beforeMs: null,
    handle: null,
    url: null,
    text: null,
    gender: null,
    ...over,
  };
}

describe('raffle-requirements (rótulos do contrato)', () => {
  it('junta com vírgula e "ou"', () => {
    expect(joinWithOr([])).toBe('');
    expect(joinWithOr(['a'])).toBe('a');
    expect(joinWithOr(['a', 'b'])).toBe('a ou b');
    expect(joinWithOr(['a', 'b', 'c'])).toBe('a, b ou c');
  });

  it('automáticos e declarados', () => {
    expect(isAutoKind('sport')).toBeTrue();
    expect(isAutoKind('account_before')).toBeTrue();
    expect(isAutoKind('follow')).toBeFalse();
    expect(isAutoKind('custom')).toBeFalse();
  });

  it('texto de cada tipo, igual à tabela do contrato', () => {
    expect(requirementLabel(req({ kind: 'profile_complete' }))).toBe('Ter cadastro completo no nexaGO');
    expect(requirementLabel(req({ kind: 'phone_verified' }))).toBe('Ter o telefone verificado');
    expect(requirementLabel(req({ kind: 'sport', sports: ['beachTennis', 'beachVolleyball'] }))).toBe(
      'Jogar beach tennis ou vôlei de praia',
    );
    expect(requirementLabel(req({ kind: 'location', state: 'GO', city: 'Goiânia' }))).toBe('Morar em Goiânia/GO');
    expect(requirementLabel(req({ kind: 'location', state: 'GO' }))).toBe('Morar no GO');
    expect(requirementLabel(req({ kind: 'min_tournaments', min: 1 }))).toBe('Ter jogado 1 torneio pelo nexaGO');
    expect(requirementLabel(req({ kind: 'min_tournaments', min: 2 }))).toBe('Ter jogado 2 torneios pelo nexaGO');
    expect(requirementLabel(req({ kind: 'min_bookings', min: 3 }))).toBe('Ter feito 3 reservas de quadra pelo nexaGO');
    expect(requirementLabel(req({ kind: 'account_before', beforeMs: Date.UTC(2026, 11, 2, 2, 59) }))).toBe(
      'Ter conta no nexaGO criada até 01/12/2026',
    );
    expect(requirementLabel(req({ kind: 'follow', handle: '@dropshotbrasil' }))).toBe('Seguir @dropshotbrasil');
    expect(requirementLabel(req({ kind: 'post_tag', handle: '@nexago.app' }))).toBe('Postar e marcar @nexago.app');
    expect(requirementLabel(req({ kind: 'comment', url: 'https://instagram.com/p/1' }))).toBe(
      'Comentar no post (https://instagram.com/p/1)',
    );
    expect(requirementLabel(req({ kind: 'custom', text: 'Usar a hashtag #nexago' }))).toBe('Usar a hashtag #nexago');
    expect(requirementLabel(req({ kind: 'gender', gender: 'M' }))).toBe('Ser do gênero masculino no cadastro');
    expect(requirementLabel(req({ kind: 'gender', gender: 'F' }))).toBe('Ser do gênero feminino no cadastro');
    expect(isAutoKind('gender')).toBeTrue();
  });

  it('esporte fora do catálogo aparece pelo código em palavras', () => {
    expect(requirementLabel(req({ kind: 'sport', sports: ['crossFit'] }))).toBe('Jogar cross Fit');
  });
});
