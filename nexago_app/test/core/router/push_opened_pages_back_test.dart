import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arena/domain/arena_schedule_providers.dart';
import 'package:nexago_app/features/arena/presentation/plan/arena_plan_page.dart';
import 'package:nexago_app/features/arenas/domain/arena_detail_providers.dart';
import 'package:nexago_app/features/arenas/domain/arenas_providers.dart';
import 'package:nexago_app/features/arenas/domain/booking_providers.dart';
import 'package:nexago_app/features/arenas/domain/booking_split_providers.dart';
import 'package:nexago_app/features/arenas/presentation/arena_detail_page.dart';
import 'package:nexago_app/features/arenas/presentation/booking_share_payment_page.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete/domain/profile_completion_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_complete_profile_page.dart';
import 'package:nexago_app/features/athlete/presentation/booking_details_by_id_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/booking_details/booking_details_app_bar.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/double_elimination_bracket_page.dart';
import 'package:nexago_app/features/tournaments/presentation/public_match_live_page.dart';

/// Telas que o toque no push abre com `go`, sozinhas na pilha. Cada caso
/// confere os dois lados: aberta pelo push, o voltar leva à home; aberta por
/// dentro do app (empilhada), o voltar devolve à tela anterior.
const _home = 'HOME';
const _before = 'ANTES';

class _Case {
  const _Case({
    required this.name,
    required this.location,
    required this.page,
    required this.back,
    this.overrides = const [],
  });

  final String name;
  final String location;
  final Widget page;
  final Finder back;
  final List<Override> overrides;
}

Future<void> _open(
  WidgetTester tester,
  _Case c, {
  required bool fromInsideApp,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: fromInsideApp ? '/antes' : c.location,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text(_home)),
      ),
      GoRoute(
        path: '/antes',
        builder: (context, __) => Scaffold(
          body: TextButton(
            onPressed: () => context.push(c.location),
            child: const Text(_before),
          ),
        ),
      ),
      GoRoute(path: c.location, builder: (_, __) => c.page),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: c.overrides,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pump();
  if (fromInsideApp) {
    await tester.tap(find.text(_before));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Stream que nunca emite: a tela fica em carregamento, sem tocar o Firebase.
Stream<T> _pending<T>() => StreamController<T>().stream;

final _cases = <_Case>[
  _Case(
    name: 'arena não encontrada',
    location: '/arena/a1',
    page: const ArenaDetailPage(arenaId: 'a1'),
    back: find.text('Voltar'),
    overrides: [
      arenaByIdProvider('a1').overrideWith((ref) => Stream.value(null)),
      arenaReputationProvider('a1').overrideWith((ref) => Stream.value(null)),
      arenaReviewsStreamProvider('a1')
          .overrideWith((ref) => Stream.value(const [])),
      arenaDetailTodayCourtsProvider('a1')
          .overrideWith((ref) => Future.any([])),
    ],
  ),
  _Case(
    name: 'chave de dupla eliminação',
    location: '/torneios/t1/chave/c1',
    page: const DoubleEliminationBracketPage(
      tournamentId: 't1',
      categoryId: 'c1',
    ),
    back: find.byTooltip('Voltar'),
    overrides: [
      tournamentDetailProvider('t1').overrideWith((ref) => _pending()),
    ],
  ),
  _Case(
    name: 'completar perfil',
    location: '/athlete/profile/complete',
    page: const AthleteCompleteProfilePage(),
    back: find.byTooltip('Voltar'),
    overrides: [
      profileCompletionStateProvider.overrideWith((ref) => null),
    ],
  ),
  _Case(
    name: 'plano da arena',
    location: '/arena/settings/plan',
    page: const ArenaPlanPage(),
    back: find.byIcon(Icons.arrow_back_rounded),
    overrides: [
      managedArenaIdProvider.overrideWithValue(const AsyncValue.loading()),
    ],
  ),
  _Case(
    name: 'detalhe da reserva (barra)',
    location: '/booking/b1/details',
    page: Scaffold(
      appBar: BookingDetailsAppBar(onShare: () {}, onCancel: () {}),
    ),
    back: find.byIcon(Icons.arrow_back_ios_new_rounded),
  ),
  _Case(
    name: 'reserva por id carregando',
    location: '/booking/b1/details',
    page: const BookingDetailsByIdPage(bookingId: 'b1'),
    back: find.byTooltip('Voltar'),
    overrides: [
      arenaBookingDocProvider('b1').overrideWith(
        (ref) => _pending<DocumentSnapshot<Map<String, dynamic>>?>(),
      ),
    ],
  ),
  _Case(
    name: 'parcela da reserva',
    location: '/reservas/b1/parcela/s1',
    page: const BookingSharePaymentPage(bookingId: 'b1', shareId: 's1'),
    back: find.byTooltip('Voltar'),
    overrides: [
      bookingPaymentShareProvider((bookingId: 'b1', shareId: 's1'))
          .overrideWith((ref) => _pending()),
      arenaBookingDocProvider('b1').overrideWith(
        (ref) => _pending<DocumentSnapshot<Map<String, dynamic>>?>(),
      ),
    ],
  ),
  _Case(
    name: 'partida ao vivo',
    location: '/torneios/t1/ao-vivo/m1',
    page: const PublicMatchLivePage(tournamentId: 't1', matchId: 'm1'),
    back: find.byTooltip('Voltar'),
    overrides: [
      organizerMatchCardsByIdProvider('t1').overrideWith((ref) => _pending()),
      tournamentDetailProvider('t1').overrideWith((ref) => _pending()),
    ],
  ),
];

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  for (final c in _cases) {
    group(c.name, () {
      testWidgets('aberta pelo push: voltar leva à home', (tester) async {
        await _open(tester, c, fromInsideApp: false);

        await tester.tap(c.back.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text(_home), findsOneWidget);
      });

      testWidgets('aberta por dentro do app: voltar devolve à tela anterior',
          (tester) async {
        await _open(tester, c, fromInsideApp: true);

        final back = c.back.evaluate().isNotEmpty
            ? c.back.first
            : find.byType(BackButton).first;
        await tester.tap(back);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text(_before), findsOneWidget);
        expect(find.text(_home), findsNothing);
      });
    });
  }
}
