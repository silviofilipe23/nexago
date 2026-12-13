import {
  APP_INSTALLED_LABEL,
  ENTRY_MODE_TAGS,
  PROFILE_INCOMPLETE_LABEL,
  SELECTED_EXPLAINER,
  SELECTED_INCLUDED_NOTICE,
  competitorsLabel,
  countdownLabel,
  entrantsStat,
  everyoneStatus,
  formatLuckyNumber,
  hasSignup,
  heroImage,
  joinErrorReason,
  joinReadiness,
  missingLabel,
  myWinnings,
  normalizeRefCode,
  optionalLuckyNumber,
  parseInstagramInput,
  prizesSummary,
  raffleErrorMessage,
  raffleReturnPath,
  raffleUrl,
  raffleViewState,
  requirementLabel,
  requirementLink,
  requirementRows,
  resolveRaffleRef,
  selectedStatus,
  sortRafflesForList,
  stillMissingText,
  ticketsExplanation,
  viewStateLabel,
} from './raffle.logic';
import type { Raffle, RafflePrize, RaffleRequirement, RaffleWinner } from './raffle.model';

function req(over: Partial<RaffleRequirement> & Pick<RaffleRequirement, 'kind'>): RaffleRequirement {
  return {
    id: over.kind,
    sports: [],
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

function prize(over: Partial<RafflePrize> = {}): RafflePrize {
  return { id: 'p1', name: 'Raquete', quantity: 1, sponsorName: null, imageUrl: null, ...over };
}

function winner(over: Partial<RaffleWinner> = {}): RaffleWinner {
  return {
    slot: 0,
    prizeId: 'p1',
    uid: 'u1',
    publicName: 'Mariana S.',
    photoUrl: null,
    luckyNumber: 427,
    tickets: 3,
    status: 'pending',
    fromAlternate: false,
    ...over,
  };
}

class MemoryStorage {
  private readonly map = new Map<string, string>();
  getItem(key: string): string | null {
    return this.map.get(key) ?? null;
  }
  setItem(key: string, value: string): void {
    this.map.set(key, value);
  }
}

describe('raffle.logic', () => {
  describe('requirementLabel (tabela do contrato)', () => {
    it('escreve os automáticos', () => {
      expect(requirementLabel(req({ kind: 'profile_complete' }))).toBe('Ter cadastro completo no nexaGO');
      expect(requirementLabel(req({ kind: 'phone_verified' }))).toBe('Ter o telefone verificado');
      expect(requirementLabel(req({ kind: 'sport', sports: ['beachTennis'] }))).toBe('Jogar beach tennis');
      expect(requirementLabel(req({ kind: 'sport', sports: ['beachTennis', 'padel', 'footvolley'] }))).toBe(
        'Jogar beach tennis, padel ou futevôlei',
      );
      expect(requirementLabel(req({ kind: 'location', city: 'Goiânia', state: 'GO' }))).toBe('Morar em Goiânia/GO');
      expect(requirementLabel(req({ kind: 'location', state: 'GO' }))).toBe('Morar no GO');
      expect(requirementLabel(req({ kind: 'min_tournaments', min: 1 }))).toBe('Ter jogado 1 torneio pelo nexaGO');
      expect(requirementLabel(req({ kind: 'min_tournaments', min: 2 }))).toBe('Ter jogado 2 torneios pelo nexaGO');
      expect(requirementLabel(req({ kind: 'min_bookings', min: 3 }))).toBe(
        'Ter feito 3 reservas de quadra pelo nexaGO',
      );
      // 15/03/2026 12:00 em Brasília.
      expect(requirementLabel(req({ kind: 'account_before', beforeMs: Date.UTC(2026, 2, 15, 15) }))).toBe(
        'Ter conta no nexaGO criada até 15/03/2026',
      );
      expect(requirementLabel(req({ kind: 'gender', gender: 'M' }))).toBe('Ser do gênero masculino no cadastro');
      expect(requirementLabel(req({ kind: 'gender', gender: 'F' }))).toBe('Ser do gênero feminino no cadastro');
    });

    it('escreve os declarados', () => {
      expect(requirementLabel(req({ kind: 'follow', handle: '@dropshotbrasil' }))).toBe('Seguir @dropshotbrasil');
      expect(requirementLabel(req({ kind: 'post_tag', handle: '@nexago.app' }))).toBe('Postar e marcar @nexago.app');
      expect(requirementLabel(req({ kind: 'comment', url: 'https://instagram.com/p/x' }))).toBe(
        'Comentar no post (https://instagram.com/p/x)',
      );
      expect(requirementLabel(req({ kind: 'custom', text: 'Usar a camisa do evento' }))).toBe('Usar a camisa do evento');
    });
  });

  it('requirementLink leva ao perfil ou ao post, e ignora link que não é https', () => {
    expect(requirementLink(req({ kind: 'follow', handle: '@dropshotbrasil' }))).toEqual({
      href: 'https://instagram.com/dropshotbrasil',
      label: 'Abrir Instagram',
    });
    expect(requirementLink(req({ kind: 'comment', url: 'https://instagram.com/p/x' }))?.label).toBe('Abrir o post');
    expect(requirementLink(req({ kind: 'comment', url: 'javascript:alert(1)' }))).toBeNull();
    expect(requirementLink(req({ kind: 'phone_verified' }))).toBeNull();
  });

  it('requirementRows junta a checagem do servidor e só oferece atalho para o que falta', () => {
    const rows = requirementRows(
      [req({ kind: 'profile_complete' }), req({ kind: 'min_tournaments', min: 2 }), req({ kind: 'follow', handle: '@x' })],
      [
        { requirementId: 'profile_complete', met: true, progress: null },
        { requirementId: 'min_tournaments', met: false, progress: '1 de 2 torneios' },
        { requirementId: 'follow', met: null, progress: null },
      ],
    );
    expect(rows.map((r) => [r.met, r.declared, r.action])).toEqual([
      [true, false, null],
      [false, false, 'tournaments'],
      [null, true, null],
    ]);
    expect(rows[1]!.progress).toBe('1 de 2 torneios');
    // Deslogado: sem checagem, nada aparece como cumprido ou faltando.
    expect(requirementRows([req({ kind: 'phone_verified' })], null)[0]!.met).toBeNull();
  });

  describe('raffleViewState', () => {
    const now = Date.UTC(2026, 11, 8);
    it('deriva o estado da tela', () => {
      expect(raffleViewState({ status: 'open', closesAtMs: now + 1 }, now)).toBe('open');
      expect(raffleViewState({ status: 'open', closesAtMs: now }, now)).toBe('awaiting_draw');
      expect(raffleViewState({ status: 'closed', closesAtMs: now + 1 }, now)).toBe('awaiting_draw');
      expect(raffleViewState({ status: 'drawn', closesAtMs: now }, now)).toBe('drawn');
      expect(raffleViewState({ status: 'cancelled', closesAtMs: now + 1 }, now)).toBe('cancelled');
      expect(raffleViewState({ status: 'draft', closesAtMs: now + 1 }, now)).toBe('unavailable');
    });
  });

  it('countdownLabel em dias, horas e minutos', () => {
    const now = 0;
    const min = 60_000;
    expect(countdownLabel((12 * 24 + 4) * 60 * min, now)).toBe('12d 04h');
    expect(countdownLabel((3 * 60 + 20) * min, now)).toBe('3h 20min');
    expect(countdownLabel(45 * min, now)).toBe('45min');
    expect(countdownLabel(10_000, now)).toBe('1min');
    expect(countdownLabel(0, now)).toBeNull();
  });

  it('heroImage usa a capa; sem capa, a primeira foto de prêmio', () => {
    expect(heroImage({ coverUrl: 'c.jpg', prizes: [prize({ imageUrl: 'p.jpg' })] })).toBe('c.jpg');
    expect(heroImage({ coverUrl: null, prizes: [prize(), prize({ id: 'p2', imageUrl: 'p2.jpg' })] })).toBe('p2.jpg');
    expect(heroImage({ coverUrl: null, prizes: [prize()] })).toBeNull();
  });

  it('prizesSummary conta prêmios e ganhadores', () => {
    expect(prizesSummary([prize({ quantity: 1 }), prize({ id: 'p2', quantity: 2 }), prize({ id: 'p3' })])).toBe(
      '3 prêmios · 4 ganhadores',
    );
    expect(prizesSummary([prize()])).toBe('1 prêmio · 1 ganhador');
  });

  it('sortRafflesForList: abertos (prazo mais perto), aguardando, sorteados mais novos', () => {
    const now = 1_000;
    const list = sortRafflesForList(
      [
        { id: 'drawnOld', status: 'drawn', closesAtMs: 10, drawnAtMs: 100 },
        { id: 'openLate', status: 'open', closesAtMs: 9_000, drawnAtMs: null },
        { id: 'closed', status: 'closed', closesAtMs: 2_000, drawnAtMs: null },
        { id: 'drawnNew', status: 'drawn', closesAtMs: 10, drawnAtMs: 500 },
        { id: 'openSoon', status: 'open', closesAtMs: 2_000, drawnAtMs: null },
      ] as (Pick<Raffle, 'status' | 'closesAtMs' | 'drawnAtMs'> & { id: string })[],
      now,
    );
    expect(list.map((r) => r.id)).toEqual(['openSoon', 'openLate', 'closed', 'drawnNew', 'drawnOld']);
  });

  it('myWinnings ignora desclassificado e outro atleta', () => {
    const raffle = {
      prizes: [prize({ imageUrl: 'r.jpg' })],
      winners: [winner(), winner({ slot: 1, uid: 'u2' }), winner({ slot: 2, status: 'disqualified' })],
    };
    const wins = myWinnings(raffle, 'u1');
    expect(wins.length).toBe(1);
    expect(wins[0]!.prize?.imageUrl).toBe('r.jpg');
    expect(myWinnings(raffle, null)).toEqual([]);
  });

  it('formatLuckyNumber tem 4 dígitos', () => {
    expect(formatLuckyNumber(427)).toBe('0427');
    expect(formatLuckyNumber(12345)).toBe('12345');
  });

  it('optionalLuckyNumber: sem número (everyone) não vira "0000"', () => {
    expect(optionalLuckyNumber(427)).toBe('0427');
    expect(optionalLuckyNumber(null)).toBeNull();
    expect(optionalLuckyNumber(undefined)).toBeNull();
  });

  describe('modalidade "todo mundo" (everyone)', () => {
    const reqs = [req({ kind: 'phone_verified' }), req({ kind: 'location', state: 'GO' })];

    it('requirementRows acrescenta "Ter o app nexaGO instalado" só no everyone', () => {
      const guestRows = requirementRows(reqs, null, 'everyone');
      expect(guestRows.map((r) => r.id)).toEqual(['phone_verified', 'location', 'app_installed']);
      expect(guestRows[2]!.title).toBe(APP_INSTALLED_LABEL);
      expect(APP_INSTALLED_LABEL).toBe('Ter o app nexaGO instalado');
      expect(guestRows[2]!.requirement).toBeNull();
      expect(guestRows[2]!.met).toBeNull();
      expect(guestRows[2]!.action).toBeNull();

      const checked = requirementRows(reqs, [{ requirementId: 'app_installed', met: false, progress: null }], 'everyone');
      expect(checked[2]!.met).toBeFalse();
      expect(checked[2]!.action).toBe('app');

      expect(requirementRows(reqs, null).map((r) => r.id)).toEqual(['phone_verified', 'location']);
      expect(requirementRows(reqs, null, 'signup').length).toBe(2);
    });

    it('everyoneStatus: concorrendo, o que falta e cadastro incompleto', () => {
      const rows = requirementRows(
        reqs,
        [
          { requirementId: 'phone_verified', met: true, progress: null },
          { requirementId: 'location', met: false, progress: null },
          { requirementId: 'app_installed', met: false, progress: null },
        ],
        'everyone',
      );
      expect(everyoneStatus(rows, { eligible: false, participating: false })).toEqual({
        participating: false,
        missing: ['Morar no GO', APP_INSTALLED_LABEL],
        profileIncomplete: false,
      });
      expect(everyoneStatus(rows, { eligible: true, participating: true })).toEqual({
        participating: true,
        missing: [],
        profileIncomplete: false,
      });

      const allMet = requirementRows(reqs, [
        { requirementId: 'phone_verified', met: true, progress: null },
        { requirementId: 'location', met: true, progress: null },
        { requirementId: 'app_installed', met: true, progress: null },
      ], 'everyone');
      expect(everyoneStatus(allMet, { eligible: true, participating: false })).toEqual({
        participating: false,
        missing: [PROFILE_INCOMPLETE_LABEL],
        profileIncomplete: true,
      });
    });

    it('stillMissingText junta o que falta numa frase', () => {
      expect(stillMissingText([APP_INSTALLED_LABEL])).toBe('Ainda falta: ter o app nexaGO instalado.');
      expect(stillMissingText(['Morar no GO', APP_INSTALLED_LABEL, PROFILE_INCOMPLETE_LABEL])).toBe(
        'Ainda falta: morar no GO, ter o app nexaGO instalado e concluir seu cadastro no nexaGO.',
      );
      expect(stillMissingText([])).toContain('Ainda falta');
    });

    it('entrantsStat: "Vale para todos" antes do sorteio e quantos concorreram depois', () => {
      const proof = { entriesDigest: 'abc', entrantCount: 1284, ticketCount: 1284 };
      expect(entrantsStat({ entryMode: 'everyone', entrantCount: 0, drawProof: null }, 'open')).toEqual({
        label: 'Participação',
        value: 'Vale para todos',
      });
      expect(entrantsStat({ entryMode: 'everyone', entrantCount: 0, drawProof: proof }, 'drawn')).toEqual({
        label: 'Concorreram',
        value: '1.284 atletas',
      });
      expect(entrantsStat({ entryMode: 'signup', entrantCount: 1284, drawProof: null }, 'open')).toEqual({
        label: 'Participando',
        value: '1.284',
      });
      expect(competitorsLabel({ entryMode: 'everyone', drawProof: proof })).toBe('Concorreram 1.284 atletas');
      expect(competitorsLabel({ entryMode: 'signup', drawProof: proof })).toBeNull();
      expect(competitorsLabel({ entryMode: 'everyone', drawProof: null })).toBeNull();
    });

    it('rótulos de estado e da modalidade', () => {
      expect(viewStateLabel('open', 'signup')).toBe('Inscrições abertas');
      expect(viewStateLabel('open', 'everyone')).toBe('Sorteio aberto');
      expect(viewStateLabel('drawn', 'everyone')).toBe('Resultado saiu');
      expect(ENTRY_MODE_TAGS).toEqual({ signup: 'Inscrição', everyone: 'Todo mundo', selected: 'Atletas escolhidos' });
    });
  });

  describe('modalidade "atletas escolhidos" (selected)', () => {
    it('não tem inscrição: só signup tem o "Participar"', () => {
      expect(hasSignup('signup')).toBeTrue();
      expect(hasSignup('everyone')).toBeFalse();
      expect(hasSignup('selected')).toBeFalse();
    });

    it('aberto vira "Sorteio aberto" (não "Inscrições abertas")', () => {
      expect(viewStateLabel('open', 'selected')).toBe('Sorteio aberto');
      expect(viewStateLabel('awaiting_draw', 'selected')).toBe('Aguardando o sorteio');
    });

    it('o placar conta os escolhidos (entrantCount)', () => {
      expect(entrantsStat({ entryMode: 'selected', entrantCount: 40, drawProof: null }, 'open')).toEqual({
        label: 'Participando',
        value: '40',
      });
    });

    it('selectedStatus: escolhido vê o aviso da equipe; quem não foi, que é só para convidados', () => {
      const entry = { uid: 'u1', publicName: 'Ana', luckyNumber: 7, tickets: 1, refCode: 'ESC123', referralCount: 0, instagramHandle: null };
      expect(selectedStatus({ entryMode: 'selected', participating: true, entry })).toEqual({
        included: true,
        message: SELECTED_INCLUDED_NOTICE,
      });
      expect(selectedStatus({ entryMode: 'selected', participating: false, entry: null })).toEqual({
        included: false,
        message: SELECTED_EXPLAINER,
      });
      expect(SELECTED_EXPLAINER).toBe('Este sorteio é só para atletas convidados pela equipe nexaGO.');
    });

    it('selectedStatus: a entrada vale mesmo sem participating (servidor antigo)', () => {
      const entry = { uid: 'u1', publicName: 'Ana', luckyNumber: 7, tickets: 1, refCode: 'ESC123', referralCount: 0, instagramHandle: null };
      expect(selectedStatus({ entryMode: 'selected', participating: false, entry })?.included).toBeTrue();
    });

    it('selectedStatus é null fora do selected', () => {
      expect(selectedStatus({ entryMode: 'signup', participating: true, entry: null })).toBeNull();
      expect(selectedStatus({ entryMode: 'everyone', participating: true, entry: null })).toBeNull();
    });
  });

  describe('indicação (?ref=)', () => {
    it('normalizeRefCode aceita 6 caracteres [A-Z0-9]', () => {
      expect(normalizeRefCode(' mari77 ')).toBe('MARI77');
      expect(normalizeRefCode('MARI7')).toBeNull();
      expect(normalizeRefCode('MARI7!')).toBeNull();
      expect(normalizeRefCode(null)).toBeNull();
    });

    it('resolveRaffleRef guarda o ref do link e devolve depois do login (sem ?ref= na URL)', () => {
      const storage = new MemoryStorage();
      expect(resolveRaffleRef('r7Kq2AbCdE', 'mari77', storage)).toBe('MARI77');
      expect(resolveRaffleRef('r7Kq2AbCdE', null, storage)).toBe('MARI77');
      expect(resolveRaffleRef('outroSort1', null, storage)).toBeNull();
      expect(resolveRaffleRef('r7Kq2AbCdE', 'lixo', storage)).toBe('MARI77');
    });

    it('resolveRaffleRef segue sem storage (modo privado)', () => {
      expect(resolveRaffleRef('r7Kq2AbCdE', 'MARI77', null)).toBe('MARI77');
      expect(resolveRaffleRef('r7Kq2AbCdE', null, null)).toBeNull();
    });

    it('monta o link pessoal e o caminho de volta do login', () => {
      expect(raffleUrl('r7Kq2AbCdE', 'MARI77')).toBe('https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE?ref=MARI77');
      expect(raffleUrl('r7Kq2AbCdE')).toBe('https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE');
      expect(raffleReturnPath('r7Kq2AbCdE', 'MARI77')).toBe('/sorteios/r7Kq2AbCdE?ref=MARI77');
      expect(raffleReturnPath('r7Kq2AbCdE', null)).toBe('/sorteios/r7Kq2AbCdE');
    });

    it('ticketsExplanation explica bônus e o que ainda dá para ganhar', () => {
      const referral = { enabled: true, ticketsPerReferral: 1, maxBonusTickets: 10 };
      expect(ticketsExplanation({ tickets: 3 }, referral)).toBe(
        '1 por participar + 2 de amigos que entraram pelo seu link. Ainda dá para ganhar mais 8.',
      );
      expect(ticketsExplanation({ tickets: 1 }, referral)).toBe('1 por participar. Ainda dá para ganhar mais 10.');
      expect(ticketsExplanation({ tickets: 11 }, referral)).toContain('máximo');
      expect(ticketsExplanation({ tickets: 1 }, { ...referral, enabled: false })).toBe('1 por participar.');
    });
  });

  describe('entrar', () => {
    const requirements = [req({ kind: 'profile_complete' }), req({ kind: 'follow', handle: '@x' })];
    const checks = [
      { requirementId: 'profile_complete', met: true, progress: null },
      { requirementId: 'follow', met: null, progress: null },
    ];

    it('parseInstagramInput segue a régua do servidor', () => {
      expect(parseInstagramInput(' @Mari.BT ')).toEqual({ handle: '@mari.bt', valid: true });
      expect(parseInstagramInput('')).toEqual({ handle: null, valid: false });
      expect(parseInstagramInput('instagram.com/mari')).toEqual({ handle: null, valid: false });
    });

    it('joinReadiness pede confirmação dos declarados e o Instagram', () => {
      expect(joinReadiness(requirements, checks, new Set(), '')).toEqual({
        ready: false,
        missing: 1,
        needsInstagram: true,
        instagramOk: false,
      });
      expect(joinReadiness(requirements, checks, new Set(['follow']), '').ready).toBeFalse();
      expect(joinReadiness(requirements, checks, new Set(['follow']), '@mari').ready).toBeTrue();
      expect(joinReadiness([req({ kind: 'custom', text: 'x' })], [], new Set(['custom']), '')).toEqual({
        ready: true,
        missing: 0,
        needsInstagram: false,
        instagramOk: true,
      });
    });

    it('automático não cumprido segura o botão', () => {
      const unmet = [{ requirementId: 'profile_complete', met: false, progress: null }];
      expect(joinReadiness([req({ kind: 'profile_complete' })], unmet, new Set(), '').missing).toBe(1);
      expect(missingLabel(1)).toBe('Falta 1 requisito');
      expect(missingLabel(3)).toBe('Faltam 3 requisitos');
    });
  });

  describe('erros', () => {
    const precondition = (reason: string) => ({
      code: 'functions/failed-precondition',
      message: 'Qualquer coisa',
      details: { reason },
    });

    it('traduz o motivo do joinRaffle', () => {
      expect(joinErrorReason(precondition('closed'))).toBe('closed');
      expect(raffleErrorMessage(precondition('missing_instagram'), 'x')).toBe(
        'Informe seu @ do Instagram para a equipe conferir.',
      );
      expect(raffleErrorMessage(precondition('requirements_unmet'), 'x')).toBe(
        'Você ainda não cumpre todos os requisitos.',
      );
      expect(joinErrorReason({ code: 'functions/internal' })).toBeNull();
    });

    it('no_signup_needed (joinRaffle num sorteio everyone) vira frase em português', () => {
      expect(joinErrorReason(precondition('no_signup_needed'))).toBe('no_signup_needed');
      expect(raffleErrorMessage(precondition('no_signup_needed'), 'x')).toBe(
        'Este sorteio vale para todos os atletas nexaGO: não precisa se inscrever.',
      );
    });

    it('invite_only (joinRaffle num sorteio selected) diz que é só para convidados', () => {
      expect(joinErrorReason(precondition('invite_only'))).toBe('invite_only');
      expect(raffleErrorMessage(precondition('invite_only'), 'x')).toBe(SELECTED_EXPLAINER);
    });

    it('nunca mostra o erro cru', () => {
      expect(raffleErrorMessage({ code: 'functions/not-found', message: 'NOT FOUND' }, 'Tente de novo.')).toBe(
        'Tente de novo.',
      );
      expect(raffleErrorMessage({ code: 'functions/internal', message: 'internal' }, 'Tente de novo.')).toBe(
        'Tente de novo.',
      );
      expect(raffleErrorMessage(new Error('boom'), 'Tente de novo.')).toBe('Tente de novo.');
      expect(raffleErrorMessage({ code: 'functions/unauthenticated' }, 'x')).toContain('sessão expirou');
      expect(raffleErrorMessage({ code: 'functions/unavailable' }, 'x')).toContain('Sem conexão');
      expect(
        raffleErrorMessage({ code: 'functions/not-found', message: 'Sorteio não encontrado.' }, 'x'),
      ).toBe('Sorteio não encontrado.');
    });
  });
});
