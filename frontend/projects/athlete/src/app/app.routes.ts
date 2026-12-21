import { inject } from '@angular/core';
import { Router, type Routes } from '@angular/router';
import { authGuard } from './auth/auth.guard';
import { onboardingGuard } from './auth/onboarding.guard';
import { signupFirstGuard } from './auth/signup-first.guard';
import { staffGuard } from './auth/staff.guard';
import { SQUAD_PARAM, normalizeSquadCode } from './shared/squad/squad-link';

export const routes: Routes = [
  {
    // Link/QR de embaixador (`/?squad=CODIGO`, o que o backoffice e o painel do Squad geram) abre o
    // convite, não o login seco. Sem código no formato, segue para o login como antes.
    path: '',
    pathMatch: 'full',
    redirectTo: ({ queryParams }) => (normalizeSquadCode(queryParams[SQUAD_PARAM]) ? 'indicacao' : 'entrar'),
  },
  {
    // Convite do NexaSquad, aberto a visitante: o link é para quem ainda não tem conta. Fora dos
    // prefixos que o app reivindica como App Link, então abre sempre no navegador.
    path: 'indicacao',
    canActivate: [
      ({ queryParams }) => normalizeSquadCode(queryParams[SQUAD_PARAM]) !== null || inject(Router).parseUrl('/entrar'),
    ],
    loadComponent: () =>
      import('./convite/squad-referral-page.component').then((m) => m.SquadReferralPageComponent),
  },
  {
    path: 'atletas',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./atletas/athlete-directory.component').then((m) => m.AthleteDirectoryComponent),
  },
  {
    // Link de perfil compartilhado. Exige login porque as rules de `public_profiles` só
    // liberam leitura autenticada (anti-scraping) — sem o guard, o visitante deslogado
    // tomava permission-denied e via o card "LINK INVÁLIDO / PERFIL_404" em vez do login.
    // Sem `onboardingGuard` de propósito: quem se cadastra pelo link volta direto ao perfil.
    path: 'atletas/:handle',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./profile/athlete-public-profile.component').then(
        (m) => m.AthletePublicProfileComponent,
      ),
  },
  {
    path: 'entrar',
    loadComponent: () =>
      import('./login/athlete-login.component').then((m) => m.AthleteLoginComponent),
  },
  {
    path: 'cadastro',
    loadComponent: () =>
      import('./register/athlete-register.component').then((m) => m.AthleteRegisterComponent),
  },
  {
    path: 'esqueci-senha',
    loadComponent: () =>
      import('./auth/forgot-password/athlete-forgot-password.component').then(
        (m) => m.AthleteForgotPasswordComponent,
      ),
  },
  {
    path: 'email-enviado',
    loadComponent: () =>
      import('./auth/reset-sent/athlete-reset-sent.component').then(
        (m) => m.AthleteResetSentComponent,
      ),
  },
  {
    path: 'redefinir-senha',
    loadComponent: () =>
      import('./auth/reset-password/athlete-reset-password.component').then(
        (m) => m.AthleteResetPasswordComponent,
      ),
  },
  {
    path: 'onboarding',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./onboarding/athlete-onboarding.component').then(
        (m) => m.AthleteOnboardingComponent,
      ),
  },
  {
    // Confirmação da vaga NOMINAL. Vem ANTES da rota com token para 'pessoal' não ser lido
    // como um. `/vaga/**` não é reivindicado como App Link por nenhuma plataforma — é o que
    // faz o link abrir no navegador em vez de cair no app publicado, que bloqueia a categoria
    // lotada antes de consultar o servidor.
    path: 'vaga/pessoal',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./tournaments/spot-pass/spot-pass-personal.component').then(
        (m) => m.SpotPassPersonalComponent,
      ),
  },
  {
    // Resgate de vaga liberada por link. O id É o token; quem abre precisa estar logado, e o
    // `authGuard` traz de volta para cá depois do login.
    path: 'vaga/:linkId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./tournaments/spot-pass/spot-pass-claim.component').then(
        (m) => m.SpotPassClaimComponent,
      ),
  },
  {
    // Convite para jogar numa reserva: o link do WhatsApp (`link_{bookingId}`) ou o push de um
    // convite direto. Sem esta rota o link caía no `**` → painel. Os guards devolvem o atleta
    // pra cá pelo `?redirect=` depois do login/onboarding. `/convite/*` também abre o app
    // (App Link no Android, AASA no iOS) — quem cai aqui está no navegador.
    path: 'convite/:inviteId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./convite/booking-invite-page.component').then((m) => m.BookingInvitePageComponent),
  },
  {
    // Convite de dupla por LINK para quem ainda não tem conta (`externalPartnerInviteUrl` do app).
    // App Link/Universal Link: com o app instalado, abre o app; aqui chega quem está no navegador.
    // Sem sessão o `signupFirstGuard` manda para o CADASTRO (não o login), com o destino em
    // `?redirect=`. Sem esta rota o link caía no `**` e o convite se perdia.
    path: 'convite-dupla/:externalInviteId',
    canActivate: [signupFirstGuard, authGuard, onboardingGuard],
    loadComponent: () =>
      import('./convite/external-partner-invite-page.component').then((m) => m.ExternalPartnerInvitePageComponent),
  },
  {
    // Convite de dupla/equipe já criado (`tournamentPartnerInviteUrl` do app, e o destino do
    // resgate acima). Também reivindicado pelo app — mesma lógica da rota anterior.
    path: 'torneios-convite/:inviteId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./convite/partner-invite-page.component').then((m) => m.PartnerInvitePageComponent),
  },
  {
    path: 'painel',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./athlete-painel.component').then((m) => m.AthletePainelComponent),
  },
  {
    // Meu cashback: abre mesmo com o recurso desligado (o saldo já ganho segue visível). Sem item
    // de menu — chega-se pelo card do painel e pelo `webUrl: '/cashback'` dos pushes.
    path: 'cashback',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./cashback/athlete-cashback.component').then((m) => m.AthleteCashbackComponent),
  },
  {
    // Mensalidades de treino (centro, arena, professor) e a fatura do centro (W1/W2).
    path: 'mensalidades',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./mensalidades/athlete-mensalidades.component').then((m) => m.AthleteMensalidadesComponent),
  },
  {
    path: 'mensalidades/centro/:centerId/:invoiceId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./mensalidades/athlete-fatura-centro.component').then((m) => m.AthleteFaturaCentroComponent),
  },
  {
    path: 'agenda',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./agenda/athlete-agenda.component').then((m) => m.AthleteAgendaComponent),
  },
  {
    path: 'agenda/reserva/:bookingId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./agenda/booking-detail/athlete-booking-detail.component').then(
        (m) => m.AthleteBookingDetailComponent,
      ),
  },
  {
    // Reserva dividida: o CONVIDADO paga a sua fatia. É o `url` do push
    // `arena_booking_share_payment_pending` (`arena-booking-split.ts`) — o sino e o Web Push leem
    // `webUrl ?? url`, e sem esta rota o link caía no `**`. Os guards devolvem o atleta pra cá
    // pelo `?redirect=` depois do login.
    path: 'reservas/:bookingId/parcela/:shareId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./reservar/booking-share-payment.component').then((m) => m.BookingSharePaymentComponent),
  },
  {
    path: 'reservar',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./reservar/athlete-reservar.component').then((m) => m.AthleteReservarComponent),
  },
  {
    path: 'reservar/:arenaId/agendar/pagamento/confirmada',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./reservar/arena-booking-confirmed.component').then(
        (m) => m.ArenaBookingConfirmedComponent,
      ),
  },
  {
    path: 'reservar/:arenaId/agendar/pagamento',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./reservar/arena-payment.component').then((m) => m.ArenaPaymentComponent),
  },
  {
    path: 'reservar/:arenaId/agendar',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./reservar/arena-booking.component').then((m) => m.ArenaBookingComponent),
  },
  {
    path: 'clubinho',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./clubinho/clubinho-hub.component').then((m) => m.ClubinhoHubComponent),
  },
  {
    path: 'reservar/:arenaId/clubinho/:sessionId/pagamento',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./clubinho/club-session-payment.component').then((m) => m.ClubSessionPaymentComponent),
  },
  {
    path: 'reservar/:arenaId/clubinho/:sessionId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./clubinho/club-session-detail.component').then((m) => m.ClubSessionDetailComponent),
  },
  {
    path: 'reservar/:arenaId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./reservar/arena-detail.component').then((m) => m.ArenaDetailComponent),
  },
  {
    path: 'ranking',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./ranking/athlete-ranking.component').then((m) => m.AthleteRankingComponent),
  },
  {
    path: 'historico',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./history/athlete-history.component').then((m) => m.AthleteHistoryComponent),
  },
  {
    path: 'equipes',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./equipes/athlete-equipes.component').then((m) => m.AthleteEquipesComponent),
  },
  {
    path: 'equipes/:teamId',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./equipes/team-public-profile.component').then((m) => m.TeamPublicProfileComponent),
  },
  {
    path: 'competir',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./competir/competir-hub.component').then((m) => m.CompetirHubComponent),
  },
  {
    // Clube de Vantagens Nexa (lista e parceiro). O store da vitrine e o SDK do Firestore moram em
    // `clube/clube.routes.ts`, carregados sob demanda — nada disso entra no bundle inicial.
    path: 'clube',
    canActivate: [authGuard, onboardingGuard],
    loadChildren: () => import('./clube/clube.routes').then((m) => m.CLUBE_ROUTES),
  },
  {
    // Lista e perfil público de organizadores. Um pai só, com as filhas num arquivo lazy: a carga
    // inicial (no limite de 1 MB) ganha uma entrada de rota em vez de duas.
    path: 'organizadores',
    canActivate: [authGuard, onboardingGuard],
    loadChildren: () => import('./organizadores/organizer.routes').then((m) => m.ORGANIZER_ROUTES),
  },
  {
    // Operação do mesário (e do gestor) — os torneios em que ELE é equipe, não em que joga.
    // O `staffGuard` só evita tela vazia por link solto; quem autoriza a escrita são as rules
    // (`canScoreTournament`) e o `assertCanScoreTournament` dos callables.
    path: 'mesa',
    canActivate: [authGuard, onboardingGuard, staffGuard],
    loadComponent: () => import('./mesa/mesa-tournaments.component').then((m) => m.MesaTournamentsComponent),
  },
  {
    path: 'mesa/:tournamentId/partida/:matchId',
    canActivate: [authGuard, onboardingGuard, staffGuard],
    loadComponent: () => import('./mesa/mesa-live.component').then((m) => m.MesaLiveComponent),
  },
  {
    path: 'mesa/:tournamentId',
    canActivate: [authGuard, onboardingGuard, staffGuard],
    loadComponent: () => import('./mesa/mesa-matches.component').then((m) => m.MesaMatchesComponent),
  },
  {
    path: 'notificacoes',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./notificacoes/athlete-notifications.component').then(
        (m) => m.AthleteNotificationsComponent,
      ),
  },
  {
    // NexaSquad: painel do embaixador (Painel, Ganhos, Nível) ou "Entrar no Squad". As abas e o
    // store que elas dividem moram em `squad/squad.routes.ts`, carregados sob demanda.
    path: 'squad',
    canActivate: [authGuard, onboardingGuard],
    loadChildren: () => import('./squad/squad.routes').then((m) => m.SQUAD_ROUTES),
  },
  {
    path: 'comunidade',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./comunidade/athlete-community.component').then((m) => m.AthleteCommunityComponent),
  },
  {
    path: 'bora-jogar',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./bora-jogar/bora-jogar.component').then((m) => m.BoraJogarComponent),
  },
  {
    path: 'torneios',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./tournaments/tournament-discovery.component').then(
        (m) => m.TournamentDiscoveryComponent,
      ),
  },
  {
    path: 'ligas/:id',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./tournaments/league-detail-shell.component').then((m) => m.LeagueDetailShellComponent),
  },
  {
    // Wizard de inscrição: uma rota por etapa. A árvore (e por que a rota-mãe é componentless)
    // mora em `registration-wizard.routes.ts`, carregada sob demanda junto com o store.
    path: 'torneios/:id/inscricao',
    canActivate: [authGuard, onboardingGuard],
    loadChildren: () =>
      import('./tournaments/registration/wizard/registration-wizard.routes').then(
        (m) => m.registrationWizardRoutes,
      ),
  },
  {
    // Casca de abas, partida e Focus dividem um único `TournamentLiveStore` — a árvore mora em
    // `tournament.routes.ts`, carregada sob demanda junto com o store.
    path: 'torneios/:id',
    canActivate: [authGuard, onboardingGuard],
    loadChildren: () => import('./tournaments/tournament.routes').then((m) => m.tournamentRoutes),
  },
  {
    // Loja: a vitrine abre sem login (o visitante vê o catálogo; favoritar e carrinho pedem
    // login). As filhas e o guard de cada uma moram em `loja/loja.routes.ts`.
    path: 'loja',
    loadChildren: () => import('./loja/loja.routes').then((m) => m.LOJA_ROUTES),
  },
  {
    // Sorteio nexaGO para atletas. O sorteio (`/sorteios/:raffleId`) é o link público que a equipe
    // divulga e abre SEM login (o "Quero participar" leva ao cadastro com volta para cá); a lista
    // pede login. Guard e telas moram em `sorteios/sorteios.routes.ts`, carregados sob demanda.
    path: 'sorteios',
    loadChildren: () => import('./sorteios/sorteios.routes').then((m) => m.SORTEIOS_ROUTES),
  },
  {
    // Ranking Escada: a página pública (`/ranking-escada/:ladderId`) abre SEM login, e o convite
    // do organizador (`…/convite/:token`) leva ao cadastro. Fora dos prefixos que o app reivindica
    // como App Link: o link abre sempre no navegador. Telas em `escada/escada.routes.ts`.
    path: 'ranking-escada',
    loadChildren: () => import('./escada/escada.routes').then((m) => m.ESCADA_ROUTES),
  },
  {
    // Votação do destaque: o link do QR do telão (`/votacao/:tid` e `/votacao/:tid/:cat`), aberto a
    // visitante (votar pede conta). Fora dos prefixos que o app reivindica como App Link, então abre
    // sempre no navegador. Telas e SDK em `votacao/votacao.routes.ts`, carregados sob demanda.
    path: 'votacao',
    loadChildren: () => import('./votacao/votacao.routes').then((m) => m.VOTACAO_ROUTES),
  },
  {
    // Área do professor: vínculos com arenas (Minhas arenas e o detalhe de cada vínculo). Mora no
    // portal do atleta porque é a mesma conta global — não existe portal do professor.
    path: 'professor',
    canActivate: [authGuard, onboardingGuard],
    loadChildren: () => import('./professor/professor.routes').then((m) => m.PROFESSOR_ROUTES),
  },
  {
    path: 'perfil',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./profile/athlete-profile-settings.component').then(
        (m) => m.AthleteProfileSettingsComponent,
      ),
  },
  {
    path: 'perfil/esportes',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () =>
      import('./profile/athlete-sports-levels.component').then(
        (m) => m.AthleteSportsLevelsComponent,
      ),
  },
  // Fallback: URL desconhecida cai no painel (deslogado, o authGuard manda pro login).
  { path: '**', redirectTo: 'painel' },
];
