import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_providers.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting_repository.dart';
import 'package:nexago_app/features/tournament_voting/domain/voting_share.dart';
import 'package:nexago_app/features/tournament_voting/presentation/share/voting_share_card.dart';
import 'package:nexago_app/features/tournament_voting/presentation/share/voting_share_card_page.dart';
import 'package:nexago_app/features/tournament_voting/presentation/tournament_voting_page.dart';
import 'package:nexago_app/features/tournament_voting/presentation/widgets/voting_page_parts.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/share/team_share_card_atoms.dart';

const _tid = 't1';
const _cat = 'ini-m';
const _shareButton = 'Compartilhar seu destaque';
const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

const _rafael = VotingLeader(uid: 'r', name: 'Rafael Moura', pct: 36);
const _caio = VotingLeader(uid: 'c', name: 'Caio Brandão', pct: 36);

const _single = VotingShareCardData(
  names: ['Rafael Moura'],
  awardLabel: 'Melhor jogador da competição',
  tournamentName: 'Copa Areia Dourada',
  categoryName: 'Iniciante Masculino',
  year: 2027,
);

const _shared = VotingShareCardData(
  names: ['Rafael Moura', 'Caio Brandão'],
  awardLabel: 'Melhor jogador da competição',
  tournamentName: 'Copa Areia Dourada',
  categoryName: 'Iniciante Masculino',
  year: 2027,
  sharedPrize: true,
);

VotingStandings _announced({
  List<VotingLeader> winners = const [_rafael],
  bool sharedPrize = false,
}) =>
    VotingStandings(
      tournamentId: _tid,
      categoryId: _cat,
      phase: VotingPhase.announced,
      awardLabel: 'Melhor jogador da competição',
      candidates: const [
        VotingCandidate(uid: 'r', name: 'Rafael Moura', teamId: 'A'),
        VotingCandidate(uid: 'c', name: 'Caio Brandão', teamId: 'B'),
        VotingCandidate(uid: 'x', name: 'Xavier Lima', teamId: 'C'),
      ],
      winners: winners,
      sharedPrize: sharedPrize,
      announcedAt: DateTime(2027, 3, 13),
    );

class _FakeRepository implements TournamentVotingRepository {
  _FakeRepository(this.standings);

  final VotingStandings? standings;

  @override
  Stream<VotingConfig?> watchConfig(String tournamentId) => Stream.value(
        const VotingConfig(enabled: true, awardName: 'Melhor jogador'),
      );

  @override
  Stream<Map<String, VotingStandings>> watchStandings(String tournamentId) =>
      Stream.value({if (standings != null) _cat: standings!});

  @override
  Stream<VotingBallot?> watchBallot({
    required String tournamentId,
    required String categoryId,
    required String uid,
  }) =>
      Stream.value(null);

  @override
  Future<List<VotingAward>> fetchAwards(String uid) async => const [];
}

Future<void> _pumpCard(
  WidgetTester tester,
  VotingShareCardData data,
  VotingShareFormat format,
) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Center(child: VotingShareCard(data: data, format: format)),
      ),
    ),
  );
  await tester.pump();
}

List<Override> _overrides(
  VotingStandings? standings,
  String viewer, {
  bool namesReady = true,
}) =>
    [
      tournamentVotingRepositoryProvider
          .overrideWithValue(_FakeRepository(standings)),
      votingUidProvider.overrideWith((ref) => viewer),
      votingCategoryNameProvider
          .overrideWith((ref, key) => 'Iniciante Masculino'),
      votingTournamentNameProvider
          .overrideWith((ref, id) => 'Copa Areia Dourada'),
      votingNamesReadyProvider.overrideWith((ref, id) => namesReady),
    ];

/// R1 (`/`) com a rota filha do card, como no app.
Future<void> _pumpResult(
  WidgetTester tester,
  VotingStandings standings,
  String viewer,
) async {
  tester.view.physicalSize = const Size(430, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            const TournamentVotingPage(tournamentId: _tid, categoryId: _cat),
      ),
      GoRoute(
        path: '/torneios/:tournamentId/destaque/:categoryId/card',
        name: AppRouteNames.tournamentVotingCard,
        builder: (_, state) => Text(
          'CARD:${state.pathParameters['tournamentId']}/'
          '${state.pathParameters['categoryId']}',
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: _overrides(standings, viewer),
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpPage(
  WidgetTester tester,
  VotingStandings? standings,
  String viewer, {
  bool namesReady = true,
}) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: _overrides(standings, viewer, namesReady: namesReady),
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const VotingShareCardPage(tournamentId: _tid, categoryId: _cat),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('VotingShareCard', () {
    testWidgets('Stories: 360×640 com nome, categoria, selo e marca', (
      tester,
    ) async {
      await _pumpCard(tester, _single, VotingShareFormat.story);

      expect(
        tester.getSize(find.byKey(VotingShareCard.cardKey)),
        const Size(360, 640),
      );
      expect(find.text('COPA AREIA DOURADA · 2027'), findsOneWidget);
      expect(find.text('MELHOR JOGADOR DA COMPETIÇÃO'), findsOneWidget);
      expect(find.text('Rafael Moura'), findsOneWidget);
      expect(find.text('Iniciante Masculino'), findsOneWidget);
      expect(find.text('Eleito por votação'), findsOneWidget);
      expect(find.text('Prêmio dividido'), findsNothing);
      expect(find.byType(TeamShareWordmark), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Feed: 360×450 com os mesmos textos', (tester) async {
      await _pumpCard(tester, _single, VotingShareFormat.feed);

      expect(
        tester.getSize(find.byKey(VotingShareCard.cardKey)),
        const Size(360, 450),
      );
      expect(find.text('Rafael Moura'), findsOneWidget);
      expect(find.text('Iniciante Masculino'), findsOneWidget);
      expect(find.text('Eleito por votação'), findsOneWidget);
      expect(find.byType(TeamShareWordmark), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('prêmio dividido: todos os nomes e o selo', (tester) async {
      for (final format in VotingShareFormat.values) {
        await _pumpCard(tester, _shared, format);
        expect(find.text('Rafael Moura e Caio Brandão'), findsOneWidget);
        expect(find.text('Prêmio dividido'), findsOneWidget);
        expect(find.text('Eleito por votação'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('nome comprido não estoura o card', (tester) async {
      const long = VotingShareCardData(
        names: [
          'Maria Eduarda Albuquerque Cavalcanti',
          'Ana Beatriz Fontes de Vasconcelos',
          'Cristina Pereira Lima Andrade',
        ],
        awardLabel: 'Melhor jogadora da competição',
        tournamentName: 'Circuito Estadual de Vôlei de Praia de Goiás',
        categoryName: 'Open Feminino · Grupo Especial',
        year: 2027,
        sharedPrize: true,
      );
      for (final format in VotingShareFormat.values) {
        await _pumpCard(tester, long, format);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('R1 · botão do card', () {
    testWidgets('vencedor vê o botão e abre o card', (tester) async {
      await _pumpResult(tester, _announced(), 'r');

      expect(find.text(_shareButton), findsOneWidget);
      await tester.ensureVisible(find.text(_shareButton));
      await tester.tap(find.text(_shareButton));
      await tester.pumpAndSettle();
      expect(find.text('CARD:t1/ini-m'), findsOneWidget);
    });

    testWidgets('quem não venceu não vê o botão', (tester) async {
      await _pumpResult(tester, _announced(), 'x');
      expect(find.text(_shareButton), findsNothing);
      expect(find.text('Ver o perfil de Rafael'), findsOneWidget);
    });

    testWidgets('prêmio dividido: cada vencedor vê o botão', (tester) async {
      await _pumpResult(
        tester,
        _announced(winners: const [_rafael, _caio], sharedPrize: true),
        'c',
      );
      expect(find.text(_shareButton), findsOneWidget);
    });

    testWidgets('ninguém votou: sem vencedor, sem botão', (tester) async {
      await _pumpResult(tester, _announced(winners: const []), 'r');
      expect(find.text('Ninguém votou nesta categoria'), findsOneWidget);
      expect(find.text(_shareButton), findsNothing);
    });
  });

  group('R3 · página do card', () {
    testWidgets('vencedor: prévia, Stories/Feed, Compartilhar e Salvar', (
      tester,
    ) async {
      await _pumpPage(tester, _announced(), 'r');

      expect(find.text('COMPARTILHAR'), findsOneWidget);
      expect(find.text('Seu destaque'), findsOneWidget);
      expect(find.text('Rafael Moura'), findsOneWidget);
      expect(find.text('COPA AREIA DOURADA · 2027'), findsOneWidget);
      expect(find.text('Compartilhar'), findsOneWidget);
      expect(find.text('Salvar imagem'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(VotingShareCard.cardKey)),
        const Size(360, 640),
      );

      await tester.tap(find.text('Feed'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(VotingShareCard.cardKey)),
        const Size(360, 450),
      );

      await tester.tap(find.text('Stories'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(VotingShareCard.cardKey)),
        const Size(360, 640),
      );
    });

    testWidgets('prêmio dividido: todos os nomes e o selo', (tester) async {
      await _pumpPage(
        tester,
        _announced(winners: const [_rafael, _caio], sharedPrize: true),
        'r',
      );
      expect(find.text('Rafael Moura e Caio Brandão'), findsOneWidget);
      expect(find.text('Prêmio dividido'), findsOneWidget);
    });

    testWidgets('Compartilhar gera o PNG e abre a folha nativa', (
      tester,
    ) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _shareChannel,
        (call) async {
          calls.add(call);
          return 'dev.fluttercommunity.plus/share/unavailable';
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(_shareChannel, null),
      );
      await _pumpPage(tester, _announced(), 'r');

      await tester.runAsync(() async {
        await tester.tap(find.text('Compartilhar'));
        for (var i = 0; i < 50 && calls.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      expect(calls, isNotEmpty);
      expect(calls.single.method, 'shareFiles');
    });

    testWidgets('nomes do torneio ainda carregando: botões desligados', (
      tester,
    ) async {
      await _pumpPage(tester, _announced(), 'r', namesReady: false);
      final share = tester.widget<VotingPrimaryButton>(
        find.widgetWithText(VotingPrimaryButton, 'Compartilhar'),
      );
      final save = tester.widget<VotingGhostButton>(
        find.widgetWithText(VotingGhostButton, 'Salvar imagem'),
      );
      expect(share.onPressed, isNull);
      expect(save.onPressed, isNull);
    });

    testWidgets('falha ao compartilhar: aviso amigável, nunca o erro cru', (
      tester,
    ) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _shareChannel,
        (call) async => throw PlatformException(code: 'boom', message: 'RAW'),
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(_shareChannel, null),
      );
      await _pumpPage(tester, _announced(), 'r');

      await tester.runAsync(() async {
        await tester.tap(find.text('Compartilhar'));
        for (var i = 0; i < 50; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
          if (find.byType(SnackBar).evaluate().isNotEmpty) break;
        }
      });
      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('Não foi possível compartilhar a imagem'),
        findsOneWidget,
      );
      expect(find.textContaining('RAW'), findsNothing);
    });

    testWidgets('quem não venceu não tem card', (tester) async {
      await _pumpPage(tester, _announced(), 'x');
      expect(find.byKey(VotingShareCard.cardKey), findsNothing);
      expect(find.text('Card indisponível'), findsOneWidget);
      expect(find.text('Salvar imagem'), findsNothing);
    });
  });
}
