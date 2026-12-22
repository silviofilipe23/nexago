import { Routes } from '@angular/router';
import { authGuard } from './auth/auth.guard';
import { guestGuard } from './auth/guest.guard';
import { organizerGuard } from './auth/organizer.guard';
import { votingAreaGuard } from './painel/destaque/voting-area.guard';
import { mediaTournamentGuard } from './painel/shell/media-tournament.guard';

/** Telas que não existem na categoria Rei/Rainha da Praia: o componente mostra um aviso com o
 *  caminho do Chaveamento nesse formato e, nos outros, a tela da rota filha. Envolve cada rota
 *  folha (e não o pai) para o filho de path vazio continuar herdando `id` e `catId`. */
const kobHiddenScreen = () =>
  import('./painel/eventos/kob-tela-oculta.component').then((m) => m.KobTelaOcultaComponent);

export const routes: Routes = [
  { path: '', pathMatch: 'full', redirectTo: 'entrar' },
  {
    path: 'entrar',
    title: 'Entrar — NexaGO Organizador',
    canActivate: [guestGuard],
    loadComponent: () => import('./auth/login.component').then((m) => m.LoginComponent),
  },
  {
    path: 'entrar/recuperar',
    title: 'Recuperar senha — NexaGO Organizador',
    loadComponent: () =>
      import('./auth/forgot-password.component').then((m) => m.ForgotPasswordComponent),
  },
  {
    path: 'entrar/enviado',
    title: 'E-mail enviado — NexaGO Organizador',
    loadComponent: () => import('./auth/email-sent.component').then((m) => m.EmailSentComponent),
  },
  {
    path: 'entrar/redefinir',
    title: 'Redefinir senha — NexaGO Organizador',
    loadComponent: () =>
      import('./auth/reset-password.component').then((m) => m.ResetPasswordComponent),
  },
  {
    path: 'cadastro',
    title: 'Cadastrar organizador — NexaGO Organizador',
    loadComponent: () => import('./auth/signup.component').then((m) => m.SignupComponent),
  },
  {
    // Página pública de acompanhamento — SEM guard, de propósito: é o link que o público
    // abre pelo QR do telão. Lê só coleções com `allow read: if true`.
    path: 't/:tournamentId',
    title: 'Acompanhe ao vivo — NexaGO',
    loadComponent: () =>
      import('./publico/public-tournament-page.component').then((m) => m.PublicTournamentPageComponent),
  },
  {
    // Telão do Sorteio ao Vivo — PÚBLICO, sem guard nenhum. É o link que abre na TV da
    // arena e a janela que o OBS captura; exigir login significaria digitar senha numa
    // smart TV minutos antes de começar. Lê só `drawSessions`, cuja regra é `read: if true`
    // e cuja escrita é exclusiva das Cloud Functions.
    path: 'sorteio/:sessionId',
    title: 'Sorteio ao vivo — NexaGO',
    loadComponent: () =>
      import('./publico/sorteio-telao-page.component').then((m) => m.SorteioTelaoPageComponent),
  },
  {
    // Painel de LED da quadra — PÚBLICO, sem guard, como o overlay e o sorteio. Segue a QUADRA
    // (não uma partida fixa) pra emendar a rodada seguinte sozinho. Tela opaca: painel de LED
    // não compõe sobre câmera.
    path: 'led/:tournamentId/quadra/:courtId',
    title: 'Painel da quadra — NexaGO',
    loadComponent: () => import('./publico/led/led-page.component').then((m) => m.LedPageComponent),
  },
  {
    // Overlay por QUADRA: segue o que está na quadra e emenda a rodada seguinte sozinho, em vez
    // de alguém trocar o id da partida na URL no meio da transmissão. A rota por partida abaixo
    // continua valendo pra quem já configurou.
    path: 'overlay/:tournamentId/quadra/:courtId',
    title: 'Placar ao vivo — NexaGO',
    loadComponent: () =>
      import('./publico/overlay/overlay-page.component').then((m) => m.OverlayPageComponent),
  },
  {
    // Overlay de placar pra transmissão — PÚBLICO, sem guard nenhum. É o Browser Source que o
    // OBS carrega, e um Browser Source não tem como fazer login. Lê só coleções com
    // `read: if true` (matches/teams/public_profiles/tournaments), as mesmas de `/t/:id`.
    // `?pos=tl|tr|bl|br` escolhe o canto; o padrão é o superior esquerdo.
    path: 'overlay/:matchId',
    title: 'Placar ao vivo — NexaGO',
    loadComponent: () =>
      import('./publico/overlay/overlay-page.component').then((m) => m.OverlayPageComponent),
  },
  {
    // Transmissão do torneio — PÚBLICA, sem guard (Browser Source do OBS). Segue a quadra
    // escolhida na tela "Transmissão" do painel (`tournaments/{id}/broadcast/control`): trocar
    // de quadra no meio da live não exige mexer no OBS. Mesmo componente do overlay, então o
    // fundo transparente (`body:has(og-overlay-page)`) vale aqui também.
    path: 'transmissao/:tournamentId',
    title: 'Transmissão ao vivo — NexaGO',
    data: { transmissao: true },
    loadComponent: () =>
      import('./publico/overlay/overlay-page.component').then((m) => m.OverlayPageComponent),
  },
  {
    // Comprovante público do sorteio: a sequência completa com horários e hashes. É o link
    // que o organizador manda no grupo quando alguém reclama.
    path: 'sorteio/:sessionId/comprovante',
    title: 'Comprovante do sorteio — NexaGO',
    loadComponent: () =>
      import('./publico/sorteio-comprovante.component').then((m) => m.SorteioComprovanteComponent),
  },
  {
    // Telão do Sorteio de brindes — PÚBLICO, sem guard (TV da arena / OBS), como o do sorteio
    // de chaves. Lê só `prizeDraws/{id}` (leitura pública, escrita só por callable) e o nome
    // do torneio.
    path: 'brindes/:tournamentId',
    title: 'Sorteio de brindes — NexaGO',
    loadComponent: () =>
      import('./publico/brindes-telao-page.component').then((m) => m.BrindesTelaoPageComponent),
  },
  {
    // Comprovante público do Sorteio de brindes: o registro encadeado por hash. Nunca mostra
    // código de retirada (ele não está no doc público).
    path: 'brindes/:tournamentId/comprovante',
    title: 'Comprovante do sorteio de brindes — NexaGO',
    loadComponent: () =>
      import('./publico/brindes-comprovante.component').then((m) => m.BrindesComprovanteComponent),
  },
  {
    // Fora do shell do painel: fica aberta na TV da arena em tela cheia, e PÚBLICA — sem
    // guard nenhum, como o telão do sorteio. Exigir login era pedir pra digitar senha de
    // organizador num controle de smart TV minutos antes de a rodada começar, e a senha
    // acabava indo pro grupo do staff. Não há dado novo exposto: o telão lê `tournaments`,
    // `matches`, `teams` e `public_profiles`, as quatro com `read: if true` — as mesmas de
    // `/t/:id` e do overlay do OBS, que já são públicos.
    path: 'telao/:tournamentId',
    title: 'Telão ao vivo — NexaGO',
    loadComponent: () => import('./painel/telao/telao-page.component').then((m) => m.TelaoPageComponent),
  },
  {
    path: 'painel',
    canActivate: [authGuard, organizerGuard],
    loadComponent: () => import('./painel/shell/panel-shell.component').then((m) => m.PanelShellComponent),
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'inicio' },

      // ── Nível 1 · Portal (global) ────────────────────────────
      {
        path: 'inicio',
        title: 'Início — NexaGO Organizador',
        loadComponent: () => import('./painel/inicio/panel-inicio.component').then((m) => m.PanelInicioComponent),
      },
      {
        path: 'eventos',
        title: 'Meus torneios — NexaGO Organizador',
        loadComponent: () => import('./painel/eventos/eventos-list.component').then((m) => m.EventosListComponent),
      },
      {
        path: 'financeiro',
        // Sem guard de propósito (spec da carteira do torneio, 16/09/2026): quem não
        // alcança caixa nenhum cai no estado vazio da tela, que explica de quem é o
        // Financeiro. Redirecionar em silêncio escondia o motivo e tornava aquele estado
        // vazio inalcançável. O menu é que esconde o item; a fronteira do dinheiro são as
        // rules e a callable de saque, que recusam o administrador com id forjado.
        title: 'Financeiro — NexaGO Organizador',
        loadComponent: () => import('./painel/financeiro/financeiro.component').then((m) => m.FinanceiroComponent),
      },
      {
        // Sem guard: a flag `appConfig/tournamentPlans` só esconde o item do menu (link direto
        // e QA funcionam). Contratar exige ser dono do evento — quem confere é a callable.
        path: 'planos',
        title: 'Planos & Sponsors — NexaGO Organizador',
        loadComponent: () => import('./painel/planos/planos.component').then((m) => m.PlanosComponent),
      },
      {
        path: 'planos/:tournamentId/sponsors',
        title: 'Sponsors do evento — NexaGO Organizador',
        loadComponent: () =>
          import('./painel/planos/plano-sponsors.component').then((m) => m.PlanoSponsorsComponent),
      },
      {
        path: 'reputacao',
        title: 'Reputação — NexaGO Organizador',
        loadComponent: () => import('./painel/reputacao/reputacao.component').then((m) => m.ReputacaoComponent),
      },
      {
        path: 'notificacoes',
        title: 'Notificações — NexaGO Organizador',
        loadComponent: () =>
          import('./painel/notificacoes/organizer-notifications.component').then(
            (m) => m.OrganizerNotificationsComponent,
          ),
      },
      {
        path: 'novo-evento',
        title: 'Novo evento — NexaGO Organizador',
        loadComponent: () => import('./painel/eventos/novo-evento.component').then((m) => m.NovoEventoComponent),
      },
      {
        path: 'novo-torneio',
        title: 'Criar torneio — NexaGO Organizador',
        loadComponent: () => import('./painel/eventos/wizard/criar-torneio.component').then((m) => m.CriarTorneioComponent),
      },
      {
        path: 'nova-liga',
        title: 'Criar liga — NexaGO Organizador',
        loadComponent: () => import('./painel/eventos/wizard/criar-liga.component').then((m) => m.CriarLigaComponent),
      },
      {
        path: 'nova-etapa',
        title: 'Nova etapa — NexaGO Organizador',
        loadComponent: () => import('./painel/eventos/wizard/criar-etapa.component').then((m) => m.CriarEtapaComponent),
      },
      {
        path: 'nova-escada',
        title: 'Criar Ranking Escada — NexaGO Organizador',
        loadComponent: () => import('./painel/escadas/criar-escada.component').then((m) => m.CriarEscadaComponent),
      },
      {
        path: 'escadas',
        title: 'Rankings Escada — NexaGO Organizador',
        loadComponent: () => import('./painel/escadas/escadas-list.component').then((m) => m.EscadasListComponent),
      },
      {
        path: 'escadas/:ladderId',
        title: 'Ranking Escada — NexaGO Organizador',
        loadComponent: () => import('./painel/escadas/escada-detalhe.component').then((m) => m.EscadaDetalheComponent),
      },
      {
        path: 'escadas/:ladderId/grupos/:groupId',
        title: 'Grupo do Ranking Escada — NexaGO Organizador',
        loadComponent: () => import('./painel/escadas/escada-grupo.component').then((m) => m.EscadaGrupoComponent),
      },
      {
        path: 'links',
        title: 'Links — NexaGO Organizador',
        loadComponent: () => import('./painel/links/links.component').then((m) => m.LinksComponent),
      },
      {
        // Documentação do painel: todo organizador, inclusive quem só é mídia de um torneio.
        path: 'ajuda',
        title: 'Documentação — NexaGO Organizador',
        loadComponent: () => import('./painel/help/panel-help.component').then((m) => m.PanelHelpComponent),
      },
      {
        path: 'config',
        title: 'Configurações — NexaGO Organizador',
        loadComponent: () => import('./painel/config/config.component').then((m) => m.ConfigComponent),
      },

      // ── Nível 2 · Liga selecionada ───────────────────────────
      {
        path: 'ligas/:leagueId',
        children: [
          {
            path: '',
            pathMatch: 'full',
            title: 'Liga — NexaGO Organizador',
            loadComponent: () => import('./painel/ligas/liga-visao-geral.component').then((m) => m.LigaVisaoGeralComponent),
          },
          {
            path: 'etapas',
            title: 'Etapas da liga — NexaGO Organizador',
            loadComponent: () => import('./painel/ligas/liga-etapas.component').then((m) => m.LigaEtapasComponent),
          },
          {
            path: 'ranking',
            title: 'Ranking da liga — NexaGO Organizador',
            loadComponent: () => import('./painel/ligas/liga-ranking.component').then((m) => m.LigaRankingComponent),
          },
          {
            path: 'nova-etapa',
            title: 'Nova etapa — NexaGO Organizador',
            loadComponent: () => import('./painel/eventos/wizard/criar-etapa.component').then((m) => m.CriarEtapaComponent),
          },
        ],
      },

      // Rotas antigas (pré-cascata) — telas globais que agora vivem no contexto do torneio.
      { path: 'inscricoes', redirectTo: 'eventos' },
      { path: 'comunicacao', redirectTo: 'eventos' },
      { path: 'telao', redirectTo: 'eventos' },
      {
        path: 'chaveamento',
        children: [
          { path: '', pathMatch: 'full', redirectTo: '/painel/eventos' },
          { path: '**', redirectTo: '/painel/eventos' },
        ],
      },

      // ── Nível 2 · Torneio selecionado ────────────────────────
      {
        path: 'eventos/:id',
        // Mídia (papel de equipe) só alcança a Transmissão — qualquer outra rota do torneio,
        // inclusive digitada à mão, volta pra ela.
        canActivateChild: [mediaTournamentGuard],
        children: [
          {
            path: '',
            pathMatch: 'full',
            title: 'Torneio — NexaGO Organizador',
            loadComponent: () => import('./painel/eventos/torneio-detalhe.component').then((m) => m.TorneioDetalheComponent),
          },
          {
            path: 'inscricoes',
            title: 'Inscrições — NexaGO Organizador',
            loadComponent: () => import('./painel/inscricoes/inscricoes.component').then((m) => m.InscricoesComponent),
          },
          {
            path: 'uniformes',
            title: 'Uniformes — NexaGO Organizador',
            loadComponent: () => import('./painel/uniformes/uniformes.component').then((m) => m.UniformesComponent),
          },
          {
            path: 'agendamento',
            title: 'Agendamento — NexaGO Organizador',
            loadComponent: () => import('./painel/chaveamento/agendamento.component').then((m) => m.AgendamentoComponent),
          },
          {
            path: 'telao',
            title: 'Telão ao vivo — NexaGO Organizador',
            loadComponent: () => import('./painel/telao/telao-config.component').then((m) => m.TelaoConfigComponent),
          },
          {
            path: 'destaque',
            title: 'Destaque — NexaGO Organizador',
            canActivate: [votingAreaGuard],
            loadComponent: () => import('./painel/destaque/destaque-overview.component').then((m) => m.DestaqueOverviewComponent),
          },
          {
            path: 'destaque/configurar',
            title: 'Configurar votação — NexaGO Organizador',
            canActivate: [votingAreaGuard],
            loadComponent: () => import('./painel/destaque/destaque-config.component').then((m) => m.DestaqueConfigComponent),
          },
          {
            path: 'destaque/:categoryId',
            title: 'Destaque da categoria — NexaGO Organizador',
            canActivate: [votingAreaGuard],
            loadComponent: () => import('./painel/destaque/destaque-category.component').then((m) => m.DestaqueCategoryComponent),
          },
          {
            path: 'transmissao',
            title: 'Transmissão — NexaGO Organizador',
            loadComponent: () => import('./painel/transmissao/transmissao.component').then((m) => m.TransmissaoComponent),
          },
          {
            path: 'brindes',
            children: [
              {
                path: '',
                pathMatch: 'full',
                title: 'Sorteio de brindes — NexaGO Organizador',
                loadComponent: () => import('./painel/brindes/brindes.component').then((m) => m.BrindesComponent),
              },
              {
                path: 'console',
                title: 'Console do sorteio de brindes — NexaGO Organizador',
                loadComponent: () =>
                  import('./painel/brindes/brindes-console.component').then((m) => m.BrindesConsoleComponent),
              },
            ],
          },
          {
            path: 'comunicacao',
            title: 'Comunicação — NexaGO Organizador',
            loadComponent: () => import('./painel/comunicacao/comunicacao.component').then((m) => m.ComunicacaoComponent),
          },
          {
            path: 'equipe',
            title: 'Equipe — NexaGO Organizador',
            loadComponent: () => import('./painel/equipe/equipe.component').then((m) => m.EquipeComponent),
          },
          {
            path: 'avaliacoes',
            title: 'Avaliações — NexaGO Organizador',
            loadComponent: () => import('./painel/avaliacoes/avaliacoes-torneio.component').then((m) => m.AvaliacoesTorneioComponent),
          },
          {
            path: 'nova-etapa',
            title: 'Nova etapa — NexaGO Organizador',
            loadComponent: () => import('./painel/eventos/wizard/criar-etapa.component').then((m) => m.CriarEtapaComponent),
          },

          // ── Nível 3 · Categoria selecionada ──────────────────
          {
            path: 'categorias/:catId',
            children: [
              { path: '', pathMatch: 'full', redirectTo: 'duplas' },
              {
                path: 'duplas',
                title: 'Duplas — NexaGO Organizador',
                loadComponent: () => import('./painel/eventos/categoria-detalhe.component').then((m) => m.CategoriaDetalheComponent),
              },
              {
                path: 'seeds',
                title: 'Gerar chave — NexaGO Organizador',
                loadComponent: () => import('./painel/eventos/seeds.component').then((m) => m.SeedsComponent),
              },
              {
                path: 'sorteio',
                children: [
                  {
                    path: '',
                    pathMatch: 'full',
                    title: 'Sorteio ao vivo — NexaGO Organizador',
                    data: { hiddenScreen: 'draw' },
                    loadComponent: kobHiddenScreen,
                    children: [
                      {
                        path: '',
                        loadComponent: () =>
                          import('./painel/sorteio/sorteio-config.component').then(
                            (m) => m.SorteioConfigComponent,
                          ),
                      },
                    ],
                  },
                  {
                    path: 'console',
                    title: 'Console do sorteio — NexaGO Organizador',
                    data: { hiddenScreen: 'draw' },
                    loadComponent: kobHiddenScreen,
                    children: [
                      {
                        path: '',
                        loadComponent: () =>
                          import('./painel/sorteio/sorteio-console.component').then(
                            (m) => m.SorteioConsoleComponent,
                          ),
                      },
                    ],
                  },
                ],
              },
              {
                path: 'grupos',
                title: 'Fase de grupos — NexaGO Organizador',
                data: { hiddenScreen: 'groups' },
                loadComponent: kobHiddenScreen,
                children: [
                  { path: '', loadComponent: () => import('./painel/chaveamento/grupos.component').then((m) => m.GruposComponent) },
                ],
              },
              {
                path: 'chave',
                title: 'Chaveamento — NexaGO Organizador',
                loadComponent: () => import('./painel/chaveamento/chaveamento.component').then((m) => m.ChaveamentoComponent),
              },
              {
                path: 'jogos',
                title: 'Jogos & placares — NexaGO Organizador',
                loadComponent: () => import('./painel/chaveamento/jogos.component').then((m) => m.JogosComponent),
              },
              {
                path: 'agendamento',
                title: 'Agendamento — NexaGO Organizador',
                loadComponent: () => import('./painel/chaveamento/agendamento.component').then((m) => m.AgendamentoComponent),
              },
              {
                path: 'comunicacao',
                title: 'Comunicação — NexaGO Organizador',
                loadComponent: () => import('./painel/comunicacao/comunicacao.component').then((m) => m.ComunicacaoComponent),
              },
              {
                path: 'placar/:matchId',
                title: 'Placar — NexaGO Organizador',
                loadComponent: () => import('./painel/chaveamento/placar.component').then((m) => m.PlacarComponent),
              },
              {
                path: 'ao-vivo/:matchId',
                title: 'Mesa ao vivo — NexaGO Organizador',
                loadComponent: () => import('./painel/chaveamento/mesa-ao-vivo.component').then((m) => m.MesaAoVivoComponent),
              },
            ],
          },
        ],
      },
    ],
  },
  { path: '**', redirectTo: '' },
];
