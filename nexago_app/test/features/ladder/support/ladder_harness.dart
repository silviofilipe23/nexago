import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/ladder/application/ladder_providers.dart';
import 'package:nexago_app/features/ladder/domain/ladder.dart';
import 'package:nexago_app/features/ladder/domain/ladder_group.dart';
import 'package:nexago_app/features/ladder/domain/ladder_repository.dart';

import 'ladder_fixtures.dart';

/// Repositório em memória: cada stream emite o valor atual uma vez.
class FakeLadderRepository implements LadderRepository {
  FakeLadderRepository({
    this.ladders = const [],
    this.entries = const {},
    this.groups = const [],
    this.rounds = const {},
  });

  final List<Ladder> ladders;

  /// ladderId → entradas do ranking.
  final Map<String, List<LadderEntry>> entries;
  final List<LadderGroup> groups;

  /// round → `startDate`.
  final Map<int, String> rounds;

  @override
  Stream<List<Ladder>> watchActiveLadders() => Stream.value(ladders);

  @override
  Stream<Ladder?> watchLadder(String ladderId) =>
      Stream.value(ladders.where((l) => l.id == ladderId).firstOrNull);

  @override
  Stream<LadderEntry?> watchEntry({
    required String ladderId,
    required String uid,
  }) =>
      Stream.value(
        (entries[ladderId] ?? const []).where((e) => e.id == uid).firstOrNull,
      );

  @override
  Stream<List<LadderEntry>> watchDivisionEntries({
    required String ladderId,
    required String divisionId,
  }) =>
      Stream.value([
        for (final e in entries[ladderId] ?? const <LadderEntry>[])
          if (e.divisionId == divisionId) e,
      ]);

  @override
  Stream<List<LadderGroup>> watchRoundGroups({
    required String ladderId,
    required int round,
  }) =>
      Stream.value([
        for (final g in groups)
          if (g.round == round) g,
      ]);

  @override
  Stream<List<LadderGroup>> watchAthleteGroups({
    required String ladderId,
    required String uid,
  }) =>
      Stream.value([
        for (final g in groups)
          if (g.includes(uid)) g,
      ]);

  @override
  Stream<LadderGroup?> watchGroup({
    required String ladderId,
    required String groupId,
  }) =>
      Stream.value(groups.where((g) => g.id == groupId).firstOrNull);

  @override
  Stream<LadderRound?> watchRound({
    required String ladderId,
    required int round,
  }) {
    final start = rounds[round];
    return Stream.value(
      start == null
          ? null
          : LadderRound.fromMap('$round', {
              'round': round,
              'startDate': start,
              'status': 'open',
            }),
    );
  }
}

/// Serviço que grava as chamadas; [error] faz todas falharem.
class FakeLadderService implements LadderService {
  final List<(String, Map<String, Object?>)> calls = [];
  Exception? error;
  List<LadderContact> contacts = const [];

  Future<void> _record(String action, Map<String, Object?> args) async {
    calls.add((action, args));
    if (error != null) throw error!;
  }

  @override
  Future<void> join({
    required String ladderId,
    required String divisionId,
  }) =>
      _record('join', {'ladderId': ladderId, 'divisionId': divisionId});

  @override
  Future<void> proposeDate({
    required String ladderId,
    required String groupId,
    required DateTime startsAt,
    required String place,
  }) =>
      _record('proposeDate', {'startsAt': startsAt, 'place': place});

  @override
  Future<void> answerProposal({
    required String ladderId,
    required String groupId,
    required String proposalId,
    required LadderAnswer answer,
  }) =>
      _record('answerProposal', {'proposalId': proposalId, 'answer': answer});

  @override
  Future<void> fixDate({
    required String ladderId,
    required String groupId,
    required String proposalId,
  }) =>
      _record('fixDate', {'proposalId': proposalId});

  @override
  Future<void> reportResult({
    required String ladderId,
    required String groupId,
    required List<Map<String, Object?>> games,
  }) =>
      _record('reportResult', {'games': games});

  @override
  Future<void> contestResult({
    required String ladderId,
    required String groupId,
    required String reason,
  }) =>
      _record('contestResult', {'reason': reason});

  @override
  Future<void> reportTiebreak({
    required String ladderId,
    required String groupId,
    required List<String> order,
  }) =>
      _record('reportTiebreak', {'order': order});

  @override
  Future<List<LadderContact>> groupContacts({
    required String ladderId,
    required String groupId,
  }) async {
    await _record('groupContacts', const {});
    return contacts;
  }
}

/// Monta [page] num GoRouter com os destinos como marcadores
/// ("ROTA:<nome>") e as dependências do ranking trocadas por fakes.
Future<void> pumpLadderScreen(
  WidgetTester tester, {
  required Widget page,
  required FakeLadderRepository repository,
  FakeLadderService? service,
  DateTime? now,
  String uid = testUid,
  List<String>? openedLinks,
}) async {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  Widget marker(String name) => Scaffold(body: Text('ROTA:$name'));
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => page),
      GoRoute(
        path: '/escadas',
        name: AppRouteNames.ladders,
        builder: (_, _) => marker('escadas'),
      ),
      GoRoute(
        path: '/escada/:ladderId',
        name: AppRouteNames.ladderDetail,
        builder: (_, state) =>
            marker('escada:${state.pathParameters['ladderId']}'),
      ),
      GoRoute(
        path: '/escada/:ladderId/grupo/:groupId',
        name: AppRouteNames.ladderGroup,
        builder: (_, state) => marker(
          'grupo:${state.pathParameters['ladderId']}/'
          '${state.pathParameters['groupId']}',
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ladderRepositoryProvider.overrideWithValue(repository),
        ladderServiceProvider.overrideWithValue(service ?? FakeLadderService()),
        ladderUidProvider.overrideWith((ref) => uid),
        ladderClockProvider.overrideWithValue(() => now ?? sp(2, 2, 10)),
        ladderLinkOpenerProvider.overrideWithValue((url) async {
          openedLinks?.add(url);
          return true;
        }),
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

/// Entradas da divisão "m" do ranking de teste.
List<LadderEntry> testEntries() => [
      for (final (uid, name, cat, pos) in [
        ('u1', 'Ana Souza', 'A', 9),
        ('u2', 'Bia Lima', 'A', 10),
        ('u3', 'Cris Melo', 'B', 11),
        ('u4', 'Duda Reis', 'C', 12),
        ('u5', 'Eva Nunes', 'C', 13),
      ])
        LadderEntry.fromMap(
          uid,
          entryMap(uid: uid, name: name, category: cat, position: pos),
        ),
    ];
