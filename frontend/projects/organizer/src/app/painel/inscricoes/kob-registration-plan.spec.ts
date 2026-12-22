import { inscricoesWords } from './inscricoes-words';
import { isAthleteList, kobRegistrationPlan } from './kob-registration-plan';

const CONFIG = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };
const kob = { bracketFormat: 'king_of_beach' };
const duplas = { bracketFormat: 'groups_knockout' };

describe('plano das inscrições do Rei/Rainha da Praia', () => {
  it('mostra os grupos do plano e quantas pagas faltam', () => {
    expect(kobRegistrationPlan(CONFIG, 6)).toEqual({ paid: 6, planned: 8, groups: '2 grupos de 4 atletas', hint: 'Faltam 2 atletas para fechar o plano.' });
    expect(kobRegistrationPlan(CONFIG, 7).hint).toBe('Falta 1 atleta para fechar o plano.');
  });

  it('plano fechado e plano estourado', () => {
    expect(kobRegistrationPlan(CONFIG, 8).hint).toBe('Plano completo.');
    expect(kobRegistrationPlan(CONFIG, 10).hint).toBe('2 atletas além do plano: ajuste os grupos ao gerar.');
  });

  it('grupo único no singular; sem config gravada usa o padrão do formato', () => {
    expect(kobRegistrationPlan({ ...CONFIG, groupCount: 1 }, 0).groups).toBe('1 grupo de 4 atletas');
    expect(kobRegistrationPlan(null, 0).planned).toBe(8);
  });

  it('a lista é de atletas quando a categoria em foco, ou todas, é do formato', () => {
    expect(isAthleteList([kob, duplas], kob)).toBeTrue();
    expect(isAthleteList([kob, duplas], duplas)).toBeFalse();
    expect(isAthleteList([kob, duplas], null)).toBeFalse();
    expect(isAthleteList([kob, kob], null)).toBeTrue();
    expect(isAthleteList([], null)).toBeFalse();
  });

  it('as palavras da lista de atletas não falam de dupla nem de equipe', () => {
    const { count, ...texts } = inscricoesWords(true);
    expect(Object.values(texts).join(' ').toLowerCase()).not.toMatch(/dupla|equipe|parceir/);
    expect([count(1), count(3)]).toEqual(['1 atleta', '3 atletas']);
    expect(inscricoesWords(false).title).toBe('Inscrições');
    expect(inscricoesWords(false).count(2)).toBe('2 inscrições');
  });
});
