import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/booking_invite_model.dart';
import 'package:nexago_app/features/athlete/domain/booking_invite_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_pending_rail.dart';
import 'package:nexago_app/features/athlete_billing/application/athlete_billing_providers.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_providers.dart';

final _now = DateTime.now();

final _overdue = AthleteCharge(
  id: 'c1',
  kind: AthleteChargeKind.classes,
  title: 'Aulas',
  payee: 'Arena Sol',
  amountReais: 180,
  state: AthleteChargeState.overdue,
  target: const ClassInvoiceTarget('https://example.com'),
);

final _bookingInvite = BookingInvite(
  id: 'inv-1',
  bookingId: 'bk1',
  arenaId: 'a1',
  arenaName: 'Arena Sol',
  courtName: 'Quadra 1',
  date: '2026-12-19',
  startTime: '19:00',
  endTime: '20:00',
  invitedByUid: 'u2',
  invitedByName: 'Pedro',
  status: 'pending',
  createdAt: _now,
  expiresAt: _now.add(const Duration(days: 1)),
);

final _partnerInvite = TournamentPartnerInvite(
  id: 'pi-1',
  tournamentId: 't1',
  categoryId: 'c1',
  inviterUid: 'u3',
  inviterName: 'Ana',
  inviteeUid: 'me',
  inviteeName: 'João',
  status: 'pending',
  createdAt: _now,
  expiresAt: _now.add(const Duration(days: 2)),
);

Widget _harness({
  List<AthleteCharge> charges = const [],
  List<BookingInvite> bookingInvites = const [],
  List<TournamentPartnerInvite> received = const [],
  List<TournamentReviewInvite> reviews = const [],
}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: AthleteHomePendingRail()),
      ),
      GoRoute(
        path: AppRoutes.bookingInvite,
        builder: (_, state) =>
            Text('CONVITE JOGO ${state.pathParameters['inviteId']}'),
      ),
      GoRoute(
        path: AppRoutes.tournamentPartnerInvite,
        name: AppRouteNames.tournamentPartnerInvite,
        builder: (_, state) =>
            Text('CONVITE DUPLA ${state.pathParameters['inviteId']}'),
      ),
      GoRoute(
        path: AppRoutes.tournamentReview,
        name: AppRouteNames.tournamentReview,
        builder: (_, state) =>
            Text('AVALIAR ${state.pathParameters['tournamentId']}'),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      athleteOpenChargesProvider.overrideWithValue(charges),
      pendingBookingInvitesProvider
          .overrideWith((ref) => Stream.value(bookingInvites)),
      pendingTournamentPartnerInvitesProvider
          .overrideWith((ref) => Stream.value(received)),
      ongoingTournamentPartnerInvitesHomeProvider
          .overrideWith((ref) => Stream.value(const [])),
      pendingTournamentReviewsProvider
          .overrideWith((ref) => Stream.value(reviews)),
      authProvider.overrideWith((ref) => Stream.value(null)),
      athleteTrainingCentersDataProvider
          .overrideWith((ref) async => const MyTrainingCentersData()),
      athleteHasTrainingsProvider.overrideWithValue(false),
    ],
    child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('sem pendência a faixa não aparece', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    expect(find.text('Pra resolver'), findsNothing);
  });

  testWidgets('mostra um cartão por pendência, com o total no título',
      (tester) async {
    await tester.pumpWidget(
      _harness(
        charges: [_overdue],
        bookingInvites: [_bookingInvite],
        received: [_partnerInvite],
      ),
    );
    await tester.pump();

    expect(find.text('Pra resolver'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('1 cobrança vencida'), findsOneWidget);
    expect(find.text('Pagar'), findsOneWidget);
    expect(find.text('Pedro te chamou para jogar'), findsOneWidget);
    expect(find.text('Ana te chamou pra dupla'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a faixa desliza para o lado', (tester) async {
    await tester.pumpWidget(
      _harness(
        charges: [_overdue],
        bookingInvites: [_bookingInvite],
        received: [_partnerInvite],
      ),
    );
    await tester.pump();

    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.scrollDirection, Axis.horizontal);
  });

  testWidgets('o convite para jogar abre o convite', (tester) async {
    await tester.pumpWidget(_harness(bookingInvites: [_bookingInvite]));
    await tester.pump();

    await tester.tap(find.byKey(const Key('home-pending-booking-inv-1')));
    await tester.pumpAndSettle();

    expect(find.text('CONVITE JOGO inv-1'), findsOneWidget);
  });

  testWidgets('o convite de dupla abre o convite recebido', (tester) async {
    await tester.pumpWidget(_harness(received: [_partnerInvite]));
    await tester.pump();

    await tester.tap(find.byKey(const Key('home-pending-partner-in-pi-1')));
    await tester.pumpAndSettle();

    expect(find.text('CONVITE DUPLA pi-1'), findsOneWidget);
  });

  testWidgets('a avaliação abre o formulário do torneio', (tester) async {
    await tester.pumpWidget(
      _harness(
        reviews: [
          TournamentReviewInvite(
            tournamentId: 't9',
            tournamentName: 'Qualify seed',
            closesAt: _now.add(const Duration(days: 5)),
            status: TournamentReviewInviteStatus.pending,
          ),
        ],
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('home-pending-review-t9')));
    await tester.pumpAndSettle();

    expect(find.text('AVALIAR t9'), findsOneWidget);
  });
}
