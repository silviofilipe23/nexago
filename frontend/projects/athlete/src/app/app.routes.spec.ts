import { Component, inject, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, Router, RouterOutlet, provideRouter, type Route, type Routes } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { environment } from '../environments/environment';
import { routes } from './app.routes';
import { authGuard } from './auth/auth.guard';
import { AuthService } from './auth/auth.service';
import { onboardingGuard } from './auth/onboarding.guard';
import { signupFirstGuard } from './auth/signup-first.guard';
import { TournamentLiveStore } from './tournaments/tournament-live.store';
import { RegistrationWizardStore } from './tournaments/registration/wizard/registration-wizard.store';

/** Rotas que existem justamente para quem ainda não tem sessão. */
const PUBLIC_PATHS = new Set([
  '',
  'entrar',
  'cadastro',
  'esqueci-senha',
  'email-enviado',
  'redefinir-senha',
  // Convite do Squad: o link do embaixador é para quem ainda não tem conta.
  'indicacao',
  // Vitrine aberta a visitante (spec da Loja); carrinho e favoritos têm guard nas filhas.
  'loja',
  // Link público do sorteio nexaGO; a lista tem guard na filha.
  'sorteios',
  // Página pública do Ranking Escada; o convite tem guard na filha.
  'ranking-escada',
  // Votação do destaque: o link do QR do telão abre sem login (votar pede conta).
  'votacao',
  '**',
]);

describe('app.routes', () => {
  // O perfil compartilhado já ficou sem guard uma vez: as rules de `public_profiles` exigem
  // login, então o visitante deslogado tomava permission-denied e via "LINK INVÁLIDO" em vez
  // de ser mandado pro login com o perfil em ?redirect=.
  it('perfil público de atleta exige authGuard', () => {
    const route = routes.find((r) => r.path === 'atletas/:handle');
    expect(route).toBeDefined();
    expect(route!.canActivate).toContain(authGuard);
  });

  it('toda rota autenticada passa pelo authGuard', () => {
    const unguarded = routes
      .filter((r) => !PUBLIC_PATHS.has(r.path ?? ''))
      .filter((r) => !(r.canActivate ?? []).includes(authGuard))
      .map((r) => r.path);

    expect(unguarded).toEqual([]);
  });

  it('Loja: vitrine aberta, carrinho e favoritos exigem login', async () => {
    const route = routes.find((r) => r.path === 'loja');
    expect(route?.canActivate).toBeUndefined();
    const { LOJA_ROUTES } = await import('./loja/loja.routes');
    const guarded = (path: string) => LOJA_ROUTES.find((r) => r.path === path)?.canActivate ?? [];
    expect(guarded('')).toEqual([]);
    expect(guarded('carrinho')).toContain(authGuard);
    expect(guarded('favoritos')).toContain(authGuard);
  });

  it('Sorteios: link do sorteio aberto, lista exige login e onboarding', async () => {
    const route = routes.find((r) => r.path === 'sorteios');
    expect(route?.canActivate).toBeUndefined();
    expect(routes.indexOf(route!)).toBeLessThan(routes.findIndex((r) => r.path === '**'));
    const { SORTEIOS_ROUTES } = await import('./sorteios/sorteios.routes');
    const guarded = (path: string) => SORTEIOS_ROUTES.find((r) => r.path === path)?.canActivate ?? [];
    expect(guarded('')).toEqual([authGuard, onboardingGuard]);
    expect(guarded(':raffleId')).toEqual([]);
  });

  it('Ranking Escada: página aberta, convite leva ao cadastro e exige onboarding', async () => {
    const route = routes.find((r) => r.path === 'ranking-escada');
    expect(route?.canActivate).toBeUndefined();
    expect(routes.indexOf(route!)).toBeLessThan(routes.findIndex((r) => r.path === '**'));
    const { ESCADA_ROUTES } = await import('./escada/escada.routes');
    const guarded = (path: string) => ESCADA_ROUTES.find((r) => r.path === path)?.canActivate ?? [];
    expect(guarded(':ladderId')).toEqual([]);
    expect(guarded(':ladderId/convite/:token')).toEqual([signupFirstGuard, authGuard, onboardingGuard]);
  });

  // As três abas leem UM store (a rota vazia componentless provê): trocar de aba não relê a callable.
  it('Votação do destaque: escolher a categoria e votar abrem sem login', async () => {
    const route = routes.find((r) => r.path === 'votacao');
    expect(route?.canActivate).toBeUndefined();
    expect(route?.loadChildren).toBeDefined();
    expect(routes.indexOf(route!)).toBeLessThan(routes.findIndex((r) => r.path === '**'));
    const { VOTACAO_ROUTES } = await import('./votacao/votacao.routes');
    expect(VOTACAO_ROUTES.map((r) => r.path)).toEqual([':tournamentId', ':tournamentId/:categoryId']);
    expect(VOTACAO_ROUTES.every((r) => (r.canActivate ?? []).length === 0)).toBeTrue();
  });

  it('Squad exige login e onboarding, e as abas dividem o store', async () => {
    const route = routes.find((r) => r.path === 'squad');
    expect(route?.canActivate).toEqual([authGuard, onboardingGuard]);
    const [{ SQUAD_ROUTES }, { SquadStore }] = await Promise.all([
      import('./squad/squad.routes'),
      import('./squad/data/squad.store'),
    ]);
    expect(SQUAD_ROUTES.length).toBe(1);
    expect(SQUAD_ROUTES[0]!.component).toBeUndefined();
    expect(SQUAD_ROUTES[0]!.providers).toEqual([SquadStore]);
    expect(SQUAD_ROUTES[0]!.children?.map((r) => r.path)).toEqual(['', 'ganhos', 'nivel']);
  });

  // `/convite/:id` caía no `**` → painel; o push `booking_invite` manda `webUrl: '/convite/{id}'`
  // e o link do WhatsApp aponta pra cá. Deslogado, os guards devolvem o atleta via ?redirect=.
  it('convite para jogar tem rota própria, com login e onboarding', () => {
    const route = routes.find((r) => r.path === 'convite/:inviteId');
    expect(route).toBeDefined();
    expect(route!.canActivate).toEqual([authGuard, onboardingGuard]);
    expect(routes.indexOf(route!)).toBeLessThan(routes.findIndex((r) => r.path === '**'));
  });

  // Links de convite de dupla que o app compartilha (`tournament_invite_links.dart`) e reivindica
  // como App/Universal Link: sem o app (ou digitado no navegador), caíam no `**` e o convite sumia.
  it('convite de dupla por link vai pro cadastro antes do login e passa pelo onboarding', () => {
    const route = routes.find((r) => r.path === 'convite-dupla/:externalInviteId');
    expect(route).toBeDefined();
    expect(route!.canActivate).toEqual([signupFirstGuard, authGuard, onboardingGuard]);
    expect(routes.indexOf(route!)).toBeLessThan(routes.findIndex((r) => r.path === '**'));
  });

  it('convite de dupla já criado tem rota própria, com login e onboarding', () => {
    const route = routes.find((r) => r.path === 'torneios-convite/:inviteId');
    expect(route).toBeDefined();
    expect(route!.canActivate).toEqual([authGuard, onboardingGuard]);
    expect(routes.indexOf(route!)).toBeLessThan(routes.findIndex((r) => r.path === '**'));
  });

  // A lista e o parceiro dividem o store da vitrine (rota vazia componentless), que fica fora do
  // bundle inicial por morar no `loadChildren`.
  it('Clube de Vantagens exige login e onboarding, e lista e parceiro dividem o store', async () => {
    const route = routes.find((r) => r.path === 'clube');
    expect(route?.canActivate).toEqual([authGuard, onboardingGuard]);
    expect(route?.providers).toBeUndefined();
    expect(routes.indexOf(route!)).toBeLessThan(routes.findIndex((r) => r.path === '**'));
    const [{ CLUBE_ROUTES }, { ClubStore }] = await Promise.all([
      import('./clube/clube.routes'),
      import('./clube/data/clube.store'),
    ]);
    expect(CLUBE_ROUTES.length).toBe(1);
    expect(CLUBE_ROUTES[0]!.component).toBeUndefined();
    expect(CLUBE_ROUTES[0]!.providers).toEqual([ClubStore]);
    expect(CLUBE_ROUTES[0]!.children?.map((r) => r.path)).toEqual(['', ':partnerId']);
  });

  // `webUrl: '/cashback'` dos pushes `cashback_released`/`cashback_expiring` cai aqui.
  it('Meu cashback exige login e onboarding', () => {
    const route = routes.find((r) => r.path === 'cashback');
    expect(route).toBeDefined();
    expect(route!.canActivate).toEqual([authGuard, onboardingGuard]);
  });
});

// O link/QR de embaixador (`/?squad=CODIGO`) caía no login seco: o visitante não sabia do convite
// nem do desconto e achava que o link estava quebrado.
describe('app.routes — link de embaixador do Squad', () => {
  let router: Router;
  let harness: RouterTestingHarness;

  beforeEach(async () => {
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter(withProbes(routes.filter((r) => r.path === '' || r.path === 'indicacao' || r.path === 'entrar'))),
      ],
    });
    harness = await RouterTestingHarness.create();
    router = TestBed.inject(Router);
  });

  it('a raiz com ?squad= abre o convite e mantém o código e o via=qr', async () => {
    await harness.navigateByUrl('/?squad=silvio10&via=qr');
    expect(router.url).toBe('/indicacao?squad=silvio10&via=qr');
  });

  it('sem código, ou fora do formato, a raiz segue para o login', async () => {
    await harness.navigateByUrl('/');
    expect(router.url).toBe('/entrar');
    await harness.navigateByUrl('/?squad=jo');
    expect(router.url).toBe('/entrar?squad=jo');
  });

  it('o convite sem código válido manda para o login', async () => {
    await harness.navigateByUrl('/indicacao');
    expect(router.url).toBe('/entrar');
  });
});

/** O que cada tela da árvore de `torneios/:id` enxergou ao nascer. */
interface Visit {
  path: string | undefined;
  id: string | null;
  live: TournamentLiveStore | null;
  wizard: RegistrationWizardStore | null;
}

const visits: Visit[] = [];

@Component({ template: '<router-outlet />', imports: [RouterOutlet] })
class ProbeComponent {
  constructor() {
    const route = inject(ActivatedRoute).snapshot;
    visits.push({
      path: route.routeConfig?.path,
      id: route.paramMap.get('id'),
      live: inject(TournamentLiveStore, { optional: true }),
      wizard: inject(RegistrationWizardStore, { optional: true }),
    });
  }
}

/** A mesma configuração, com cada tela trocada pela sonda — inclusive dentro de `loadChildren`. */
function withProbes(config: Routes): Routes {
  return config.map((original) => {
    const route: Route = { ...original };
    if (route.loadComponent) route.loadComponent = () => ProbeComponent;
    if (route.children) route.children = withProbes(route.children);
    const load = original.loadChildren;
    if (load) route.loadChildren = async () => withProbes((await load()) as Routes);
    return route;
  });
}

// Os stores do torneio e do wizard são compartilhados por rotas IRMÃS (casca de abas, partida e
// Focus; os passos do wizard), então moram numa rota-mãe componentless e não em componente
// nenhum. Estes testes travam o que essa árvore promete, seja qual for o jeito de declará-la.
describe('app.routes — árvore de torneios/:id', () => {
  const firebase = environment.firebase as { apiKey: string };
  let realApiKey: string;
  let router: Router;
  let harness: RouterTestingHarness;

  beforeEach(async () => {
    realApiKey = firebase.apiKey;
    firebase.apiKey = '';
    visits.length = 0;
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter(withProbes(routes.filter((r) => r.path?.startsWith('torneios/:id')))),
        {
          provide: AuthService,
          useValue: {
            authReady: signal(true),
            isAuthenticated: signal(true),
            user: signal({ uid: 'u1' }),
            devEmail: signal(null),
          },
        },
      ],
    });
    harness = await RouterTestingHarness.create();
    router = TestBed.inject(Router);
  });

  afterEach(() => {
    firebase.apiKey = realApiKey;
  });

  it('casca de abas, partida e Focus recebem o :id e dividem o mesmo TournamentLiveStore', async () => {
    await harness.navigateByUrl('/torneios/t1/visao-geral');
    await harness.navigateByUrl('/torneios/t1/partida/m1');
    await harness.navigateByUrl('/torneios/t1/focus/agora');
    await harness.navigateByUrl('/torneios/t1/categorias/c1/chave');

    expect(visits.map((v) => v.path)).toEqual([
      '',
      'visao-geral',
      'partida/:matchId',
      'focus',
      'agora',
      '',
      'categorias/:categoriaId',
      'chave',
    ]);
    // Herdam o `:id` as filhas diretas de `torneios/:id` (componentless); abaixo de uma casca
    // com componente, não — essas telas leem o torneio pelo store.
    expect(visits.map((v) => v.id)).toEqual(['t1', null, 't1', 't1', null, 't1', null, null]);
    expect(visits[0].live).toBeInstanceOf(TournamentLiveStore);
    expect(visits.every((v) => v.live === visits[0].live)).toBeTrue();
  });

  it('hoje (aposentada) cai no Focus do mesmo torneio', async () => {
    await harness.navigateByUrl('/torneios/t1/hoje');
    expect(router.url).toBe('/torneios/t1/focus/agora');
  });

  it('avaliar abre Minha inscrição com o diálogo', async () => {
    await harness.navigateByUrl('/torneios/t1/avaliar');
    expect(router.url).toBe('/torneios/t1/minha-inscricao?avaliar=1');
  });

  it('abas antigas viram sub-visões da categoria do ?categoria=', async () => {
    await harness.navigateByUrl('/torneios/t1/partidas?categoria=c1');
    expect(router.url).toBe('/torneios/t1/categorias/c1/partidas?categoria=c1');
    await harness.navigateByUrl('/torneios/t1/chaves');
    expect(router.url).toBe('/torneios/t1/categorias');
  });

  it('porteiro e passos do wizard recebem o :id e dividem o mesmo RegistrationWizardStore', async () => {
    await harness.navigateByUrl('/torneios/t1/inscricao');
    await harness.navigateByUrl('/torneios/t1/inscricao/parceiro');
    await harness.navigateByUrl('/torneios/t1/inscricao/pagamento');

    expect(visits.map((v) => v.path)).toEqual(['', 'parceiro', 'pagamento']);
    expect(visits.every((v) => v.id === 't1')).toBeTrue();
    expect(visits[0].wizard).toBeInstanceOf(RegistrationWizardStore);
    expect(visits.every((v) => v.wizard === visits[0].wizard)).toBeTrue();
    // O wizard não é filho de `torneios/:id`: o store do torneio não vaza pra ele.
    expect(visits.every((v) => v.live === null)).toBeTrue();
  });
});
