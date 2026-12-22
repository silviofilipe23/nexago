import type { VotingConfig } from '../data/tournament-voting';
import { standingFixture, tallyFixture, tallyRow } from './destaque-fixtures';
import {
  announcedAtLabel,
  cardEventLabel,
  categoryHeaderTag,
  categoryTitle,
  fileSlug,
  categoryTableRows,
  closedNote,
  friendlyAnnounceError,
  isVotingOff,
  liveLeaders,
  partialTallyLabel,
  overviewKpis,
  overviewRows,
  placementLabel,
  situationLabel,
  winnersOf,
} from './destaque-view';

const ON: VotingConfig = { enabled: true, awardName: 'Melhor jogador da competição', categories: {} };

describe('situationLabel', () => {
  it('cada fase tem o rótulo e o tom certos', () => {
    expect(situationLabel('open')).toEqual({ text: 'ABERTA', tone: 'open' });
    expect(situationLabel('final_stretch')).toEqual({ text: 'PLACAR ESCONDIDO', tone: 'hidden' });
    expect(situationLabel('closed')).toEqual({ text: 'ENCERRADA · FALTA ANUNCIAR', tone: 'done' });
    expect(situationLabel('announced')).toEqual({ text: 'ANUNCIADA', tone: 'done' });
    expect(situationLabel('waiting')).toEqual({ text: 'AGUARDANDO A CHAVE', tone: 'wait' });
    expect(situationLabel('cancelled')).toEqual({ text: 'CANCELADA', tone: 'wait' });
  });
});

describe('isVotingOff', () => {
  it('sem doc ou desligada = desligada', () => {
    expect(isVotingOff(null)).toBeTrue();
    expect(isVotingOff({ ...ON, enabled: false })).toBeTrue();
    expect(isVotingOff(ON)).toBeFalse();
  });
});

describe('overviewKpis', () => {
  it('soma votos só dos tallies (nunca voterCount) e conta o total de atletas das categorias ativas', () => {
    const standings = {
      c1: standingFixture('c1', 'open', { voterCount: 999 }),
      c2: standingFixture('c2', 'final_stretch'),
      c3: standingFixture('c3', 'waiting', { candidateCount: 24 }),
      c4: standingFixture('c4', 'cancelled'),
    };
    const tallies = {
      c1: tallyFixture({ athleteVoters: 21, athleteTotal: 32, publicVoters: 86, newAccountVoters: 30 }),
      c2: tallyFixture({ athleteVoters: 24, athleteTotal: 28, publicVoters: 102, newAccountVoters: 28 }),
      c4: tallyFixture({ athleteVoters: 5, athleteTotal: 10, publicVoters: 7, newAccountVoters: 2 }),
    };
    expect(overviewKpis(tallies, standings)).toEqual({
      votes: 21 + 86 + 24 + 102,
      athleteVoters: 45,
      athleteTotal: 32 + 28 + 24,
      publicVoters: 188,
      newAccountsSms: 58,
    });
  });

  it('sem nada = zeros', () => {
    expect(overviewKpis({}, {})).toEqual({ votes: 0, athleteVoters: 0, athleteTotal: 0, publicVoters: 0, newAccountsSms: 0 });
  });
});

describe('overviewRows', () => {
  const categories = [
    { id: 'c1', name: 'Iniciante Masculino' },
    { id: 'c2', name: 'Iniciante Feminino' },
    { id: 'c3', name: 'Intermediário Feminino' },
    { id: 'c4', name: 'Open Feminino' },
    { id: 'c5', name: 'Sem votação' },
  ];
  const standings = {
    c1: standingFixture('c1', 'open'),
    c2: standingFixture('c2', 'final_stretch', { leaders: [] }),
    c3: standingFixture('c3', 'closed'),
    c4: standingFixture('c4', 'waiting'),
  };
  const tallies = {
    c1: tallyFixture({ athleteVoters: 21, athleteTotal: 32, publicVoters: 86, rows: [tallyRow('u1', 'Rafael Moura', 70, 34.4), tallyRow('u2', 'X', 10, 5)] }),
    c2: tallyFixture({ athleteVoters: 24, athleteTotal: 28, publicVoters: 102, rows: [tallyRow('u3', 'Marina Couto', 80, 38)] }),
    c3: tallyFixture({ athleteVoters: 21, athleteTotal: 24, publicVoters: 80, rows: [tallyRow('u4', 'Helena Prates', 52, 36)] }),
  };

  it('na reta final o "Na frente agora" vem do tally (o painel continua vendo números)', () => {
    const rows = overviewRows(categories, standings, tallies, ON);
    const c2 = rows.find((r) => r.categoryId === 'c2')!;
    expect(c2.situation.text).toBe('PLACAR ESCONDIDO');
    expect(c2.leader).toEqual({ name: 'Marina Couto', pct: '38%' });
    expect(c2.athletes).toBe('24 de 28');
    expect(c2.public).toBe('102');
    expect(c2.linkLabel).toBe('Ver parcial');
  });

  it('aberta mostra o líder arredondado; encerrada leva a "Ver destaque"', () => {
    const rows = overviewRows(categories, standings, tallies, ON);
    expect(rows.find((r) => r.categoryId === 'c1')!.leader).toEqual({ name: 'Rafael Moura', pct: '34%' });
    expect(rows.find((r) => r.categoryId === 'c3')!.linkLabel).toBe('Ver destaque');
  });

  it('aguardando a chave: traços e a nota de abertura, sem link', () => {
    const c4 = overviewRows(categories, standings, tallies, ON).find((r) => r.categoryId === 'c4')!;
    expect(c4.situation.text).toBe('AGUARDANDO A CHAVE');
    expect(c4.athletes).toBe('—');
    expect(c4.public).toBe('—');
    expect(c4.leader).toBeNull();
    expect(c4.note).toBe('Abre quando a chave for publicada');
    expect(c4.linkLabel).toBeNull();
  });

  it('categoria sem standings e sem config ligada fica fora; ligada sem standings aparece aguardando', () => {
    expect(overviewRows(categories, standings, tallies, ON).map((r) => r.categoryId)).toEqual(['c1', 'c2', 'c3', 'c4']);
    const config = { ...ON, categories: { c5: { enabled: true, prizeText: '', customAwardName: null } } };
    const c5 = overviewRows(categories, standings, tallies, config).find((r) => r.categoryId === 'c5')!;
    expect(c5.situation.text).toBe('AGUARDANDO A CHAVE');
  });
});

describe('overviewRows sem votos', () => {
  it('encerrada sem vencedor mostra "Ninguém votou" no lugar do líder', () => {
    const rows = overviewRows(
      [{ id: 'c1', name: 'Iniciante Masculino' }, { id: 'c2', name: 'Open' }],
      { c1: standingFixture('c1', 'closed'), c2: standingFixture('c2', 'announced') },
      { c1: tallyFixture({ rows: [tallyRow('u1', 'A', 0, 0)] }) },
      ON,
    );
    for (const r of rows) {
      expect(r.leader).toBeNull();
      expect(r.note).toBe('Ninguém votou');
    }
  });
});

describe('placementLabel', () => {
  it('fala no feminino em categoria feminina', () => {
    expect(placementLabel(1, true)).toBe('Campeã');
    expect(placementLabel(2, true)).toBe('Vice-campeã');
    expect(placementLabel(1, false)).toBe('Campeão');
    expect(placementLabel(2, false)).toBe('Vice-campeão');
    expect(placementLabel(3, false)).toBe('3º lugar');
    expect(placementLabel(4, true)).toBe('4º lugar');
    expect(placementLabel(5, true)).toBe('—');
  });
});

describe('categoryTableRows', () => {
  it('quatro primeiros e uma linha agregada com o resto', () => {
    const tally = tallyFixture({
      rows: [
        tallyRow('a', 'Helena Prates', 52, 36, 3),
        tallyRow('b', 'Lívia Antunes', 41, 29, 1),
        tallyRow('c', 'Sofia Camargo', 22, 15, 2),
        tallyRow('d', 'Duda Ferraz', 16, 11),
        tallyRow('e', 'E', 8, 5),
        tallyRow('f', 'F', 4, 3),
      ],
    });
    const rows = categoryTableRows(tally, true);
    expect(rows.map((r) => [r.rank, r.name, r.placement, r.points, r.pct])).toEqual([
      ['1', 'Helena Prates', '3º lugar', 52, '36%'],
      ['2', 'Lívia Antunes', 'Campeã', 41, '29%'],
      ['3', 'Sofia Camargo', 'Vice-campeã', 22, '15%'],
      ['4', 'Duda Ferraz', '—', 16, '11%'],
      ['—', 'Outras 2', '', 12, '8%'],
    ]);
    expect(rows[4]!.aggregate).toBeTrue();
    expect(categoryTableRows(tally, false)[4]!.name).toBe('Outros 2');
  });
});

describe('winnersOf', () => {
  it('prêmio dividido: todos os nomes do winnerUids, com foto dos candidatos', () => {
    const tally = tallyFixture({
      winnerUids: ['a', 'b'],
      sharedPrize: true,
      rows: [tallyRow('a', 'Ana', 10, 50, 1, 'dupla com Bia'), tallyRow('b', 'Carla', 10, 50, 2, 'dupla com Duda')],
    });
    const standing = standingFixture('c1', 'closed', {
      candidates: [{ uid: 'a', teamId: 't', name: 'Ana', photoUrl: 'https://x/a.jpg', teamLabel: 'dupla com Bia' }],
    });
    expect(winnersOf(tally, standing)).toEqual([
      { uid: 'a', name: 'Ana', teamLabel: 'dupla com Bia', photoUrl: 'https://x/a.jpg' },
      { uid: 'b', name: 'Carla', teamLabel: 'dupla com Duda', photoUrl: null },
    ]);
  });

  it('sem tally cai nos winners do standings anunciado', () => {
    const standing = standingFixture('c1', 'announced', {
      winners: [{ uid: 'a', name: 'Ana', photoUrl: null, teamLabel: 'dupla com Bia', pct: 40 }],
    });
    expect(winnersOf(null, standing)).toEqual([{ uid: 'a', name: 'Ana', teamLabel: 'dupla com Bia', photoUrl: null }]);
  });
});

describe('announcedAtLabel / closedNote', () => {
  // 2026-12-20 21:42 UTC = 18:42 em São Paulo (UTC-3).
  const MS = Date.UTC(2026, 11, 20, 21, 42);

  it('hora do anúncio na parede de São Paulo', () => {
    expect(announcedAtLabel(MS)).toBe('Anunciado às 18:42');
  });

  it('fechamento pela final ou pelo prazo', () => {
    expect(closedNote(tallyFixture({ closedBy: 'final', closedAtMs: MS }))).toBe('Fechou às 18:42, quando o placar da final foi lançado');
    expect(closedNote(tallyFixture({ closedBy: 'deadline', closedAtMs: MS }))).toBe('Fechou às 18:42, sem o placar da final');
    expect(closedNote(tallyFixture({ closedBy: null, closedAtMs: null }))).toBeNull();
  });
});

describe('friendlyAnnounceError', () => {
  it('motivo conhecido vira texto; nunca o erro cru', () => {
    expect(friendlyAnnounceError({ code: 'functions/failed-precondition', message: 'X', details: { reason: 'not_closed' } })).toBe(
      'A votação desta categoria ainda não fechou.',
    );
    expect(friendlyAnnounceError({ code: 'internal', message: 'INTERNAL' })).toBe('Não foi possível marcar como anunciado. Tente de novo em instantes.');
  });
});

describe('cabeçalho e card do O3', () => {
  it('título por fase', () => {
    expect(categoryTitle('closed')).toBe('Votação encerrada');
    expect(categoryTitle('announced')).toBe('Votação encerrada');
    expect(categoryTitle('final_stretch')).toBe('Votação em andamento');
  });

  it('selo: encerrada não é pública; anunciada mostra a hora', () => {
    expect(categoryHeaderTag({ phase: 'closed', announcedAtMs: null })).toEqual({ text: 'Resultado ainda não é público', tone: 'hidden' });
    expect(categoryHeaderTag({ phase: 'announced', announcedAtMs: Date.UTC(2026, 11, 20, 21, 50) })).toEqual({ text: 'Anunciado às 18:50', tone: 'open' });
    expect(categoryHeaderTag({ phase: 'open', announcedAtMs: null })).toEqual({ text: 'Aberta', tone: 'open' });
    expect(categoryHeaderTag({ phase: 'final_stretch', announcedAtMs: null })).toEqual({ text: 'Placar escondido para o público', tone: 'hidden' });
  });

  it('na frente agora: todos os empatados no topo; sem voto, ninguém', () => {
    const tie = tallyFixture({ rows: [tallyRow('a', 'Ana', 30, 40), tallyRow('b', 'Bia', 30, 40), tallyRow('c', 'Cris', 15, 20)] });
    expect(liveLeaders(tie).map((r) => r.uid)).toEqual(['a', 'b']);
    expect(liveLeaders(tallyFixture({ rows: [tallyRow('a', 'Ana', 0, 0)] }))).toEqual([]);
    expect(liveLeaders(null)).toEqual([]);
  });

  it('apuração parcial mostra a hora da última recontagem quando existe', () => {
    expect(partialTallyLabel(Date.UTC(2026, 11, 20, 18, 42))).toBe('Apuração parcial · atualizada às 15:42');
    expect(partialTallyLabel(null)).toBe('Apuração parcial');
  });

  it('ano do evento na parede de São Paulo e nome de arquivo sem acento', () => {
    expect(cardEventLabel('Copa Areia Dourada', new Date(Date.UTC(2027, 0, 1, 1, 0)))).toBe('Copa Areia Dourada · 2026');
    expect(cardEventLabel('Copa', null)).toBe('Copa');
    expect(fileSlug('Intermediário Feminino')).toBe('intermediario-feminino');
  });
});
