import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_category_view_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket/double_elimination_bracket_canvas.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/groups_deck/tournament_groups_deck.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_detail/tournament_match_sequence_list.dart';

import 'podium/podium_panel_test_support.dart' show loadPodiumFonts;
import 'podium/podium_view_fixtures.dart';

/// Torneio legado grava o NOME da categoria no `categoryId` da partida; a rota
/// leva sempre o id da oferta.
void main() {
  setUpAll(loadPodiumFonts);

  final byName = femCards(femOffer.name);
  final byId = femCards();

  Future<void> open(
    WidgetTester tester,
    List<TournamentMatchCardViewModel> cards,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tournamentDetailProvider.overrideWith(
            (ref, id) => Stream.value(tournamentOf(exampleOffers())),
          ),
          tournamentMatchCardsProvider.overrideWith(
            (ref, id) => Stream.value([...cards, ...mascCards()]),
          ),
          tournamentUserTeamIdsByCategoryProvider.overrideWith(
            (ref, id) => Stream.value(const {}),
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
          home: const TournamentCategoryViewPage(
            tournamentId: 't1',
            categoryId: 'fem',
          ),
        ),
      ),
    );
    await _settle(tester);
  }

  for (final (name, cards) in [
    ('id', byId),
    ('nome', byName),
    // Metade de cada jeito: 6 de grupo pelo nome, o mata-mata pelo id.
    ('id e nome misturados', [...byName.take(6), ...byId.skip(6)]),
  ]) {
    testWidgets('partidas gravadas por $name aparecem nas três visões', (
      tester,
    ) async {
      await open(tester, cards);

      await tester.tap(find.text('Chave'));
      await _settle(tester);
      final canvas = tester.widget<DoubleEliminationBracketCanvas>(
        find.byType(DoubleEliminationBracketCanvas),
      );
      expect(
        {for (final node in canvas.layout.nodes) node.matchId},
        {for (final c in cards.skip(6)) c.match.id},
      );

      await tester.tap(find.text('Partidas'));
      await _settle(tester);
      final list = tester.widget<TournamentMatchSequenceList>(
        find.byType(TournamentMatchSequenceList),
      );
      expect(
        {for (final c in list.cards) c.match.id},
        {for (final c in cards) c.match.id},
      );

      await tester.tap(find.text('Grupos').first);
      await _settle(tester);
      final deck = tester.widget<TournamentGroupsDeck>(
        find.byType(TournamentGroupsDeck),
      );
      expect(deck.view.pages, hasLength(2));
      expect(deck.view.totalMatches, 6);
    });
  }
}

/// Em passos: a tela pode ter animação que não termina.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
