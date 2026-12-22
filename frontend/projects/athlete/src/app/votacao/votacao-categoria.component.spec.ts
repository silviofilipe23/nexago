import { Component, input, output, provideZonelessChangeDetection, signal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { ActivatedRoute, Router, convertToParamMap, provideRouter } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { ATHLETE_REDIRECT_INTENT_KEY } from '../auth/redirect-intent';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { PhoneVerificationComponent } from '../shared/phone-verification/phone-verification.component';
import { VOTING_API, type VotingApi } from './data/voting-api';
import { VotacaoCategoriaComponent } from './votacao-categoria.component';
import { votingStandingsFromRaw, type VotingMyBallot, type VotingStandings } from './voting.logic';
import type { VotingTournamentInfo } from './voting-view.logic';

/** A casca do portal monta o menu e ouve convites — abriria WebChannel do Firestore no Karma. */
@Component({ selector: 'app-at-panel-shell', template: '<ng-content />' })
class PanelShellStubComponent {
  readonly userName = input('Atleta');
  readonly guest = input(false);
}

/** O SMS de verdade usa reCAPTCHA e Firebase Auth. */
@Component({ selector: 'app-phone-verification', template: '<p>verificação de celular</p>' })
class PhoneVerificationStubComponent {
  readonly verified = output<{ phoneNumber: string }>();
}

const TID = 't1';
const CAT = 'c1';

const CANDIDATES = [
  { uid: 'u-rafa', teamId: 'tm1', name: 'Rafael Moura', teamLabel: 'dupla com Tiago Sena' },
  { uid: 'u-tiago', teamId: 'tm1', name: 'Tiago Sena', teamLabel: 'dupla com Rafael Moura' },
  { uid: 'u-caio', teamId: 'tm2', name: 'Caio Brandão', teamLabel: 'dupla com Lucas Prado' },
  { uid: 'u-lucas', teamId: 'tm2', name: 'Lucas Prado', teamLabel: 'dupla com Caio Brandão' },
];

function standings(over: Record<string, unknown> = {}): VotingStandings {
  return votingStandingsFromRaw({
    tournamentId: TID,
    categoryId: CAT,
    phase: 'open',
    awardLabel: 'Melhor jogador da competição',
    prizeText: 'R$ 200,00 + Medalha',
    candidateCount: CANDIDATES.length,
    candidates: CANDIDATES,
    voterCount: 12,
    leaders: [
      { uid: 'u-rafa', name: 'Rafael Moura', pct: 34 },
      { uid: 'u-caio', name: 'Caio Brandão', pct: 22 },
      { uid: 'u-lucas', name: 'Lucas Prado', pct: 14 },
    ],
    othersCount: 1,
    othersPct: 30,
    ...over,
  })!;
}

const INFO: VotingTournamentInfo = {
  name: 'Copa Areia Dourada',
  categoryNames: { [CAT]: 'Iniciante Masculino' },
  categoryOrder: [CAT],
};

/** API falsa controlável: guarda os callbacks para emitir snapshots e erros quando o teste quiser. */
class FakeVotingApi implements VotingApi {
  standingNext: ((s: VotingStandings | null) => void) | null = null;
  standingError: ((e: unknown) => void) | undefined;
  ballotNext: ((b: VotingMyBallot | null) => void) | null = null;
  readonly unsubscribe = jasmine.createSpy('unsubscribe');
  standingPromise: Promise<() => void> | null = null;
  info: VotingTournamentInfo | null = INFO;

  readonly castVote = jasmine
    .createSpy('castVote')
    .and.resolveTo({ status: 'counted', weight: 3 } as { status: 'counted' | 'pending_phone'; weight: 1 | 3 });

  watchConfig(): Promise<() => void> {
    return Promise.resolve(this.unsubscribe);
  }

  watchStandings(): Promise<() => void> {
    return Promise.resolve(this.unsubscribe);
  }

  watchStanding(
    _tid: string,
    _cat: string,
    cb: (s: VotingStandings | null) => void,
    onError?: (e: unknown) => void,
  ): Promise<() => void> {
    this.standingNext = cb;
    this.standingError = onError;
    return this.standingPromise ?? Promise.resolve(this.unsubscribe);
  }

  watchMyBallot(_tid: string, _cat: string, _uid: string, cb: (b: VotingMyBallot | null) => void): Promise<() => void> {
    this.ballotNext = cb;
    return Promise.resolve(this.unsubscribe);
  }

  fetchTournamentInfo(): Promise<VotingTournamentInfo | null> {
    return Promise.resolve(this.info);
  }
}

describe('VotacaoCategoriaComponent', () => {
  let api: FakeVotingApi;
  let fixture: ComponentFixture<VotacaoCategoriaComponent>;

  async function settle(): Promise<void> {
    await fixture.whenStable();
    await new Promise((resolve) => setTimeout(resolve));
    await fixture.whenStable();
  }

  async function render(opts: {
    uid: string | null;
    doc?: VotingStandings | null;
    ballot?: VotingMyBallot | null;
    emit?: boolean;
  }): Promise<HTMLElement> {
    try {
      localStorage.removeItem(ATHLETE_REDIRECT_INTENT_KEY);
    } catch {
      /* sem storage */
    }
    const user = opts.uid ? { uid: opts.uid, displayName: 'Atleta', email: null } : null;
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: VOTING_API, useValue: api },
        {
          provide: AuthService,
          useValue: { user: signal(user), authReady: signal(true), isAuthenticated: signal(!!user) },
        },
        {
          provide: ActivatedRoute,
          useValue: { snapshot: { paramMap: convertToParamMap({ tournamentId: TID, categoryId: CAT }) } },
        },
      ],
    }).overrideComponent(VotacaoCategoriaComponent, {
      remove: { imports: [AtPanelShellComponent, PhoneVerificationComponent] },
      add: { imports: [PanelShellStubComponent, PhoneVerificationStubComponent] },
    });
    fixture = TestBed.createComponent(VotacaoCategoriaComponent);
    await settle();
    if (opts.emit !== false) {
      api.standingNext?.(opts.doc === undefined ? standings() : opts.doc);
      api.ballotNext?.(opts.ballot ?? null);
      await settle();
    }
    return fixture.nativeElement as HTMLElement;
  }

  const text = (host: HTMLElement) => host.textContent!.replace(/\s+/g, ' ');
  const button = (host: HTMLElement, label: string) =>
    Array.from(host.querySelectorAll('button')).find((b) => b.textContent!.replace(/\s+/g, ' ').includes(label));
  const candidate = (host: HTMLElement, name: string) =>
    Array.from(host.querySelectorAll<HTMLElement>('.vt-cand')).find((b) =>
      b.querySelector('.vt-cand-name')!.textContent!.trim().startsWith(name),
    );

  beforeEach(() => {
    api = new FakeVotingApi();
  });

  describe('sem sessão (W1)', () => {
    it('mostra prêmio, parcial e os botões que levam ao login e ao cadastro com volta para a categoria', async () => {
      const host = await render({ uid: null });
      expect(text(host)).toContain('Votação aberta');
      expect(text(host)).toContain('Copa Areia Dourada');
      expect(text(host)).toContain('Melhor jogador da competição');
      expect(text(host)).toContain('Iniciante Masculino · vale R$ 200,00 + Medalha');
      expect(text(host)).toContain('Parcial agora · 4 atletas');
      expect(text(host)).toContain('34%');
      expect(text(host)).toContain('Ver os 4 atletas');
      expect(text(host)).not.toContain(CAT + ' ');

      const navigate = spyOn(TestBed.inject(Router), 'navigate').and.resolveTo(true);
      button(host, 'Entrar para votar')!.click();
      expect(navigate).toHaveBeenCalledWith(['/entrar'], { queryParams: { redirect: `/votacao/${TID}/${CAT}` } });
      expect(localStorage.getItem(ATHLETE_REDIRECT_INTENT_KEY)).toBe(`/votacao/${TID}/${CAT}`);

      button(host, 'Criar conta')!.click();
      expect(navigate).toHaveBeenCalledWith(['/cadastro'], { queryParams: { redirect: `/votacao/${TID}/${CAT}` } });
      expect(text(host)).toContain('Conta nova confirma o celular por SMS antes de votar. Um voto por celular.');
    });

    it('na reta final mostra "Placar escondido" e nenhuma porcentagem', async () => {
      const host = await render({ uid: null, doc: standings({ phase: 'final_stretch', leaders: [] }) });
      expect(text(host)).toContain('Placar escondido');
      expect(text(host)).not.toContain('%');
      expect(button(host, 'Entrar para votar')).toBeDefined();
    });
  });

  describe('logado, votação aberta (A2)', () => {
    it('busca, candidatos com %, "você" e "seu parceiro" desabilitados, e confirma o voto', async () => {
      const host = await render({ uid: 'u-tiago' });
      const search = host.querySelector<HTMLInputElement>('input[type="search"]')!;
      expect(search.placeholder).toBe('Buscar entre os 4 atletas');
      expect(text(host)).toContain('Você joga nesta categoria, então seu voto vale 3 aqui. Nas outras, vale 1.');
      expect(text(host)).toContain('22%');
      expect(text(host)).toContain('Tiago Sena · você');
      expect(text(host)).toContain('Não dá para votar em si mesmo');
      expect(text(host)).toContain('Rafael Moura · seu parceiro');
      expect(text(host)).toContain('Não dá para votar no parceiro');
      expect(candidate(host, 'Tiago Sena')!.tagName).not.toBe('BUTTON');
      expect(candidate(host, 'Rafael Moura')!.tagName).not.toBe('BUTTON');

      candidate(host, 'Caio Brandão')!.click();
      await settle();
      const confirm = button(host, 'Confirmar voto em Caio Brandão')!;
      expect(confirm).toBeDefined();
      confirm.click();
      await settle();
      expect(api.castVote).toHaveBeenCalledWith(TID, CAT, 'u-caio');
    });

    it('a busca filtra os candidatos', async () => {
      const host = await render({ uid: 'u-out' });
      const search = host.querySelector<HTMLInputElement>('input[type="search"]')!;
      search.value = 'lucas';
      search.dispatchEvent(new Event('input'));
      await settle();
      expect(candidate(host, 'Lucas Prado')).toBeDefined();
      expect(candidate(host, 'Caio Brandão')).toBeUndefined();
      expect(text(host)).not.toContain('Você joga nesta categoria');
    });

    it('voto contado vira "Voto registrado" (A3): peso, compartilhar e trocar o voto', async () => {
      const host = await render({ uid: 'u-out' });
      candidate(host, 'Caio Brandão')!.click();
      await settle();
      button(host, 'Confirmar voto em Caio Brandão')!.click();
      await settle();
      expect(text(host)).toContain('Voto registrado');
      expect(text(host)).toContain('Você votou em Caio Brandão. Seu voto valeu 3.');
      expect(text(host)).toContain('Parcial agora');
      expect(text(host)).toContain('Outros 1');
      expect(button(host, 'Compartilhar link')).toBeDefined();

      button(host, 'Trocar meu voto')!.click();
      await settle();
      expect(button(host, 'Confirmar voto em Caio Brandão')).toBeDefined();
      expect(candidate(host, 'Caio Brandão')!.getAttribute('aria-pressed')).toBe('true');
    });

    it('"Compartilhar link" usa o compartilhar do sistema com o link da categoria', async () => {
      const share = jasmine.createSpy('share').and.resolveTo();
      Object.defineProperty(navigator, 'share', { value: share, configurable: true });
      try {
        const host = await render({ uid: 'u-out', ballot: { candidateUid: 'u-caio', weight: 1 } });
        button(host, 'Compartilhar link')!.click();
        await settle();
        expect(share).toHaveBeenCalledWith(
          jasmine.objectContaining({ url: `${location.origin}/votacao/${TID}/${CAT}` }),
        );
      } finally {
        delete (navigator as unknown as Record<string, unknown>)['share'];
      }
    });

    it('sem compartilhar do sistema, copia o link e avisa', async () => {
      const hadShare = 'share' in navigator;
      Object.defineProperty(navigator, 'share', { value: undefined, configurable: true });
      const writeText = spyOn(navigator.clipboard, 'writeText').and.resolveTo();
      try {
        const host = await render({ uid: 'u-out', ballot: { candidateUid: 'u-caio', weight: 1 } });
        button(host, 'Compartilhar link')!.click();
        await settle();
        expect(writeText).toHaveBeenCalledWith(`${location.origin}/votacao/${TID}/${CAT}`);
        expect(text(host)).toContain('Link copiado');
      } finally {
        delete (navigator as unknown as Record<string, unknown>)['share'];
        expect('share' in navigator).toBe(hadShare);
      }
    });

    it('erro do voto aparece com a frase do motivo', async () => {
      api.castVote.and.rejectWith({ code: 'functions/failed-precondition', details: { reason: 'phone_taken' } });
      const host = await render({ uid: 'u-out' });
      candidate(host, 'Caio Brandão')!.click();
      await settle();
      button(host, 'Confirmar voto em Caio Brandão')!.click();
      await settle();
      expect(text(host)).toContain('Este celular já votou nesta categoria.');
    });

    it('voto descartado (candidato saiu da categoria) volta para a escolha, sem "seu voto" (Review Focus 3)', async () => {
      const host = await render({ uid: 'u-out', ballot: { candidateUid: 'u-saiu', weight: 1 } });
      expect(text(host)).not.toContain('Voto registrado');
      expect(text(host)).not.toContain('Seu voto');
      expect(host.querySelector('input[type="search"]')).not.toBeNull();
    });
  });

  describe('SMS (A5)', () => {
    it('pending_phone abre a verificação e, ao confirmar, vota de novo no mesmo candidato', async () => {
      api.castVote.and.returnValues(
        Promise.resolve({ status: 'pending_phone', weight: 1 }),
        Promise.resolve({ status: 'counted', weight: 1 }),
      );
      const host = await render({ uid: 'u-out' });
      candidate(host, 'Caio Brandão')!.click();
      await settle();
      button(host, 'Confirmar voto em Caio Brandão')!.click();
      await settle();
      expect(text(host)).toContain('Falta um passo para votar');
      expect(text(host)).toContain('Seu voto em Caio Brandão está guardado e entra assim que o celular for confirmado.');

      const stub = fixture.debugElement.query((d) => d.componentInstance instanceof PhoneVerificationStubComponent);
      (stub.componentInstance as PhoneVerificationStubComponent).verified.emit({ phoneNumber: '+5562981234567' });
      await settle();
      expect(api.castVote.calls.allArgs()).toEqual([
        [TID, CAT, 'u-caio'],
        [TID, CAT, 'u-caio'],
      ]);
      expect(text(host)).toContain('Voto registrado');
    });

    it('voto pendente guardado: escolha com o candidato marcado e o aviso do celular (RC1)', async () => {
      const host = await render({ uid: 'u-out', ballot: { candidateUid: 'u-caio', weight: 1, pendingPhone: true } });
      expect(text(host)).toContain('Confirme seu celular para o voto contar');
      expect(candidate(host, 'Caio Brandão')!.getAttribute('aria-pressed')).toBe('true');
      expect(button(host, 'Confirmar voto em Caio Brandão')).toBeDefined();
      expect(text(host)).not.toContain('Voto registrado');
    });
  });

  describe('reta final (A4)', () => {
    it('a parcial some sem recarregar quando a fase muda para final_stretch (Review Focus 4)', async () => {
      const host = await render({ uid: 'u-out', ballot: { candidateUid: 'u-caio', weight: 1 } });
      expect(text(host)).toContain('34%');

      api.standingNext!(standings({ phase: 'final_stretch', leaders: [], voterCount: null }));
      await settle();
      expect(text(host)).toContain('Placar escondido');
      expect(text(host)).toContain('A final já tem os dois finalistas. O resultado sai na premiação.');
      expect(text(host)).toContain('Ainda dá para votar');
      expect(text(host)).not.toContain('%');
      expect(candidate(host, 'Caio Brandão')!.textContent).toContain('Seu voto');
      expect(candidate(host, 'Caio Brandão')!.getAttribute('aria-pressed')).toBe('true');

      candidate(host, 'Lucas Prado')!.click();
      await settle();
      button(host, 'Confirmar voto em Lucas Prado')!.click();
      await settle();
      expect(api.castVote).toHaveBeenCalledWith(TID, CAT, 'u-lucas');
    });
  });

  describe('resultado (R1)', () => {
    const announced = (over: Record<string, unknown> = {}) =>
      standings({
        phase: 'announced',
        leaders: [],
        winners: [{ uid: 'u-rafa', name: 'Rafael Moura', teamLabel: 'dupla com Tiago Sena', pct: 36 }],
        sharedPrize: false,
        finalRows: [
          { uid: 'u-rafa', name: 'Rafael Moura', pct: 36 },
          { uid: 'u-caio', name: 'Caio Brandão', pct: 27 },
          { uid: '', name: 'Outros 2', pct: 37 },
        ],
        athleteVoters: 27,
        athleteTotal: 32,
        publicVoters: 86,
        ...over,
      });

    it('mostra o vencedor, "Como ficou", o meu voto e "Como foi decidido"', async () => {
      const host = await render({ uid: 'u-out', doc: announced(), ballot: { candidateUid: 'u-rafa', weight: 3 } });
      expect(text(host)).toContain('Resultado da votação');
      expect(text(host)).toContain('Rafael Moura');
      expect(text(host)).toContain('Iniciante Masculino · dupla com Tiago Sena');
      expect(text(host)).toContain('36% dos pontos');
      expect(text(host)).toContain('Como ficou');
      expect(text(host)).toContain('Outros 2');
      expect(text(host)).toContain('Seu voto foi em Rafael Moura e valeu 3.');
      expect(text(host)).toContain('Como foi decidido');
      expect(text(host)).toContain(
        'Votaram 27 dos 32 atletas da categoria (cada voto vale 3) e 86 pessoas do público (cada voto vale 1). A votação fechou.',
      );
      expect(text(host)).not.toContain('quando a final terminou');
      expect(text(host)).toContain('Ver o perfil de Rafael');
      expect(text(host)).not.toContain('Prêmio dividido');
    });

    it('prêmio dividido: todos os nomes e o selo (Review Focus 5)', async () => {
      const host = await render({
        uid: null,
        doc: announced({
          winners: [
            { uid: 'u-rafa', name: 'Rafael Moura', pct: 30 },
            { uid: 'u-caio', name: 'Caio Brandão', pct: 30 },
          ],
          sharedPrize: true,
        }),
      });
      expect(text(host)).toContain('Rafael Moura e Caio Brandão');
      expect(text(host)).toContain('Prêmio dividido');
      expect(text(host)).not.toContain('Seu voto foi em');
    });

    it('ninguém votou: sem cartão de vencedor', async () => {
      const host = await render({ uid: 'u-out', doc: announced({ winners: [], finalRows: [] }) });
      expect(text(host)).toContain('Ninguém votou nesta categoria');
      expect(host.querySelector('.vt-winner')).toBeNull();
    });
  });

  describe('indisponível e erros (Review Focus 1)', () => {
    it('categoria sem votação', async () => {
      const host = await render({ uid: 'u-out', doc: null });
      expect(text(host)).toContain('Esta votação não está disponível');
    });

    it('torneio inexistente', async () => {
      api.info = null;
      const host = await render({ uid: null });
      expect(text(host)).toContain('Esta votação não está disponível');
    });

    it('erro do listener não deixa a tela carregando para sempre', async () => {
      const host = await render({ uid: 'u-out', emit: false });
      expect(api.standingError).toBeDefined();
      api.standingError!({ code: 'unavailable' });
      await settle();
      expect(host.querySelector('.rf-spinner')).toBeNull();
      expect(button(host, 'Tentar de novo')).toBeDefined();
    });

    it('permission-denied vira "não está disponível"', async () => {
      const host = await render({ uid: null, emit: false });
      api.standingError!({ code: 'permission-denied' });
      await settle();
      expect(text(host)).toContain('Esta votação não está disponível');
    });

    it('destruído antes do listener abrir: cancela assim que ele resolve', async () => {
      let resolve!: (u: () => void) => void;
      api.standingPromise = new Promise((r) => (resolve = r));
      await render({ uid: null, emit: false });
      fixture.destroy();
      const late = jasmine.createSpy('late-unsubscribe');
      resolve(late);
      await new Promise((r) => setTimeout(r));
      expect(late).toHaveBeenCalled();
    });
  });
});
