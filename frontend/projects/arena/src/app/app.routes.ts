import { Routes } from '@angular/router';
import { arenaAreaGuard, arenaOwnerGuard } from './auth/arena-area.guard';
import { arenaSelectionGuard } from './auth/arena-selection.guard';
import { authGuard } from './auth/auth.guard';

export const routes: Routes = [
  { path: '', pathMatch: 'full', redirectTo: 'entrar' },
  {
    path: 'entrar',
    title: 'Entrar — NexaGO Arena',
    loadComponent: () => import('./auth/login.component').then((m) => m.LoginComponent),
  },
  {
    path: 'entrar/recuperar',
    title: 'Recuperar senha — NexaGO Arena',
    loadComponent: () =>
      import('./auth/forgot-password.component').then((m) => m.ForgotPasswordComponent),
  },
  {
    path: 'entrar/enviado',
    title: 'E-mail enviado — NexaGO Arena',
    loadComponent: () => import('./auth/email-sent.component').then((m) => m.EmailSentComponent),
  },
  {
    path: 'entrar/redefinir',
    title: 'Redefinir senha — NexaGO Arena',
    loadComponent: () =>
      import('./auth/reset-password.component').then((m) => m.ResetPasswordComponent),
  },
  {
    path: 'cadastro',
    title: 'Cadastrar arena — NexaGO Arena',
    loadComponent: () => import('./auth/signup.component').then((m) => m.SignupComponent),
  },
  {
    path: 'painel/selecionar-arena',
    title: 'Selecionar arena — NexaGO Arena',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./painel/arena-selection/panel-arena-selection.component').then(
        (m) => m.PanelArenaSelectionComponent,
      ),
  },
  {
    path: 'painel',
    title: 'Painel — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard],
    loadComponent: () =>
      import('./painel/home/panel-home.component').then((m) => m.PanelHomeComponent),
  },
  {
    path: 'painel/agenda',
    title: 'Agenda — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/agenda/panel-agenda.component').then((m) => m.PanelAgendaComponent),
  },
  {
    path: 'painel/agenda/horarios',
    title: 'Agenda por horário — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/agenda/panel-agenda-hours.component').then((m) => m.PanelAgendaHoursComponent),
  },
  {
    path: 'painel/agenda/chuva',
    title: 'Modo chuva — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/weather/panel-weather-rain-mode.component').then(
        (m) => m.PanelWeatherRainModeComponent,
      ),
  },
  {
    path: 'painel/agenda/chuva/politica',
    title: 'Política de clima — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/weather/panel-weather-policy.component').then(
        (m) => m.PanelWeatherPolicyComponent,
      ),
  },
  {
    path: 'painel/agenda/chuva/solicitacoes',
    title: 'Solicitações de clima — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/weather/panel-weather-requests.component').then(
        (m) => m.PanelWeatherRequestsComponent,
      ),
  },
  {
    path: 'painel/agenda/cancelamento',
    title: 'Política de cancelamento — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/cancel-policy/panel-cancel-policy.component').then(
        (m) => m.PanelCancelPolicyComponent,
      ),
  },
  {
    path: 'painel/reservas',
    title: 'Reservas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/bookings/panel-bookings.component').then((m) => m.PanelBookingsComponent),
  },
  {
    path: 'painel/reservas/:id',
    title: 'Detalhe da reserva — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/bookings/panel-booking-detail.component').then(
        (m) => m.PanelBookingDetailComponent,
      ),
  },
  {
    path: 'painel/horarios-fixos',
    title: 'Horários fixos — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/recurring/panel-recurring.component').then((m) => m.PanelRecurringComponent),
  },
  {
    path: 'painel/planos-horario',
    title: 'Planos de horário — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/planos-horario/panel-ph-plans.component').then((m) => m.PanelPhPlansComponent),
  },
  {
    path: 'painel/planos-horario/novo',
    title: 'Novo plano de horário — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/planos-horario/panel-ph-plan-editor.component').then((m) => m.PanelPhPlanEditorComponent),
  },
  {
    path: 'painel/planos-horario/assinantes',
    title: 'Assinantes dos planos — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/planos-horario/panel-ph-subscribers.component').then((m) => m.PanelPhSubscribersComponent),
  },
  {
    path: 'painel/planos-horario/grade',
    title: 'Grade da semana — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/planos-horario/panel-ph-grid.component').then((m) => m.PanelPhGridComponent),
  },
  {
    path: 'painel/planos-horario/espera',
    title: 'Lista de espera dos planos — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/planos-horario/panel-ph-waitlist.component').then((m) => m.PanelPhWaitlistComponent),
  },
  {
    path: 'painel/planos-horario/:planId',
    title: 'Editar plano de horário — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/planos-horario/panel-ph-plan-editor.component').then((m) => m.PanelPhPlanEditorComponent),
  },
  {
    path: 'painel/clientes',
    title: 'Clientes — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () => import('./painel/crm/panel-crm.component').then((m) => m.PanelCrmComponent),
  },
  {
    path: 'painel/clubinho',
    title: 'Clubinho — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/clubinho/panel-clubs.component').then((m) => m.PanelClubsComponent),
  },
  {
    path: 'painel/clubinho/novo',
    title: 'Novo clubinho — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/clubinho/panel-club-form.component').then((m) => m.PanelClubFormComponent),
  },
  {
    path: 'painel/clubinho/:clubId/editar',
    title: 'Editar clubinho — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/clubinho/panel-club-form.component').then((m) => m.PanelClubFormComponent),
  },
  {
    path: 'painel/clubinho/:clubId/sessao/:sessionId',
    title: 'Sessão do clubinho — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/clubinho/panel-club-session.component').then(
        (m) => m.PanelClubSessionComponent,
      ),
  },
  {
    path: 'painel/clubinho/:clubId',
    title: 'Clubinho — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/clubinho/panel-club-detail.component').then(
        (m) => m.PanelClubDetailComponent,
      ),
  },
  {
    path: 'painel/aulas',
    title: 'Aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-overview.component').then((m) => m.PanelAulasOverviewComponent),
  },
  {
    path: 'painel/aulas/agenda',
    title: 'Agenda de aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-agenda.component').then((m) => m.PanelAulasAgendaComponent),
  },
  {
    path: 'painel/aulas/turmas',
    title: 'Turmas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-classes.component').then((m) => m.PanelAulasClassesComponent),
  },
  {
    path: 'painel/aulas/turmas/nova',
    title: 'Nova turma — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-class-form.component').then((m) => m.PanelAulaClassFormComponent),
  },
  {
    path: 'painel/aulas/turmas/:classId/editar',
    title: 'Editar turma — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-class-form.component').then((m) => m.PanelAulaClassFormComponent),
  },
  {
    path: 'painel/aulas/turmas/:classId',
    title: 'Turma — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-class-detail.component').then((m) => m.PanelAulaClassDetailComponent),
  },
  {
    path: 'painel/aulas/aula/:sessionId',
    title: 'Aula — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-session.component').then((m) => m.PanelAulaSessionComponent),
  },
  {
    path: 'painel/aulas/professores',
    title: 'Professores — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-teachers.component').then((m) => m.PanelAulasTeachersComponent),
  },
  {
    // Repasse: quanto o professor ganha é do financeiro (rule de `arenaClassPayouts`).
    path: 'painel/aulas/repasse',
    title: 'Repasse dos professores — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-payouts.component').then((m) => m.PanelAulasPayoutsComponent),
  },
  {
    path: 'painel/aulas/repasse/:teacherId',
    title: 'Repasse do professor — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-teacher-payout.component').then((m) => m.PanelAulaTeacherPayoutComponent),
  },
  {
    path: 'painel/aulas/alunos',
    title: 'Alunos — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-students.component').then((m) => m.PanelAulasStudentsComponent),
  },
  {
    // Pedidos de cancelamento do plano de aula feitos pelo app (aviso prévio e multa); o push
    // "aluno pediu para sair" abre aqui.
    path: 'painel/aulas/cancelamentos',
    title: 'Cancelamentos de aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-cancellations.component').then((m) => m.PanelAulasCancellationsComponent),
  },
  {
    path: 'painel/aulas/alunos/:enrollmentId',
    title: 'Aluno — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-student-detail.component').then((m) => m.PanelAulaStudentDetailComponent),
  },
  {
    // Conversas da gestão com os alunos (chat do app no lugar do WhatsApp); o push da resposta
    // do aluno abre `painel/aulas/mensagens/{id}`.
    path: 'painel/aulas/mensagens',
    title: 'Mensagens das aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-messages.component').then((m) => m.PanelAulasMessagesComponent),
  },
  {
    path: 'painel/aulas/mensagens/:conversationId',
    title: 'Mensagens das aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-messages.component').then((m) => m.PanelAulasMessagesComponent),
  },
  {
    path: 'painel/aulas/matricula',
    title: 'Nova matrícula — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-enrollment.component').then((m) => m.PanelAulaEnrollmentComponent),
  },
  {
    path: 'painel/aulas/planos',
    title: 'Planos de aula — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-plans.component').then((m) => m.PanelAulasPlansComponent),
  },
  {
    path: 'painel/aulas/planos/novo',
    title: 'Novo plano de aula — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-plan-editor.component').then((m) => m.PanelAulaPlanEditorComponent),
  },
  {
    path: 'painel/aulas/planos/:planId',
    title: 'Plano de aula — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aula-plan-editor.component').then((m) => m.PanelAulaPlanEditorComponent),
  },
  {
    path: 'painel/aulas/contratos',
    title: 'Contratos de aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-contracts.component').then((m) => m.PanelAulasContractsComponent),
  },
  {
    path: 'painel/aulas/avaliacoes',
    title: 'Avaliações de aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-reviews.component').then((m) => m.PanelAulasReviewsComponent),
  },
  {
    path: 'painel/aulas/regras',
    title: 'Regras de aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-rules.component').then((m) => m.PanelAulasRulesComponent),
  },
  {
    path: 'painel/aulas/vitrine',
    title: 'Vitrine de aulas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('agenda')],
    loadComponent: () =>
      import('./painel/aulas/panel-aulas-showcase.component').then((m) => m.PanelAulasShowcaseComponent),
  },
  {
    path: 'painel/financeiro',
    title: 'Financeiro — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/finance/panel-finance.component').then((m) => m.PanelFinanceComponent),
  },
  {
    path: 'painel/financeiro/relatorios',
    title: 'Relatórios — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/finance/panel-finance-reports.component').then(
        (m) => m.PanelFinanceReportsComponent,
      ),
  },
  {
    path: 'painel/financeiro/notas',
    title: 'Notas fiscais — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/finance/panel-fiscal-invoices.component').then(
        (m) => m.PanelFiscalInvoicesComponent,
      ),
  },
  {
    path: 'painel/financeiro/creditos-clima',
    title: 'Créditos de clima — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/weather/panel-weather-credits.component').then(
        (m) => m.PanelWeatherCreditsComponent,
      ),
  },
  {
    path: 'painel/comandas',
    title: 'Comandas — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('comandas')],
    loadComponent: () =>
      import('./painel/orders/panel-orders.component').then((m) => m.PanelOrdersComponent),
  },
  {
    path: 'painel/comandas/:id',
    title: 'Comanda — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('comandas')],
    loadComponent: () =>
      import('./painel/orders/panel-order-detail.component').then(
        (m) => m.PanelOrderDetailComponent,
      ),
  },
  {
    path: 'painel/estoque',
    title: 'Estoque — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('estoque')],
    loadComponent: () =>
      import('./painel/stock/panel-stock.component').then((m) => m.PanelStockComponent),
  },
  {
    path: 'painel/estoque/novo',
    title: 'Novo produto — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('estoque')],
    loadComponent: () =>
      import('./painel/stock/panel-stock-form.component').then((m) => m.PanelStockFormComponent),
  },
  {
    path: 'painel/estoque/:id/editar',
    title: 'Produto — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('estoque')],
    loadComponent: () =>
      import('./painel/stock/panel-stock-detail.component').then(
        (m) => m.PanelStockDetailComponent,
      ),
  },
  {
    path: 'painel/promocoes',
    title: 'Promoções — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/promotions/panel-promotions.component').then((m) => m.PanelPromotionsComponent),
  },
  {
    path: 'painel/preco-por-perfil',
    title: 'Tipos de cliente — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/athlete-pricing/panel-athlete-pricing.component').then((m) => m.PanelAthletePricingComponent),
  },
  {
    path: 'painel/promocoes/nova',
    title: 'Nova promoção — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/promotions/panel-promotion-form.component').then(
        (m) => m.PanelPromotionFormComponent,
      ),
  },
  {
    path: 'painel/promocoes/:id/editar',
    title: 'Editar promoção — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/promotions/panel-promotion-form.component').then(
        (m) => m.PanelPromotionFormComponent,
      ),
  },
  {
    path: 'painel/horarios-pico',
    title: 'Horários de pico — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/peak-rules/panel-peak-rules.component').then((m) => m.PanelPeakRulesComponent),
  },
  {
    path: 'painel/horarios-pico/nova',
    title: 'Nova regra de pico — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/peak-rules/panel-peak-rule-form.component').then(
        (m) => m.PanelPeakRuleFormComponent,
      ),
  },
  {
    path: 'painel/horarios-pico/:id/editar',
    title: 'Editar regra de pico — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/peak-rules/panel-peak-rule-form.component').then(
        (m) => m.PanelPeakRuleFormComponent,
      ),
  },
  {
    path: 'painel/cupons',
    title: 'Cupons — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/coupons/panel-coupons.component').then((m) => m.PanelCouponsComponent),
  },
  {
    path: 'painel/cupons/novo',
    title: 'Novo cupom — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/coupons/panel-coupon-form.component').then((m) => m.PanelCouponFormComponent),
  },
  {
    path: 'painel/cupons/:couponId/editar',
    title: 'Editar cupom — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('promocoes')],
    loadComponent: () =>
      import('./painel/coupons/panel-coupon-form.component').then((m) => m.PanelCouponFormComponent),
  },
  {
    path: 'painel/links',
    title: 'Links — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('site')],
    loadComponent: () =>
      import('./painel/links/panel-links.component').then((m) => m.PanelLinksComponent),
  },
  {
    path: 'painel/meu-site',
    title: 'Meu site — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('site')],
    loadComponent: () =>
      import('./painel/site/panel-site.component').then((m) => m.PanelSiteComponent),
  },
  {
    path: 'painel/torneios',
    title: 'Torneios — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('torneios')],
    loadComponent: () =>
      import('./painel/tournaments/panel-tournaments.component').then((m) => m.PanelTournamentsComponent),
  },
  {
    path: 'painel/quadras',
    title: 'Quadras — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('quadras')],
    loadComponent: () =>
      import('./painel/courts/panel-courts.component').then((m) => m.PanelCourtsComponent),
  },
  {
    path: 'painel/quadras/nova',
    title: 'Nova quadra — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('quadras')],
    loadComponent: () =>
      import('./painel/courts/panel-court-form.component').then((m) => m.PanelCourtFormComponent),
  },
  {
    path: 'painel/quadras/:id/editar',
    title: 'Editar quadra — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('quadras')],
    loadComponent: () =>
      import('./painel/courts/panel-court-form.component').then((m) => m.PanelCourtFormComponent),
  },
  {
    path: 'painel/fiscal',
    title: 'Notas fiscais — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/fiscal/panel-fiscal.component').then((m) => m.PanelFiscalComponent),
  },
  {
    path: 'painel/relatorios/ocupacao',
    title: 'Ocupação — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('financeiro')],
    loadComponent: () =>
      import('./painel/reports/panel-occupancy-report.component').then(
        (m) => m.PanelOccupancyReportComponent,
      ),
  },
  {
    path: 'painel/avaliacoes',
    title: 'Avaliações — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('comunidade')],
    loadComponent: () =>
      import('./painel/reviews/panel-reviews.component').then((m) => m.PanelReviewsComponent),
  },
  {
    path: 'painel/seguidores',
    title: 'Seguidores — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('comunidade')],
    loadComponent: () =>
      import('./painel/followers/panel-followers.component').then((m) => m.PanelFollowersComponent),
  },
  {
    path: 'painel/ranking',
    title: 'Ranking de clientes — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('comunidade')],
    loadComponent: () =>
      import('./painel/ranking/panel-ranking.component').then((m) => m.PanelRankingComponent),
  },
  {
    path: 'painel/profissionais',
    title: 'Profissionais — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('perfil')],
    loadComponent: () =>
      import('./painel/profissionais/panel-professionals.component').then(
        (m) => m.PanelProfessionalsComponent,
      ),
  },
  {
    // Antes de `:linkId` — senão "comunicados" casaria como id de vínculo.
    path: 'painel/profissionais/comunicados',
    title: 'Comunicados aos professores — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('perfil')],
    loadComponent: () =>
      import('./painel/profissionais/panel-professor-notices.component').then(
        (m) => m.PanelProfessorNoticesComponent,
      ),
  },
  {
    path: 'painel/profissionais/:linkId',
    title: 'Profissional — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('perfil')],
    loadComponent: () =>
      import('./painel/profissionais/panel-professional-detail.component').then(
        (m) => m.PanelProfessionalDetailComponent,
      ),
  },
  {
    path: 'painel/equipe',
    title: 'Equipe — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaOwnerGuard],
    loadComponent: () =>
      import('./painel/team/panel-team.component').then((m) => m.PanelTeamComponent),
  },
  {
    path: 'painel/planos',
    title: 'Planos — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaOwnerGuard],
    loadComponent: () => import('./painel/plans/panel-plans.component').then((m) => m.PanelPlansComponent),
  },
  {
    path: 'painel/perfil',
    title: 'Perfil — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('perfil')],
    loadComponent: () =>
      import('./painel/profile/panel-profile.component').then((m) => m.PanelProfileComponent),
  },
  {
    path: 'painel/perfil/horarios',
    title: 'Horários de funcionamento — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('perfil')],
    loadComponent: () =>
      import('./painel/profile/panel-profile-hours.component').then(
        (m) => m.PanelProfileHoursComponent,
      ),
  },
  {
    path: 'painel/perfil/cadastro',
    title: 'Dados cadastrais — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('perfil')],
    loadComponent: () =>
      import('./painel/registration/panel-registration.component').then(
        (m) => m.PanelRegistrationComponent,
      ),
  },
  {
    path: 'painel/perfil/contatos',
    title: 'Contatos da arena — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard, arenaAreaGuard('perfil')],
    loadComponent: () =>
      import('./painel/profile/panel-profile-contacts.component').then(
        (m) => m.PanelProfileContactsComponent,
      ),
  },
  // Documentação do painel: qualquer cargo (só precisa de arena selecionada).
  {
    path: 'painel/ajuda',
    title: 'Documentação — NexaGO Arena',
    canActivate: [authGuard, arenaSelectionGuard],
    loadComponent: () => import('./painel/help/panel-help.component').then((m) => m.PanelHelpComponent),
  },
  {
    path: 'convite/:inviteId',
    title: 'Convite de equipe — NexaGO Arena',
    loadComponent: () =>
      import('./auth/accept-invite.component').then((m) => m.AcceptInviteComponent),
  },
  { path: '**', redirectTo: '' },
];
