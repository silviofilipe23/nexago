import { awardTitle, votingAwardFromRaw, type VotingAwardDoc } from './voting-awards';

const RAW = {
  uid: 'u1',
  tournamentId: 't1',
  tournamentName: 'Copa Areia Dourada',
  categoryId: 'c1',
  categoryName: 'Iniciante Masculino',
  awardLabel: 'Melhor jogador da competição',
  sharedPrize: false,
  announcedAt: { toDate: () => new Date(2027, 2, 14) },
};

function award(over: Partial<VotingAwardDoc> = {}): VotingAwardDoc {
  return { ...votingAwardFromRaw('t1_c1_u1', RAW)!, ...over };
}

describe('awardTitle', () => {
  it('monta "prêmio · torneio · categoria · ano"', () => {
    expect(awardTitle(award())).toBe('Melhor jogador da competição · Copa Areia Dourada · Iniciante Masculino · 2027');
  });

  it('acrescenta "Prêmio dividido" quando o prêmio foi dividido', () => {
    expect(awardTitle(award({ sharedPrize: true }))).toBe(
      'Melhor jogador da competição · Copa Areia Dourada · Iniciante Masculino · 2027 · Prêmio dividido',
    );
  });

  it('sem data de anúncio omite o ano, sem "NaN"', () => {
    const title = awardTitle(award({ announcedAtMs: null }));
    expect(title).toBe('Melhor jogador da competição · Copa Areia Dourada · Iniciante Masculino');
    expect(title).not.toContain('NaN');
  });
});

describe('votingAwardFromRaw', () => {
  it('lê os campos e a data do Timestamp', () => {
    const a = votingAwardFromRaw('t1_c1_u1', RAW)!;
    expect(a.id).toBe('t1_c1_u1');
    expect(a.categoryName).toBe('Iniciante Masculino');
    expect(a.announcedAtMs).toBe(new Date(2027, 2, 14).getTime());
  });

  it('announcedAt ausente ou lixo vira null', () => {
    expect(votingAwardFromRaw('x', { ...RAW, announcedAt: null })!.announcedAtMs).toBeNull();
    expect(votingAwardFromRaw('x', { ...RAW, announcedAt: 'ontem' })!.announcedAtMs).toBeNull();
  });

  it('sem rótulo do prêmio não é um selo válido', () => {
    expect(votingAwardFromRaw('x', { ...RAW, awardLabel: '' })).toBeNull();
    expect(votingAwardFromRaw('x', null)).toBeNull();
  });
});
