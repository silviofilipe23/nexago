import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/deep_link/deep_link_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/organizer_match_navigation.dart';
import 'package:nexago_app/features/tournaments/data/followed_matches_repository.dart';
import 'package:nexago_app/features/tournaments/domain/followed_match.dart';
import 'package:nexago_app/features/tournaments/domain/followed_matches_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/follow_match_button.dart';

/// O botão com visual próprio (`builder`) tem que manter as regras do botão:
/// login, aviso de falha e um toque por vez.

const _match = TournamentMatch(
  id: 'm1',
  tournamentId: 't1',
  categoryId: 'c1',
  round: 1,
  matchType: 'Group',
  poolId: 'A',
  teamAId: 'a',
  teamBId: 'b',
  status: 'Scheduled',
  resultA: '',
  resultB: '',
  isGroupMatch: true,
  matchNumber: 1,
);

class _Follows implements FollowedMatchesRepository {
  _Follows(this.onFollow);

  final Future<void> Function() onFollow;
  int writes = 0;

  @override
  Stream<List<FollowedMatch>> watch(String uid) => Stream.value(const []);

  @override
  Future<void> follow({required String uid, required TournamentMatch match}) {
    writes++;
    return onFollow();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Follows follows, {
  bool signedIn = true,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: FollowMatchButton(
            match: _match,
            builder: (context, {required following, required onToggle}) =>
                GestureDetector(onTap: onToggle, child: const Text('sino')),
          ),
        ),
      ),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const Text('login')),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith(
        (ref) => Stream.value(signedIn ? MockUser(uid: 'u1') : null),
      ),
      followedMatchesRepositoryProvider.overrideWithValue(follows),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump();
  return container;
}

void main() {
  testWidgets('falha ao seguir avisa e libera um novo toque', (tester) async {
    final follows = _Follows(() => Future.error(Exception('sem rede')));
    await _pump(tester, follows);
    await tester.tap(find.text('sino'));
    await tester.pump();
    expect(find.text('Não deu pra atualizar. Tente de novo.'), findsOneWidget);
    await tester.tap(find.text('sino'));
    await tester.pump();
    expect(follows.writes, 2);
  });

  testWidgets('sem sessão vai ao login e guarda a partida para a volta', (
    tester,
  ) async {
    final follows = _Follows(() async {});
    final container = await _pump(tester, follows, signedIn: false);
    await tester.tap(find.text('sino'));
    await tester.pumpAndSettle();
    expect(find.text('login'), findsOneWidget);
    expect(follows.writes, 0);
    expect(
      container.read(pendingDeepLinkPathProvider),
      publicMatchLivePath('t1', 'm1'),
    );
  });

  testWidgets('toque duplo grava uma vez só', (tester) async {
    final done = Completer<void>();
    final follows = _Follows(() => done.future);
    await _pump(tester, follows);
    await tester.tap(find.text('sino'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('sino'));
    await tester.pump();
    expect(follows.writes, 1);

    done.complete();
    await tester.pump();
    await tester.tap(find.text('sino'));
    await tester.pump();
    expect(follows.writes, 2);
  });
}
