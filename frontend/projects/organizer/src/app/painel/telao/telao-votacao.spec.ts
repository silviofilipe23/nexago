import { telaoVotingCategory, telaoVotingOpenIds, telaoVotingTitle } from './telao-votacao';

describe('telaoVotingCategory', () => {
  it('sem categorias abertas devolve null', () => {
    expect(telaoVotingCategory(123_456, [])).toBeNull();
  });

  it('com uma só categoria fica nela', () => {
    expect(telaoVotingCategory(999_999, ['a'])).toBe('a');
  });

  it('troca a cada 20 s na ordem da lista e volta ao início', () => {
    const ids = ['a', 'b', 'c'];
    expect(telaoVotingCategory(0, ids)).toBe('a');
    expect(telaoVotingCategory(19_999, ids)).toBe('a');
    expect(telaoVotingCategory(20_000, ids)).toBe('b');
    expect(telaoVotingCategory(40_000, ids)).toBe('c');
    expect(telaoVotingCategory(60_000, ids)).toBe('a');
  });

  it('respeita slot customizado', () => {
    expect(telaoVotingCategory(5_000, ['a', 'b'], 5_000)).toBe('b');
  });
});

describe('telaoVotingOpenIds', () => {
  it('filtra open/final_stretch na ordem das categorias do torneio', () => {
    const standings = {
      c: { phase: 'open' },
      a: { phase: 'final_stretch' },
      b: { phase: 'waiting' },
      d: { phase: 'announced' },
    };
    expect(telaoVotingOpenIds(['a', 'b', 'c', 'd', 'e'], standings)).toEqual(['a', 'c']);
  });
});

describe('telaoVotingTitle', () => {
  it('masculino: "Vote no melhor jogador…"', () => {
    expect(telaoVotingTitle('Melhor jogador da competição')).toBe('Vote no melhor jogador da competição');
  });

  it('feminino: "Vote na melhor jogadora…"', () => {
    expect(telaoVotingTitle('Melhor jogadora da competição')).toBe('Vote na melhor jogadora da competição');
  });

  it('nome próprio do organizador (gênero desconhecido): neutro', () => {
    expect(telaoVotingTitle('Destaque do misto')).toBe('Vote: Destaque do misto');
  });

  it('sem rótulo: o texto padrão', () => {
    expect(telaoVotingTitle('')).toBe('Vote no melhor jogador da competição');
    expect(telaoVotingTitle('   ')).toBe('Vote no melhor jogador da competição');
  });
});
