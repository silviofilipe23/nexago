import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/ladder/application/ladder_providers.dart';
import 'package:nexago_app/features/ladder/presentation/ladder_page.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/league_season_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_skeleton.dart';

import 'league_detail_page_support.dart';
import 'league_season_logic_fixtures.dart';

final _view = seasonView();
final _ready = AsyncData<LeagueSeasonView?>(_view);

void main() {
  setUpAll(prepareLeagueTests);

  group('estados', () {
    testWidgets('carregando mostra o esqueleto', (tester) async {
      await pumpLeaguePage(tester);

      expect(find.byType(SeasonSkeleton), findsOneWidget);
      expect(find.byType(LeagueSeasonBody), findsNothing);
    });

    testWidgets('erro fala português e tenta de novo nas três leituras', (
      tester,
    ) async {
      final reads = <String>[];
      Stream<T> fail<T>(String source) {
        reads.add(source);
        return Stream.error(Exception('[cloud_firestore/internal] $source'));
      }

      await pumpLeaguePage(
        tester,
        sources: [
          leagueDetailProvider.overrideWith(
            (ref, id) => fail<DiscoveryLeague?>('liga'),
          ),
          discoveryTournamentsProvider.overrideWith(
            (ref) => fail<List<DiscoveryTournament>>('torneios'),
          ),
          leagueTeamRankingsProvider.overrideWith(
            (ref, id) => fail<List<LeagueTeamRankingEntry>>('ranking'),
          ),
        ],
      );

      expect(
        find.textContaining('Não foi possível carregar a liga'),
        findsOneWidget,
      );
      expect(find.textContaining('cloud_firestore'), findsNothing);
      expect(reads, unorderedEquals(['liga', 'torneios', 'ranking']));

      reads.clear();
      await tapOn(tester, find.text('Tentar de novo'));
      expect(reads, unorderedEquals(['liga', 'torneios', 'ranking']));
      expect(find.text('Tentar de novo'), findsOneWidget);
    });

    testWidgets('liga que não existe diz isso e volta', (tester) async {
      await pumpLeaguePage(tester, view: const AsyncData(null));

      expect(find.text('Liga não encontrada'), findsOneWidget);
      await tapOn(tester, find.text('Voltar'));
      expect(find.text('origem'), findsOneWidget);
    });

    testWidgets('liga em escada abre o ranking em escada', (tester) async {
      const league = DiscoveryLeague(
        id: 'l',
        name: 'Escada Areia Viva',
        stages: [],
        ladderId: 'escada-1',
      );
      await pumpLeaguePage(
        tester,
        sources: [
          leagueDetailProvider.overrideWith((ref, id) => Stream.value(league)),
          ladderProvider.overrideWith((ref, id) => Stream.value(null)),
        ],
      );

      expect(
        tester.widget<LadderPage>(find.byType(LadderPage)).ladderId,
        'escada-1',
      );
      expect(find.byType(LeagueSeasonBody), findsNothing);
    });
  });

  group('recarga', () {
    testWidgets('com o valor anterior, não desmonta nem perde a página', (
      tester,
    ) async {
      final reload = StateProvider((ref) => 0);
      final answers = StreamController<LeagueSeasonView?>.broadcast();
      addTearDown(answers.close);
      final stream = StreamProvider<LeagueSeasonView?>((ref) {
        final isFirst = ref.watch(reload) == 0;
        return isFirst ? Stream.value(_view) : answers.stream;
      });
      final container = await pumpLeaguePage(
        tester,
        sources: [
          leagueSeasonViewProvider.overrideWith((ref, id) => ref.watch(stream)),
          leagueDetailProvider.overrideWith(
            (ref, id) => Stream.value(leagueOf()),
          ),
        ],
      );
      await tapOn(tester, railStop(_view, 2));
      final body = tester.state(find.byType(LeagueSeasonBody));

      container.read(reload.notifier).state++;
      await settle(tester);
      expect(container.read(stream), isA<AsyncLoading<LeagueSeasonView?>>());
      expect(tester.state(find.byType(LeagueSeasonBody)), same(body));
      expect(railIndex(tester), 2);

      answers.add(visitorView());
      await settle(tester);
      expect(tester.state(find.byType(LeagueSeasonBody)), same(body));
      expect(railIndex(tester), 2);
      expect(find.text('Open Pé na Areia').hitTestable(), findsOneWidget);
    });

    testWidgets('reconstruir sem usuário logado não lança', (tester) async {
      final container = await pumpLeaguePage(tester, view: _ready);
      for (final next in [visitorView(), seasonView()]) {
        container.read(seasonSource.notifier).state = AsyncData(next);
        await settle(tester);
      }

      expect(tester.takeException(), isNull);
      expect(find.byType(LeagueSeasonBody), findsOneWidget);
    });
  });

  group('barra do alto', () {
    testWidgets('empilhada, voltar desempilha', (tester) async {
      await pumpLeaguePage(tester, view: _ready);
      await tapOn(tester, find.bySemanticsLabel('Voltar'));
      expect(find.text('origem'), findsOneWidget);
    });

    testWidgets('aberta por link, voltar cai na vitrine', (tester) async {
      await pumpLeaguePage(tester, view: _ready, pushed: false);
      await tapOn(tester, find.bySemanticsLabel('Voltar'));
      expect(find.text('vitrine'), findsOneWidget);
    });

    testWidgets('compartilhar manda o texto da visão', (tester) async {
      final shared = captureShares(tester);
      await pumpLeaguePage(tester, view: _ready);
      await tapOn(tester, find.bySemanticsLabel('Compartilhar a liga'));

      expect(shared, hasLength(1));
      expect(shared.single, startsWith(_view.shareText));
    });
  });

  group('ação da etapa', () {
    Future<void> tapAction(
      WidgetTester tester,
      LeagueStageActionKind kind, {
      TournamentAccessState access = accessGranted,
    }) async {
      final offer = LeagueStageOfferView(
        action: LeagueStageAction(
          kind: kind,
          label: 'Ação da etapa',
          categoryId: fiCategoryId,
        ),
      );
      await pumpLeaguePage(tester, view: _ready, offer: offer, access: access);
      await tapOn(tester, find.text('Ação da etapa'));
    }

    for (final kind in [
      LeagueStageActionKind.register,
      LeagueStageActionKind.waitlist,
      LeagueStageActionKind.continueRegistration,
    ]) {
      testWidgets('${kind.name} abre a inscrição na categoria', (tester) async {
        await tapAction(tester, kind);
        _expectAt(
          AppRouteNames.tournamentRegistration,
          '${_pathOf(AppRoutes.tournamentRegistration)}?categoryId=fi',
        );
      });

      testWidgets('${kind.name} sem cadastro inicial vai para o começo dele', (
        tester,
      ) async {
        await tapAction(tester, kind, access: TournamentAccessState.locked);
        _expectAt(
          AppRouteNames.athleteOnboardingWelcome,
          AppRoutes.athleteOnboardingWelcome,
        );
      });

      testWidgets('${kind.name} com perfil incompleto vai completar', (
        tester,
      ) async {
        await tapAction(
          tester,
          kind,
          access: const TournamentAccessState(
            canAccess: false,
            onboardingCompleted: true,
            isProfileComplete: false,
            blockMessage: 'Complete seu perfil para competir.',
          ),
        );
        _expectAt(
          AppRouteNames.athleteCompleteProfile,
          AppRoutes.athleteCompleteProfile,
        );
        expect(find.text('Complete seu perfil para competir.'), findsOneWidget);
      });
    }

    testWidgets('ver minha inscrição não passa pela barreira', (tester) async {
      await tapAction(
        tester,
        LeagueStageActionKind.viewRegistration,
        access: TournamentAccessState.locked,
      );
      _expectAt(
        AppRouteNames.tournamentMyRegistration,
        _pathOf(AppRoutes.tournamentMyRegistration),
      );
    });

    testWidgets('ver a etapa abre o torneio', (tester) async {
      await tapAction(tester, LeagueStageActionKind.openTournament);
      _expectAt(AppRouteNames.tournamentDetail, '/torneios/t6');
    });
  });

  group('etapa encerrada', () {
    Future<void> openStage3(WidgetTester tester) async {
      await pumpLeaguePage(tester, view: _ready);
      await tapOn(tester, railStop(_view, 2));
    }

    testWidgets('"Ver pódio" abre o pódio do torneio', (tester) async {
      await openStage3(tester);
      await tapOn(tester, find.text('Ver pódio').hitTestable());
      _expectAt(
        AppRouteNames.tournamentPodium,
        _pathOf(AppRoutes.tournamentPodium, tournamentId: 't3'),
      );
    });

    testWidgets('"Abrir torneio" abre o detalhe', (tester) async {
      await openStage3(tester);
      await tapOn(tester, find.text('Abrir torneio').hitTestable());
      _expectAt(AppRouteNames.tournamentDetail, '/torneios/t3');
    });

    testWidgets('degrau do pódio abre a dupla', (tester) async {
      await openStage3(tester);
      final page = _view.pages[2] as LeagueStageFinishedPage;
      final champion = page.podium.firstWhere((step) => step.place == 1);
      await tapOn(tester, find.bySemanticsLabel(champion.semanticLabel));
      _expectAt(AppRouteNames.teamProfile, '/competir/duplas/$marinaTeamId');
    });
  });

  group('ranking e regras', () {
    testWidgets('"Perfil da dupla" abre a dupla da linha', (tester) async {
      await pumpLeaguePage(tester, view: _ready);
      await openRanking(tester, _view);
      await tapOn(tester, find.text('Marina Prado').hitTestable());
      await tapOn(tester, find.text('Perfil da dupla'));
      _expectAt(AppRouteNames.teamProfile, '/competir/duplas/$marinaTeamId');
    });

    testWidgets('no modo Atletas, abre o perfil do atleta', (tester) async {
      await pumpLeaguePage(tester, view: _ready);
      await openRanking(tester, _view);
      await tapOn(tester, find.text('Atletas'));
      final row = _view.categoryById(fiCategoryId)!.athletes.rows.first;
      await tapOn(tester, find.text(row.nameLines.first).hitTestable());
      await tapOn(tester, find.text(row.profileLabel));
      _expectAt(
        AppRouteNames.athleteProfile,
        '${AppRoutes.athleteProfile}?userId=${row.id}',
      );
    });

    testWidgets('organizador na folha de regras abre o perfil dele', (
      tester,
    ) async {
      await pumpLeaguePage(tester, view: _ready);
      await tapOn(tester, find.bySemanticsLabel('Como pontua e regulamento'));
      final organizer = find.text('Areia Viva Eventos');
      await tester.ensureVisible(organizer);
      await tapOn(tester, organizer);
      _expectAt(
        AppRouteNames.organizerPublicProfile,
        '/competir/organizadores/org-1',
      );
    });
  });
}

String _pathOf(String route, {String tournamentId = 't6'}) =>
    route.replaceFirst(':tournamentId', tournamentId);

void _expectAt(String name, String uri) =>
    expect(find.text('$name $uri').hitTestable(), findsOneWidget);
