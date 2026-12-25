import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_groups_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/groups_deck/tournament_groups_deck.dart';

import '../podium/podium_panel_test_support.dart' show loadPodiumFonts;
import '../podium/podium_view_fixtures.dart';
import 'groups_deck_fixtures.dart';

/// A tela de grupos no desenho Deslize, com os dados do artboard aprovado em
/// largura de celular: precisa caber, trocar de lente, abrir a dupla e andar
/// pelo trilho.
void main() {
  setUpAll(loadPodiumFonts);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);
  }

  Future<List<String>> openDeck(
    WidgetTester tester, {
    String myTeamId = deckMyTeamId,
    ThemeData? theme,
  }) async {
    phone(tester);
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(
          body: TournamentGroupsDeck(
            view: deckViewOf(deckCards(), myTeamId: myTeamId),
            athleteTeamIds: {if (myTeamId.isNotEmpty) myTeamId},
            onOpenMatch: opened.add,
            now: deckNow,
          ),
        ),
      ),
    );
    await _settle(tester);
    return opened;
  }

  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('abre no grupo do atleta com a capa dele ($name)', (
      tester,
    ) async {
      await openDeck(tester, theme: theme);

      expect(find.text('Grupo B, 4 de 6 jogos'), findsOneWidget);
      expect(find.text('Você está em 2º'), findsOneWidget);
      expect(find.text('Passando hoje'), findsOneWidget);
      expect(find.text('2 passam às quartas, domingo, 09:00'), findsOneWidget);
      expect(find.text('Seu próximo é o jogo 15, previsto'), findsOneWidget);
      // Nada estoura na largura do celular.
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a lente troca o que a linha mostra', (tester) async {
    await openDeck(tester);
    expect(find.text('2–0'), findsOneWidget);

    await tester.tap(find.text('Saldo'));
    await _settle(tester);
    expect(find.text('Pontos feitos menos tomados. É o que desempata.'),
        findsOneWidget);
    expect(find.text('+14'), findsOneWidget);
    expect(find.text('−14'), findsOneWidget);

    await tester.tap(find.text('Pontos'));
    await _settle(tester);
    expect(find.text('93–89'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar na dupla abre os oito números no lugar', (tester) async {
    await openDeck(tester);
    expect(find.text('Caio Brandão e Léo Farias'), findsNothing);

    await tester.tap(find.text('Brandão / Farias').first);
    await _settle(tester);
    expect(find.text('Caio Brandão e Léo Farias'), findsOneWidget);
    expect(find.text('Pontos tomados'), findsOneWidget);
    expect(find.text('Saldo de pontos'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Brandão / Farias').first);
    await _settle(tester);
    expect(find.text('Caio Brandão e Léo Farias'), findsNothing);
  });

  testWidgets('o trilho leva aos outros grupos', (tester) async {
    await openDeck(tester);

    await tester.tap(find.text('C').last);
    await _settle(tester);
    expect(find.text('Jogo 14, Quadra 3, 1º set'), findsOneWidget);

    await tester.tap(find.text('D').last);
    await _settle(tester);
    expect(find.text('Grupo D, começa'), findsOneWidget);
    expect(find.text('Ordem dos jogos'), findsOneWidget);

    await tester.tap(find.text('A').last);
    await _settle(tester);
    expect(find.text('Encerrado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deslizar a página troca de grupo', (tester) async {
    await openDeck(tester);
    await tester.fling(
      find.text('Você está em 2º'),
      const Offset(-300, 0),
      1200,
    );
    await _settle(tester);
    expect(find.text('Jogo 14, Quadra 3, 1º set'), findsOneWidget);
  });

  testWidgets('a faixa do próximo jogo e a linha da partida abrem o jogo', (
    tester,
  ) async {
    final opened = await openDeck(tester);

    await tester.tap(find.text('Seu próximo é o jogo 15, previsto'));
    await tester.pump();
    expect(opened, ['$deckCategoryId-15']);

    await tester.dragUntilVisible(
      find.text('#16'),
      find.byType(CustomScrollView).first,
      const Offset(0, -200),
    );
    await _settle(tester);
    await tester.tap(find.text('#16'));
    await tester.pump();
    expect(opened.last, '$deckCategoryId-16');
  });

  testWidgets('resultado lançado sem sets aparece como "sem placar"', (
    tester,
  ) async {
    phone(tester);
    // O jogo 3 encerrado por desistência: tem vencedor, não tem sets.
    final cards = [
      for (final card in deckCards())
        if (card.match.matchNumber == 3)
          deckMatch(3, 'B', 'b1', 'b2', '09:40', '1', winner: 'b1')
        else
          card,
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: TournamentGroupsDeck(
            view: deckViewOf(cards),
            athleteTeamIds: const {deckMyTeamId},
            onOpenMatch: (_) {},
            now: deckNow,
          ),
        ),
      ),
    );
    await _settle(tester);
    await tester.dragUntilVisible(
      find.text('#3'),
      find.byType(CustomScrollView).first,
      const Offset(0, -200),
    );
    await _settle(tester);
    expect(find.text('sem placar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('visitante abre no grupo que está em quadra', (tester) async {
    await openDeck(tester, myTeamId: '');
    expect(find.text('Jogo 14, Quadra 3, 1º set'), findsOneWidget);
    expect(find.text('Você está em 2º'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('página de grupos', () {
    final offers = [
      offer(deckCategoryId, 'Masculino B', gender: 'male'),
      offer('fb', 'Feminino B', gender: 'female'),
    ];

    Future<void> openPage(WidgetTester tester) async {
      phone(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tournamentDetailProvider.overrideWith(
              (ref, id) => Stream.value(tournamentOf(offers)),
            ),
            tournamentMatchCardsProvider.overrideWith(
              (ref, id) => Stream.value(deckCards()),
            ),
            tournamentUserTeamIdsByCategoryProvider.overrideWith(
              (ref, id) =>
                  Stream.value(const {'fb': 'x', deckCategoryId: 'b2'}),
            ),
            tournamentUserRegistrationsByCategoryProvider.overrideWith(
              (ref, id) => Stream.value(const {}),
            ),
            tournamentCategoryPoolTeamDisplayNamesProvider.overrideWith(
              (ref, key) async => const {},
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const TournamentGroupsPage(tournamentId: 't1'),
          ),
        ),
      );
      await _settle(tester);
    }

    testWidgets('mostra a categoria do atleta e o andamento da fase', (
      tester,
    ) async {
      await openPage(tester);
      expect(find.text('Masculino B'), findsOneWidget);
      expect(find.text('13 de 24 jogos'), findsOneWidget);
      expect(find.byType(TournamentGroupsDeck), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('o nome da categoria abre a folha e troca de categoria', (
      tester,
    ) async {
      await openPage(tester);

      await tester.tap(find.text('Masculino B'));
      await _settle(tester);
      expect(find.text('Categorias'), findsOneWidget);
      expect(find.text('Você joga'), findsNWidgets(2));

      await tester.tap(find.text('Feminino B'));
      await _settle(tester);
      expect(find.text('Categorias'), findsNothing);
      // Feminino B não tem grupos gerados no exemplo.
      expect(find.text('Grupos ainda não publicados'), findsOneWidget);
      expect(find.byType(TournamentGroupsDeck), findsNothing);
    });
  });
}

/// Em passos: o pulso do "ao vivo" nunca termina.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
