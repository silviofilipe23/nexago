import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/presentation/club_session_detail_page.dart';

const _sessionId = 's1';

ArenaClubSession _sessao() {
  return const ArenaClubSession(
    id: _sessionId,
    clubId: 'c1',
    arenaId: 'a1',
    arenaName: 'Arena Sol',
    clubName: 'Clubinho da Manhã',
    date: '2026-10-12',
    startTime: '08:00',
    endTime: '10:00',
    courtIds: ['q1'],
    courtNames: ['Quadra 1'],
    capacity: 12,
    priceReais: 5,
    cancelWindowHours: 12,
    allowOnsitePayment: false,
    confirmedCount: 2,
    pendingCount: 0,
    status: 'scheduled',
    source: 'manual',
  );
}

/// Abre a sessão como o toque no push abre: `go` direto na rota, sem nenhuma
/// tela embaixo na pilha.
Future<void> _abrirComoPush(
  WidgetTester tester, {
  required ArenaClubSession? session,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/clubinho/$_sessionId',
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (_, __) => const Scaffold(body: Text('HOME')),
      ),
      GoRoute(
        path: AppRoutes.clubSession,
        builder: (_, state) => ClubSessionDetailPage(
          sessionId: state.pathParameters['sessionId'] ?? '',
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith((ref) => Stream<User?>.value(null)),
        clubSessionProvider(_sessionId)
            .overrideWith((ref) => Stream.value(session)),
        clubSessionParticipantsProvider(_sessionId)
            .overrideWith((ref) => Stream.value(const <ClubParticipant>[])),
        myClubParticipantProvider(_sessionId)
            .overrideWith((ref) => Stream<ClubParticipant?>.value(null)),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('voltar da sessão aberta pelo push leva à home', (tester) async {
    await _abrirComoPush(tester, session: _sessao());
    expect(find.text('Clubinho da Manhã'), findsWidgets);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('voltar de sessão não encontrada, aberta pelo push, leva à home',
      (tester) async {
    await _abrirComoPush(tester, session: null);
    expect(find.text('Sessão não encontrada'), findsOneWidget);

    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
  });
}
