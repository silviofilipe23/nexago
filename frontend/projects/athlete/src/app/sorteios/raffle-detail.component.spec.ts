import { Component, input, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, Router, convertToParamMap, provideRouter } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { RAFFLE_API, type RaffleApi } from './data/raffle-api';
import { RaffleDetailComponent } from './raffle-detail.component';
import { raffleFromDoc, type Raffle, type RaffleEligibility } from './raffle.model';

/** A casca do portal monta o menu e ouve convites — abriria WebChannel do Firestore no Karma. */
@Component({ selector: 'app-at-panel-shell', template: '<ng-content />' })
class PanelShellStubComponent {
  readonly userName = input('Atleta');
  readonly guest = input(false);
}

const RAFFLE_ID = 'r7Kq2AbCdE';
const DAY = 86_400_000;

function raffle(over: Record<string, unknown> = {}): Raffle {
  return raffleFromDoc(RAFFLE_ID, {
    title: 'Kit Drop Shot de verão',
    status: 'open',
    closesAt: Date.now() + 3 * DAY,
    prizes: [
      { id: 'p1', name: 'Raquete Conqueror', quantity: 1, imageUrl: 'https://img.example.com/raquete.jpg' },
      { id: 'p2', name: 'Tubo de bolas', quantity: 2 },
    ],
    requirements: [
      { id: 'r1', kind: 'min_tournaments', min: 2 },
      { id: 'r2', kind: 'follow', handle: '@dropshotbrasil' },
    ],
    referral: { enabled: true, ticketsPerReferral: 1, maxBonusTickets: 10 },
    entrantCount: 1284,
    ...over,
  })!;
}

const ENTRY = {
  uid: 'u1',
  publicName: 'Mariana S.',
  luckyNumber: 427,
  tickets: 3,
  refCode: 'MARI77',
  referralCount: 2,
  instagramHandle: '@mari.bt',
};

describe('RaffleDetailComponent', () => {
  let api: jasmine.SpyObj<RaffleApi>;

  async function render(opts: {
    doc: Raffle | null;
    uid: string | null;
    eligibility?: RaffleEligibility;
    query?: Record<string, string>;
  }): Promise<{ host: HTMLElement; detect: () => Promise<void> }> {
    try {
      sessionStorage.removeItem(`nexago-raffle-ref:${RAFFLE_ID}`);
    } catch {
      /* sem storage */
    }
    api = jasmine.createSpyObj<RaffleApi>('RaffleApi', [
      'watchRaffle',
      'listRaffles',
      'getEligibility',
      'join',
      'fetchInstagramHandle',
    ]);
    api.watchRaffle.and.callFake(async (_id, next) => {
      next(opts.doc);
      return () => undefined;
    });
    api.getEligibility.and.resolveTo(
      opts.eligibility ?? { entryMode: 'signup', checks: [], eligible: true, participating: false, entry: null },
    );
    api.fetchInstagramHandle.and.resolveTo(null);
    const user = opts.uid ? { uid: opts.uid, displayName: 'Mariana Souza', email: null } : null;
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: RAFFLE_API, useValue: api },
        {
          provide: AuthService,
          useValue: {
            user: signal(user),
            authReady: signal(true),
            isAuthenticated: signal(!!user),
          },
        },
        {
          provide: ActivatedRoute,
          useValue: {
            snapshot: {
              paramMap: convertToParamMap({ raffleId: RAFFLE_ID }),
              queryParamMap: convertToParamMap(opts.query ?? {}),
            },
          },
        },
      ],
    }).overrideComponent(RaffleDetailComponent, {
      remove: { imports: [AtPanelShellComponent] },
      add: { imports: [PanelShellStubComponent] },
    });
    const fixture = TestBed.createComponent(RaffleDetailComponent);
    const detect = async () => {
      await fixture.whenStable();
      await new Promise((resolve) => setTimeout(resolve));
      await fixture.whenStable();
    };
    await detect();
    return { host: fixture.nativeElement as HTMLElement, detect };
  }

  const text = (host: HTMLElement) => host.textContent!.replace(/\s+/g, ' ');

  it('visitante vê prêmios e requisitos, e "Quero participar" vai ao cadastro com o ref', async () => {
    const { host } = await render({ doc: raffle(), uid: null, query: { ref: 'mari77' } });
    expect(text(host)).toContain('Kit Drop Shot de verão');
    expect(text(host)).toContain('Raquete Conqueror');
    expect(text(host)).toContain('Ter jogado 2 torneios pelo nexaGO');
    expect(text(host)).toContain('Seguir @dropshotbrasil');
    expect(api.getEligibility).not.toHaveBeenCalled();

    const navigate = spyOn(TestBed.inject(Router), 'navigate').and.resolveTo(true);
    const cta = Array.from(host.querySelectorAll('button')).find((b) => b.textContent!.includes('Quero participar'));
    cta!.click();
    expect(navigate).toHaveBeenCalledWith(['/cadastro'], {
      queryParams: { redirect: `/sorteios/${RAFFLE_ID}?ref=MARI77` },
    });
  });

  it('logado: mostra o que falta, pede confirmação e Instagram, e entra com o ref', async () => {
    const { host, detect } = await render({
      doc: raffle(),
      uid: 'u1',
      query: { ref: 'MARI77' },
      eligibility: {
        checks: [
          { requirementId: 'r1', met: true, progress: '2 de 2 torneios' },
          { requirementId: 'r2', met: null, progress: null },
        ],
        eligible: true,
        entryMode: 'signup',
        participating: false,
        entry: null,
      },
    });
    expect(text(host)).toContain('Cumprido · 2 de 2 torneios');
    const join = () =>
      Array.from(host.querySelectorAll('button')).find((b) => b.textContent!.includes('Participar do sorteio'))!;
    expect(join().disabled).toBeTrue();

    const checkbox = host.querySelector<HTMLInputElement>('input[type="checkbox"]')!;
    checkbox.checked = true;
    checkbox.dispatchEvent(new Event('change'));
    const instagram = host.querySelector<HTMLInputElement>('input[type="text"]')!;
    instagram.value = '@Mari.BT';
    instagram.dispatchEvent(new Event('input'));
    await detect();
    expect(join().disabled).toBeFalse();

    api.join.and.resolveTo({ entry: ENTRY, alreadyJoined: false });
    join().click();
    await detect();
    expect(api.join).toHaveBeenCalledWith({
      raffleId: RAFFLE_ID,
      declaredRequirementIds: ['r2'],
      instagramHandle: '@mari.bt',
      ref: 'MARI77',
    });
    expect(text(host)).toContain('0427');
    expect(text(host)).toContain(`https://atleta.nexago.com.br/sorteios/${RAFFLE_ID}?ref=MARI77`);
  });

  it('erro do joinRaffle vira frase, nunca o erro cru', async () => {
    const { host, detect } = await render({
      doc: raffle({ requirements: [{ id: 'r3', kind: 'custom', text: 'Usar a camisa' }] }),
      uid: 'u1',
      eligibility: {
        entryMode: 'signup',
        checks: [{ requirementId: 'r3', met: null, progress: null }],
        eligible: true,
        participating: false,
        entry: null,
      },
    });
    const checkbox = host.querySelector<HTMLInputElement>('input[type="checkbox"]')!;
    checkbox.checked = true;
    checkbox.dispatchEvent(new Event('change'));
    await detect();
    api.join.and.rejectWith({
      code: 'functions/failed-precondition',
      message: 'FAILED_PRECONDITION',
      details: { reason: 'closed' },
    });
    Array.from(host.querySelectorAll('button')).find((b) => b.textContent!.includes('Participar'))!.click();
    await detect();
    expect(text(host)).toContain('As inscrições deste sorteio já encerraram.');
    expect(text(host)).not.toContain('FAILED_PRECONDITION');
  });

  it('sorteado: "Você ganhou!" para o ganhador e o resultado público', async () => {
    const { host } = await render({
      doc: raffle({
        status: 'drawn',
        closesAt: Date.now() - DAY,
        drawnAt: Date.now() - 1000,
        winners: [
          { slot: 0, prizeId: 'p1', uid: 'u1', publicName: 'Mariana S.', luckyNumber: 427, status: 'pending' },
          { slot: 1, prizeId: 'p2', uid: 'u2', publicName: 'Pedro A.', luckyNumber: 12, status: 'pending' },
        ],
        drawProof: { entriesDigest: 'abc123', entrantCount: 2, ticketCount: 4 },
      }),
      uid: 'u1',
      eligibility: { entryMode: 'signup', checks: [], eligible: true, participating: true, entry: ENTRY },
    });
    expect(text(host)).toContain('Você ganhou!');
    expect(text(host)).toContain('Número da sorte 0427');
    expect(text(host)).toContain('nº 0012');
    expect(host.querySelector('.rd-win-photo')?.getAttribute('src')).toBe('https://img.example.com/raquete.jpg');
    expect(text(host)).toContain('Pedro A.');
    expect(text(host)).toContain('abc123');
    expect(text(host)).not.toContain('Convide e ganhe chances');
  });

  it('cancelado mostra o motivo', async () => {
    const { host } = await render({
      doc: raffle({ status: 'cancelled', cancelReason: 'Apoiador desistiu.' }),
      uid: null,
    });
    expect(text(host)).toContain('Este sorteio foi cancelado');
    expect(text(host)).toContain('Apoiador desistiu.');
  });

  it('signup: visitante vê "Participando" com o número de inscritos e nada do modo todo mundo', async () => {
    const { host } = await render({ doc: raffle(), uid: null });
    expect(text(host)).toContain('Participando');
    expect(text(host)).toContain('1.284');
    expect(text(host)).toContain('Inscrições abertas');
    expect(text(host)).not.toContain('Ter o app nexaGO instalado');
    expect(text(host)).not.toContain('Vale para todos');
  });

  describe('modalidade todo mundo (everyone)', () => {
    const everyoneDoc = (over: Record<string, unknown> = {}) =>
      raffle({
        entryMode: 'everyone',
        requirements: [{ id: 'r1', kind: 'location', state: 'GO' }],
        referral: { enabled: false, ticketsPerReferral: 1, maxBonusTickets: 1 },
        entrantCount: 0,
        drawAt: Date.now() + 5 * DAY,
        ...over,
      });

    const everyoneEligibility = (over: Partial<RaffleEligibility> = {}): RaffleEligibility => ({
      entryMode: 'everyone',
      checks: [
        { requirementId: 'r1', met: true, progress: null },
        { requirementId: 'app_installed', met: true, progress: null },
      ],
      eligible: true,
      participating: true,
      entry: null,
      ...over,
    });

    const buttonOrLink = (host: HTMLElement, label: string) =>
      Array.from(host.querySelectorAll<HTMLElement>('a, button')).find((el) => el.textContent!.includes(label)) ?? null;

    it('visitante: vale para todos, sem inscrição; entra para conferir ou baixa o app', async () => {
      const { host } = await render({ doc: everyoneDoc(), uid: null });
      expect(text(host)).toContain(
        'Este sorteio vale para todos os atletas nexaGO ativos com o app instalado — não precisa se inscrever.',
      );
      expect(text(host)).toContain('Morar no GO');
      expect(text(host)).toContain('Ter o app nexaGO instalado');
      expect(text(host)).toContain('Vale para todos');
      expect(text(host)).not.toContain('Participando');
      expect(text(host)).not.toContain('Inscrições abertas');
      expect(buttonOrLink(host, 'Quero participar')).toBeNull();
      expect(buttonOrLink(host, 'Participar do sorteio')).toBeNull();

      const login = buttonOrLink(host, 'Entrar para ver se você está concorrendo');
      expect(login?.getAttribute('href')).toBe(`/entrar?redirect=${encodeURIComponent(`/sorteios/${RAFFLE_ID}`)}`);
      expect(buttonOrLink(host, 'Baixar o app')?.getAttribute('href')).toBe('https://nexago.com.br/baixar');
      expect(api.getEligibility).not.toHaveBeenCalled();
    });

    it('logado e concorrendo: "Você está concorrendo", sem botão, número ou convite', async () => {
      const { host } = await render({ doc: everyoneDoc(), uid: 'u1', eligibility: everyoneEligibility() });
      expect(text(host)).toContain('Você está concorrendo');
      expect(text(host)).not.toContain('Ainda falta');
      expect(buttonOrLink(host, 'Participar do sorteio')).toBeNull();
      expect(text(host)).not.toContain('Número da sorte');
      expect(text(host)).not.toContain('Convide');
    });

    it('logado sem o app: checklist com "Baixar o app" e o que falta', async () => {
      const { host } = await render({
        doc: everyoneDoc(),
        uid: 'u1',
        eligibility: everyoneEligibility({
          checks: [
            { requirementId: 'r1', met: true, progress: null },
            { requirementId: 'app_installed', met: false, progress: null },
          ],
          eligible: false,
          participating: false,
        }),
      });
      expect(text(host)).toContain('Ainda falta: ter o app nexaGO instalado.');
      expect(text(host)).not.toContain('Você está concorrendo');
      const cta = host.querySelector<HTMLAnchorElement>('.rd-req-cta');
      expect(cta?.textContent).toContain('Baixar o app');
      expect(cta?.getAttribute('href')).toBe('https://nexago.com.br/baixar');
    });

    it('logado, cumpre tudo mas cadastro incompleto: pede para concluir o cadastro', async () => {
      const { host } = await render({
        doc: everyoneDoc(),
        uid: 'u1',
        eligibility: everyoneEligibility({ participating: false }),
      });
      expect(text(host)).toContain('Ainda falta: concluir seu cadastro no nexaGO.');
      expect(buttonOrLink(host, 'Completar cadastro')?.getAttribute('href')).toBe('/perfil');
    });

    it('sorteado: ganhadores sem número da sorte, total que concorreu e "Você ganhou!"', async () => {
      const { host } = await render({
        doc: everyoneDoc({
          status: 'drawn',
          closesAt: Date.now() - DAY,
          drawnAt: Date.now() - 1000,
          winners: [
            { slot: 0, prizeId: 'p1', uid: 'u1', publicName: 'Mariana S.', luckyNumber: null, status: 'pending' },
            { slot: 1, prizeId: 'p2', uid: 'u2', publicName: 'Pedro A.', luckyNumber: null, status: 'pending' },
          ],
          alternatesList: [{ uid: 'u3', publicName: 'Bia C.', luckyNumber: null }],
          drawProof: { entriesDigest: 'abc123', entrantCount: 812, ticketCount: 812 },
        }),
        uid: 'u1',
        eligibility: everyoneEligibility(),
      });
      expect(text(host)).toContain('Você ganhou!');
      expect(text(host)).toContain('Pedro A.');
      expect(text(host)).toContain('Bia C.');
      expect(text(host)).toContain('Concorreram 812 atletas');
      expect(text(host)).not.toContain('0000');
      expect(text(host)).not.toContain('nº');
      expect(text(host)).not.toContain('Número da sorte');
      expect(text(host)).not.toContain('Você está concorrendo');
    });
  });

  describe('modalidade atletas escolhidos (selected)', () => {
    const selectedDoc = () =>
      raffle({
        entryMode: 'selected',
        requirements: [{ id: 'r1', kind: 'location', state: 'GO' }],
        referral: { enabled: false, ticketsPerReferral: 1, maxBonusTickets: 1 },
        entrantCount: 40,
      });
    const selectedEligibility = (over: Partial<RaffleEligibility> = {}): RaffleEligibility => ({
      entryMode: 'selected',
      checks: [{ requirementId: 'r1', met: true, progress: null }],
      eligible: true,
      participating: false,
      entry: null,
      ...over,
    });
    const hasButton = (host: HTMLElement, label: string) =>
      Array.from(host.querySelectorAll('a, button')).some((el) => el.textContent!.includes(label));

    it('escolhido: número da sorte e aviso de que foi incluído pela equipe, sem "Participar"', async () => {
      const { host } = await render({
        doc: selectedDoc(),
        uid: 'u1',
        eligibility: selectedEligibility({ participating: true, entry: { ...ENTRY, tickets: 1 } }),
      });
      expect(text(host)).toContain('Você está participando');
      expect(text(host)).toContain('0427');
      expect(text(host)).toContain('Você foi incluído neste sorteio pela equipe nexaGO.');
      expect(hasButton(host, 'Participar do sorteio')).toBeFalse();
      expect(text(host)).not.toContain('Convide');
    });

    it('não escolhido: só para convidados, sem checklist de requisitos nem "Participar"', async () => {
      const { host } = await render({ doc: selectedDoc(), uid: 'u1', eligibility: selectedEligibility() });
      expect(text(host)).toContain('Este sorteio é só para atletas convidados pela equipe nexaGO.');
      expect(text(host)).toContain('Sorteio aberto');
      expect(text(host)).not.toContain('Morar no GO');
      expect(text(host)).not.toContain('Inscrições abertas');
      expect(hasButton(host, 'Participar do sorteio')).toBeFalse();
      expect(host.querySelector('.rd-reqs')).toBeNull();
    });

    it('visitante: só para convidados e entra para ver se foi escolhido', async () => {
      const { host } = await render({ doc: selectedDoc(), uid: null });
      expect(text(host)).toContain('Este sorteio é só para atletas convidados pela equipe nexaGO.');
      expect(hasButton(host, 'Quero participar')).toBeFalse();
      expect(hasButton(host, 'Entrar para ver se você foi escolhido')).toBeTrue();
      expect(text(host)).not.toContain('Morar no GO');
    });
  });

  it('link sem sorteio mostra "não encontrado"', async () => {
    const { host } = await render({ doc: null, uid: null });
    expect(text(host)).toContain('Sorteio não encontrado');
  });
});
