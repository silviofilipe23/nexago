import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/deep_link/deep_link_providers.dart';
import 'package:nexago_app/core/notifications/notification_navigation.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/athlete_notifications_logic.dart';

/// Votação do destaque: `tournament_voting_result` (quem votou) e
/// `tournament_voting_winner` (cada vencedor) levam
/// `url: /torneios/{tid}/destaque/{cat}` e `webUrl: /votacao/{tid}/{cat}`
/// (`functions/src/tournament-voting-announce.ts`).
const _types = ['tournament_voting_result', 'tournament_voting_winner'];

Map<String, dynamic> _payload(String type) => {
      'type': type,
      'tournamentId': 't1',
      'categoryId': 'ini-m',
      'url': '/torneios/t1/destaque/ini-m',
      'webUrl': '/votacao/t1/ini-m',
    };

void main() {
  test('rota da votação', () {
    expect(
      AppRoutes.tournamentVoting,
      '/torneios/:tournamentId/destaque/:categoryId',
    );
    expect(AppRouteNames.tournamentVoting, 'tournamentVoting');
  });

  for (final type in _types) {
    group(type, () {
      test('o url abre o resultado da categoria', () {
        expect(
          resolveNotificationRoute(_payload(type)),
          '/torneios/t1/destaque/ini-m',
        );
      });

      test('sem url, monta pelo tournamentId e categoryId', () {
        expect(
          resolveNotificationRoute({
            'type': type,
            'tournamentId': 't1',
            'categoryId': 'ini-m',
            'webUrl': '/votacao/t1/ini-m',
          }),
          '/torneios/t1/destaque/ini-m',
        );
      });

      test('url que não é da votação: monta pelos ids', () {
        expect(
          resolveNotificationRoute({
            'type': type,
            'tournamentId': 't1',
            'categoryId': 'ini-m',
            'url': '/votacao/t1/ini-m',
          }),
          '/torneios/t1/destaque/ini-m',
        );
      });

      test('categoria com espaço (id legado) vai codificada', () {
        expect(
          resolveNotificationRoute({
            'type': type,
            'tournamentId': 't1',
            'categoryId': 'Iniciante Masc',
          }),
          '/torneios/t1/destaque/Iniciante%20Masc',
        );
      });

      test('sem categoria, abre o torneio; sem nada, não navega', () {
        expect(
          resolveNotificationRoute({'type': type, 'tournamentId': 't1'}),
          '/torneios/t1',
        );
        expect(resolveNotificationRoute({'type': type}), isNull);
      });

      test('cold start sem sessão: o destino é a votação, pendente de login',
          () {
        final destination = resolveNotificationTapDestination(
          data: _payload(type),
          hasSession: false,
        );
        expect(destination?.path, '/torneios/t1/destaque/ini-m');
        expect(destination?.requiresLogin, isTrue);
      });

      test('no inbox, a mesma rota', () {
        final n = AthleteInboxNotification(
          id: 'n1',
          title: 'Saiu o resultado',
          body: 'Destaque da categoria',
          type: type,
          data: const {'tournamentId': 't1', 'categoryId': 'ini-m'},
          read: false,
          dismissed: false,
          createdAt: DateTime(2026, 12, 21),
        );
        expect(
          notificationPresentation(n).routePath,
          '/torneios/t1/destaque/ini-m',
        );
      });
    });
  }

  test('tournament_voting_closed (gestão) segue o url do painel', () {
    expect(
      resolveNotificationRoute({
        'type': 'tournament_voting_closed',
        'tournamentId': 't1',
        'categoryId': 'ini-m',
        'url': '/painel/eventos/t1/destaque/ini-m',
      }),
      AppRoutes.organizerTournamentDetail.replaceAll(':tournamentId', 't1'),
    );
  });

  testWidgets(
    'cold start com sessão: o push do resultado abre a votação da categoria',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(
            (ref) => Stream<User?>.fromFuture(
              Future<User?>.delayed(
                const Duration(milliseconds: 120),
                () => MockUser(uid: 'atleta-1'),
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Mesma árvore do app: a votação é filha do detalhe do torneio.
      final router = GoRouter(
        initialLocation: AppRoutes.discover,
        routes: [
          GoRoute(
            path: AppRoutes.discover,
            builder: (_, _) => const Scaffold(body: Text('descobrir')),
          ),
          GoRoute(
            path: AppRoutes.authLoading,
            builder: (_, _) => const Scaffold(body: Text('abertura')),
          ),
          GoRoute(
            path: AppRoutes.tournamentDetail,
            builder: (_, _) => const Scaffold(body: Text('torneio')),
            routes: [
              GoRoute(
                path: 'destaque/:categoryId',
                name: AppRouteNames.tournamentVoting,
                builder: (_, state) => Scaffold(
                  body: Text(
                    'votacao:${state.pathParameters['tournamentId']}:'
                    '${state.pathParameters['categoryId']}',
                  ),
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      late WidgetRef ref;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, r, _) {
              ref = r;
              return MaterialApp.router(routerConfig: router);
            },
          ),
        ),
      );

      final navigation = navigateFromNotificationData(
        _payload('tournament_voting_result'),
        router,
        ref: ref,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await navigation;
      await tester.pumpAndSettle();

      // Toda abertura passa pela tela de carregamento; ao sair, ela leva ao
      // destino guardado.
      expect(find.text('abertura'), findsOneWidget);
      final pending = ref.read(pendingDeepLinkPathProvider);
      expect(pending, isNotNull);
      router.go(pending!);
      await tester.pumpAndSettle();

      expect(find.text('votacao:t1:ini-m'), findsOneWidget);
    },
  );
}
