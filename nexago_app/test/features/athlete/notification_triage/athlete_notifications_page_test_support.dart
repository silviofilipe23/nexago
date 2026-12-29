import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/notifications/notification_navigation.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/data/athlete_notifications_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_notifications_page.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';

import 'notification_triage_test_support.dart';
import 'triage_deck_test_support.dart';

/// A página de verdade, com a caixa, o relógio e as rotas de mentira.
class NotificationsPageHarness {
  NotificationsPageHarness(List<AthleteInboxNotification> items)
    : inbox = FakeInbox(items);

  final FakeInbox inbox;
  final service = FakeInviteService();
  final time = FakeTime();

  late final GoRouter router = GoRouter(
    initialLocation: AppRoutes.athleteNotifications,
    routes: [
      GoRoute(
        path: AppRoutes.athleteNotifications,
        builder: (_, _) => const AthleteNotificationsPage(),
      ),
      _destination(
        AppRoutes.athleteNotificationSettings,
        name: AppRouteNames.athleteNotificationSettings,
      ),
      _destination(AppRoutes.discover, name: AppRouteNames.discover),
      for (final path in const [
        '/torneios-convite/:id',
        '/torneios/:id',
        '/torneios/:id/inscricao',
        '/convite/:id',
        AppRoutes.athleteRanking,
      ])
        _destination(path),
    ],
  );

  static GoRoute _destination(String path, {String? name}) => GoRoute(
    path: path,
    name: name,
    builder: (_, state) => Scaffold(body: Text('destino ${state.uri}')),
  );

  Widget app({required Brightness brightness, required bool still}) =>
      ProviderScope(
        overrides: [
          authProvider.overrideWith((_) => Stream.value(MockUser(uid: 'caio'))),
          athleteNotificationsRepositoryProvider.overrideWithValue(inbox),
          tournamentPartnerInviteServiceProvider.overrideWithValue(service),
          tournamentDetailProvider.overrideWith(
            (_, id) => Stream.value(id == 'copa' ? _copaVerao : null),
          ),
          notificationTriageClockProvider.overrideWithValue(time.clock),
          notificationTriageTimerProvider.overrideWithValue(time.timer),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          routerConfig: router,
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: AppTextScale(child: app!),
          ),
        ),
      );
}

final _copaVerao = TournamentDetail(
  id: 'copa',
  name: 'Copa Verão',
  location: 'Arena Balada',
  city: 'Goiânia',
  dateLabel: '',
  startDate: DateTime(2027, 1, 23),
  endDate: DateTime(2027, 1, 24),
  categories: const [],
  format: TournamentFormat.dupla,
  priceLabel: '',
  priceValue: 0,
  spotsLeft: 0,
  spotsTotal: 0,
  status: TournamentListingStatus.live,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
);

/// Abre a página na tela pedida, já com o entalhe e a barra de gestos do
/// aparelho.
Future<NotificationsPageHarness> pumpNotificationsPage(
  WidgetTester tester,
  List<AthleteInboxNotification> items, {
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  bool still = false,
  void Function(NotificationsPageHarness page)? before,
}) async {
  setTriageSurface(tester, size: size, textScale: textScale);
  final insets = size.height > 700
      ? const FakeViewPadding(top: 59, bottom: 34)
      : const FakeViewPadding(top: 20);
  tester.view
    ..padding = insets
    ..viewPadding = insets;
  final page = NotificationsPageHarness(items);
  addTearDown(page.router.dispose);
  before?.call(page);
  await tester.pumpWidget(page.app(brightness: brightness, still: still));
  await settlePage(tester);
  return page;
}

/// Deixa o movimento terminar sem esperar a dica de arrasto (3 s) nem o
/// esqueleto, que pulsa sem fim.
Future<void> settlePage(WidgetTester tester) async {
  for (var i = 0; i < 75; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

// ── As cenas do protótipo, com os textos que o servidor manda ─────────────

/// Sábado, 18:10: quatro cartões no baralho e oito novidades.
List<AthleteInboxNotification> busyScene() => [
  deckClock(),
  deckInvite(),
  deckPayment(),
  _ranking(const Duration(hours: 4), read: false),
  _bookingInvite(const Duration(hours: 5)),
  triageNotification(
    'score',
    type: 'pelada_score_suggested',
    title: 'Duda marcou o placar',
    body: 'Confira o placar da Arena Balada e envie para todos confirmarem.',
    ago: const Duration(hours: 26),
    data: const {'bookingId': 'b1'},
  ),
  _registration(const Duration(hours: 27)),
  triageNotification(
    'recado',
    type: 'tournament_communication',
    title: 'Recado do organizador',
    body: 'Copa Verão: check-in abre às 07:30 no sábado. Leve documento.',
    ago: const Duration(hours: 28),
    data: const {'tournamentId': 'copa'},
    read: true,
  ),
  _booking(const Duration(hours: 30)),
  _achievement(const Duration(days: 2)),
  triageNotification(
    'horario',
    type: 'slot_vacancy_available',
    title: 'Abriu horário',
    body: 'Arena Balada, sexta às 20:00, Quadra 1.',
    ago: const Duration(days: 2, hours: 2),
    data: const {'arenaId': 'balada'},
    read: true,
  ),
  _acceptedInvite(const Duration(days: 3)),
];

/// No meio da Copa Verão: a pilha do torneio e a mensalidade fora dela.
List<AthleteInboxNotification> tournamentScene() => [
  _copa(
    'partida',
    'Sua partida é a próxima',
    'Quadra 3, contra Bruno/Tito. Previsão 11:35.',
    const Duration(minutes: 5),
    type: 'match_reminder',
  ),
  _copa(
    'parada',
    'Recado do organizador',
    'Copa Verão: Quadra 2 parada por 15 min. Jogos seguem nas quadras 1 e 3.',
    const Duration(minutes: 18),
  ),
  _copa(
    'chave',
    'Chave atualizada',
    'Vocês avançaram para as quartas, Masculino B.',
    const Duration(minutes: 50),
  ),
  _copa(
    'resultado',
    'Resultado lançado',
    'Vocês venceram Igor/Samuca por 2 a 0 (21-17, 21-19).',
    const Duration(minutes: 52),
  ),
  _copa(
    'brindes',
    'Sorteio de brindes começou',
    'Copa Verão: acompanhe ao vivo.',
    const Duration(minutes: 70),
    type: 'prize_draw_started',
  ),
  _copa(
    'anterior',
    'Sua partida é a próxima',
    'Quadra 1, contra Igor/Samuca. Previsão 10:20.',
    const Duration(minutes: 75),
    type: 'match_reminder',
    read: true,
  ),
  triageNotification(
    'mensalidade',
    type: centerInvoiceLinkNotificationType,
    title: 'Mensalidade de janeiro · R\$ 180,00',
    body: 'CT Cerrado: a mensalidade vence em 2 dias. Toque para pagar.',
    ago: const Duration(hours: 2),
    data: const {'invoiceId': 'f1', 'centerId': 'cerrado'},
  ),
  _copa(
    'encerrado',
    'Recado do organizador',
    'Copa Verão: check-in encerrado. Boa competição!',
    const Duration(hours: 3),
    read: true,
  ),
  _copa(
    'checkin',
    'Check-in feito',
    'Caio e Rafa, Masculino B.',
    const Duration(hours: 3, minutes: 10),
    read: true,
  ),
  _bookingInvite(const Duration(hours: 26)),
  _copa(
    'tabela',
    'Tabela publicada',
    'Copa Verão, Grupo C: vocês estreiam às 09:00 na Quadra 2.',
    const Duration(hours: 27),
    read: true,
  ),
  _achievement(const Duration(days: 2)),
];

/// Domingo de manhã: tudo lido, nada pendente.
List<AthleteInboxNotification> allClearScene() => [
  triageNotification(
    'resultado',
    type: 'match_result',
    title: 'Resultado lançado',
    body: 'Vocês venceram por 21 a 18 na Arena Balada.',
    ago: const Duration(hours: 13),
    data: const {'url': '/my-bookings'},
    read: true,
  ),
  _ranking(const Duration(hours: 19), read: true),
  _registration(const Duration(days: 2)),
  _booking(const Duration(days: 2, hours: 2)),
  _achievement(const Duration(days: 3)),
  _acceptedInvite(const Duration(days: 4)),
];

AthleteInboxNotification _copa(
  String id,
  String title,
  String body,
  Duration ago, {
  String type = 'tournament_communication',
  bool read = false,
}) => triageNotification(
  id,
  type: type,
  title: title,
  body: body,
  ago: ago,
  data: const {'tournamentId': 'copa', 'matchId': 'm1'},
  read: read,
);

AthleteInboxNotification _ranking(Duration ago, {required bool read}) =>
    triageNotification(
      'ranking',
      type: 'ranking_up',
      title: 'Você subiu no ranking',
      body:
          'Agora você é o 12º no vôlei de praia em Goiânia. Subiu 3 posições.',
      ago: ago,
      read: read,
    );

AthleteInboxNotification _bookingInvite(Duration ago) => triageNotification(
  'jogar',
  type: 'booking_invite',
  title: 'Você foi convidado para jogar',
  body: 'Duda Alves te chamou para jogar na Arena Balada · dom, 17/01 às 08:00',
  ago: ago,
  data: const {'inviteId': 'i9', 'bookingId': 'b9'},
  read: true,
);

AthleteInboxNotification _registration(Duration ago) => triageNotification(
  'inscricao',
  type: 'tournament_registration_confirmed',
  title: 'Inscrição confirmada',
  body: 'Circuito Cerrado, 2ª etapa, Masculino B, com Léo Prado.',
  ago: ago,
  data: const {'tournamentId': 'cerrado', 'url': '/torneios/cerrado/inscricao'},
  read: true,
);

AthleteInboxNotification _booking(Duration ago) => triageNotification(
  'reserva',
  type: 'arena_booking_created',
  title: 'Reserva confirmada',
  body: 'Arena Balada, Quadra 2, sábado às 19:00.',
  ago: ago,
  read: true,
);

AthleteInboxNotification _achievement(Duration ago) => triageNotification(
  'conquista',
  type: 'achievement',
  title: 'Conquista desbloqueada',
  body: '10 jogos no mês. +150 XP.',
  ago: ago,
  read: true,
);

AthleteInboxNotification _acceptedInvite(Duration ago) => triageNotification(
  'aceito',
  type: 'tournament_partner_invite',
  title: 'Léo Prado quer jogar com você',
  body:
      'Aceite o convite para competir na categoria Masculino B do Circuito '
      'Cerrado.',
  ago: ago,
  data: const {'inviteId': 'invite-2', 'inviteResponse': 'accepted'},
  read: true,
);
