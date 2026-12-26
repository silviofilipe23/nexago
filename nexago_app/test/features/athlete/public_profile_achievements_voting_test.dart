import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

/// Textos com trechos coloridos ("Destaque · Copa…") são um [Text.rich].
Finder _rich(String text) => find.text(text, findRichText: true);

Finder _inSummary(String text) => find.descendant(
      of: find.byKey(PublicProfileAchievementsTab.summaryKey),
      matching: find.text(text),
    );

/// Distância entre o resumo e o primeiro pódio.
double _gapToFirstPodium(WidgetTester tester) {
  final summary = find.byKey(PublicProfileAchievementsTab.summaryKey);
  return tester.getTopLeft(find.text('Circuito de Inverno')).dy -
      tester.getBottomLeft(summary).dy;
}

void main() {
  testWidgets('sem prêmio: nenhum card de destaque e nenhum espaço a mais', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text(_elected), findsNothing);
    expect(find.text('Destaque'), findsNothing);
    expect(_inSummary('Campeão'), findsOneWidget);
    expect(_inSummary('Vice'), findsOneWidget);
    expect(_inSummary('3º lugar'), findsOneWidget);
    // Um campeão, um vice, nenhum terceiro.
    expect(_inSummary('1'), findsNWidgets(2));
    expect(_inSummary('0'), findsOneWidget);
  });

  testWidgets('prêmios com erro ou carregando não mexem nos pódios', (
    tester,
  ) async {
    await _pump(tester);
    final gap = _gapToFirstPodium(tester);

    await _pump(tester, awards: () => Future.error(StateError('rules')));
    expect(find.text(_elected), findsNothing);
    expect(find.text('Circuito de Inverno'), findsOneWidget);
    expect(_gapToFirstPodium(tester), gap);

    await _pump(tester, awards: () => Future.delayed(const Duration(days: 1)));
    expect(find.text(_elected), findsNothing);
    expect(find.text('Circuito de Inverno'), findsOneWidget);
    expect(_gapToFirstPodium(tester), gap);
  });

  testWidgets('1 prêmio: título, torneio · categoria · ano, eleito e contador',
      (tester) async {
    await _pump(tester, awards: () async => [_award()]);

    expect(find.text('Melhor jogador da competição'), findsOneWidget);
    expect(
      _rich('Destaque · Copa Areia Dourada · Iniciante Masculino · 2027'),
      findsOneWidget,
    );
    expect(find.text(_elected), findsOneWidget);
    expect(find.textContaining('Prêmio dividido'), findsNothing);
    expect(_inSummary('Destaque'), findsOneWidget);
    // Os pódios continuam, antes do destaque.
    expect(find.text('Circuito de Inverno'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_elected)).dy,
      greaterThan(tester.getTopLeft(find.text('Circuito de Inverno')).dy),
    );
  });

  testWidgets('prêmio dividido: a linha diz "Prêmio dividido"', (tester) async {
    await _pump(tester, awards: () async => [_award(sharedPrize: true)]);
    expect(
      _rich('Prêmio dividido · Copa Areia Dourada · Iniciante Masculino · 2027'),
      findsOneWidget,
    );
    // O leitor de tela ouve também que foi eleito.
    expect(
      find.bySemanticsLabel(RegExp('$_elected · Prêmio dividido')),
      findsOneWidget,
    );
  });

  testWidgets('uma linha por prêmio; contador soma todos', (tester) async {
    await _pump(
      tester,
      awards: () async => [
        _award(),
        _award(id: 'a2', tournamentName: 'Open de Verão', year: null),
      ],
    );
    expect(find.text(_elected), findsOneWidget);
    expect(find.text('Melhor jogador da competição'), findsNWidgets(2));
    expect(
      _rich('Destaque · Open de Verão · Iniciante Masculino'),
      findsOneWidget,
    );
    expect(_inSummary('2'), findsOneWidget);
  });

  testWidgets('prêmio sem pódio: mostra o selo, sem o aviso de vazio', (
    tester,
  ) async {
    await _pump(tester, podiums: const [], awards: () async => [_award()]);
    expect(find.text(_elected), findsOneWidget);
    expect(find.text(_empty), findsNothing);
    expect(_inSummary('Destaque'), findsOneWidget);
  });

  testWidgets('sem pódio e sem prêmio: o aviso de hoje', (tester) async {
    await _pump(tester, podiums: const []);
    expect(find.text(_empty), findsOneWidget);
    expect(find.text(_elected), findsNothing);
  });
}
