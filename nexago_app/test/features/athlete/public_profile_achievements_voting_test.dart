import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_podiums.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_achievements_tab.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_providers.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';

const _podiums = [
  AthletePodium(
    tournamentId: 't2',
    tournamentName: 'Circuito de Inverno',
    place: 1,
    year: 2026,
  ),
  AthletePodium(
    tournamentId: 't1',
    tournamentName: 'Copa Areia Dourada',
    place: 2,
    year: 2027,
  ),
];

VotingAward _award({
  String id = 'a1',
  String tournamentName = 'Copa Areia Dourada',
  bool sharedPrize = false,
  int? year = 2027,
}) =>
    VotingAward(
      id: id,
      uid: 'u1',
      tournamentId: 't1',
      tournamentName: tournamentName,
      categoryId: 'ini-m',
      categoryName: 'Iniciante Masculino',
      awardLabel: 'Melhor jogador da competição',
      sharedPrize: sharedPrize,
      year: year,
    );

const _empty = 'Ainda sem pódios em torneios.';
const _elected = 'Eleito por votação';

Future<void> _pump(
  WidgetTester tester, {
  List<AthletePodium> podiums = _podiums,
  Future<List<VotingAward>> Function()? awards,
}) async {
  tester.view.physicalSize = const Size(402, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        athletePodiumsProvider.overrideWith((ref, id) async => podiums),
        athleteVotingAwardsProvider.overrideWith(
          (ref, id) => awards == null ? Future.value(const []) : awards(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: PublicProfileAchievementsTab(userId: 'u1'),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Distância entre o resumo e o primeiro pódio.
double _gapToFirstPodium(WidgetTester tester) {
  final summary = find.byKey(PublicProfileAchievementsTab.summaryKey);
  final firstTile = find.ancestor(
    of: find.text('Circuito de Inverno'),
    matching: find.byType(Material),
  );
  return tester.getTopLeft(firstTile.first).dy -
      tester.getBottomLeft(summary).dy;
}

void main() {
  testWidgets('sem prêmio: nenhum card de destaque e nenhum espaço a mais', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text(_elected), findsNothing);
    expect(find.text('DESTAQUE'), findsNothing);
    expect(find.byIcon(Icons.emoji_events_rounded), findsNWidgets(3));
    expect(find.text('CAMPEÃO'), findsOneWidget);
    expect(find.text('VICE'), findsOneWidget);
    expect(find.text('3º LUGAR'), findsOneWidget);
    expect(_gapToFirstPodium(tester), AppSpacing.xl);
  });

  testWidgets('prêmios com erro ou carregando não mexem nos pódios', (
    tester,
  ) async {
    await _pump(tester, awards: () => Future.error(StateError('rules')));
    expect(find.text(_elected), findsNothing);
    expect(find.text('Circuito de Inverno'), findsOneWidget);
    expect(_gapToFirstPodium(tester), AppSpacing.xl);

    await _pump(tester, awards: () => Future.delayed(const Duration(days: 1)));
    expect(find.text(_elected), findsNothing);
    expect(find.text('Circuito de Inverno'), findsOneWidget);
    expect(_gapToFirstPodium(tester), AppSpacing.xl);
  });

  testWidgets('1 prêmio: título, torneio · categoria · ano, eleito e contador',
      (tester) async {
    await _pump(tester, awards: () async => [_award()]);

    expect(find.text('Melhor jogador da competição'), findsOneWidget);
    expect(
      find.text('Copa Areia Dourada · Iniciante Masculino · 2027'),
      findsOneWidget,
    );
    expect(find.text(_elected), findsOneWidget);
    expect(find.text('Prêmio dividido'), findsNothing);
    expect(find.text('DESTAQUE'), findsOneWidget);
    // Os pódios continuam, depois do selo.
    expect(find.text('Circuito de Inverno'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_elected)).dy,
      lessThan(tester.getTopLeft(find.text('Circuito de Inverno')).dy),
    );
  });

  testWidgets('prêmio dividido: o selo diz "Prêmio dividido"', (tester) async {
    await _pump(tester, awards: () async => [_award(sharedPrize: true)]);
    expect(find.text('$_elected · Prêmio dividido'), findsOneWidget);
  });

  testWidgets('um card por prêmio; contador soma todos', (tester) async {
    await _pump(
      tester,
      awards: () async => [
        _award(),
        _award(id: 'a2', tournamentName: 'Open de Verão', year: null),
      ],
    );
    expect(find.text(_elected), findsNWidgets(2));
    expect(find.text('Open de Verão · Iniciante Masculino'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(PublicProfileAchievementsTab.summaryKey),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('prêmio sem pódio: mostra o selo, sem o aviso de vazio', (
    tester,
  ) async {
    await _pump(tester, podiums: const [], awards: () async => [_award()]);
    expect(find.text(_elected), findsOneWidget);
    expect(find.text(_empty), findsNothing);
    expect(find.text('DESTAQUE'), findsOneWidget);
  });

  testWidgets('sem pódio e sem prêmio: o aviso de hoje', (tester) async {
    await _pump(tester, podiums: const []);
    expect(find.text(_empty), findsOneWidget);
    expect(find.text(_elected), findsNothing);
  });
}
