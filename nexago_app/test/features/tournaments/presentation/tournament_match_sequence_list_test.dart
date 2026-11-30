import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_detail/tournament_match_sequence_list.dart';

const _cardHeight = 150.0;

TournamentMatchCardViewModel _card(int number, String status) {
  const team = TournamentMatchCardTeamViewModel(
    displayName: 'Dupla',
    players: [],
  );
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: 'm$number',
      tournamentId: 't1',
      categoryId: 'cat',
      round: 1,
      matchType: 'pool',
      poolId: 'p1',
      teamAId: 'a$number',
      teamBId: 'b$number',
      status: status,
      resultA: '',
      resultB: '',
      isGroupMatch: true,
      matchNumber: number,
    ),
    teamA: team,
    teamB: team,
  );
}

/// 40 jogos; os [played] primeiros encerrados e o seguinte em quadra.
List<TournamentMatchCardViewModel> _tournament({required int played}) => [
      for (var n = 1; n <= 40; n++)
        _card(
          n,
          n <= played
              ? 'Completed'
              : n == played + 1
                  ? 'In Progress'
                  : 'Scheduled',
        ),
    ];

Widget _app(List<TournamentMatchCardViewModel> cards) {
  return MaterialApp(
    home: Scaffold(
      body: TournamentMatchSequenceList(
        cards: cards,
        header: const SizedBox(height: 60, child: Text('Filtros')),
        cardBuilder: (card) => SizedBox(
          height: _cardHeight,
          child: Text('Jogo ${card.match.matchNumber}'),
        ),
      ),
    ),
  );
}

double _scrollOffset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).first)
    .position
    .pixels;

void main() {
  testWidgets('abre no jogo atual, não no jogo 1', (tester) async {
    await tester.pumpWidget(_app(_tournament(played: 29)));
    await tester.pumpAndSettle();

    expect(find.text('Jogo 30'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Jogo 30')).dy, lessThan(_cardHeight));
    expect(find.text('Jogo 1').hitTestable(), findsNothing);
  });

  testWidgets('jogo atual no começo mantém o topo e os filtros à vista',
      (tester) async {
    await tester.pumpWidget(_app(_tournament(played: 0)));
    await tester.pumpAndSettle();

    expect(_scrollOffset(tester), 0);
    expect(find.text('Filtros'), findsOneWidget);
  });

  testWidgets('torneio encerrado abre no topo', (tester) async {
    await tester.pumpWidget(_app(_tournament(played: 40)));
    await tester.pumpAndSettle();

    expect(_scrollOffset(tester), 0);
  });

  testWidgets('placar ao vivo chegando não arranca a lista do lugar',
      (tester) async {
    await tester.pumpWidget(_app(_tournament(played: 29)));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    final readingAt = _scrollOffset(tester);

    // O jogo 30 termina e o 31 entra em quadra.
    await tester.pumpWidget(_app(_tournament(played: 30)));
    await tester.pumpAndSettle();

    expect(_scrollOffset(tester), readingAt);
  });

  testWidgets('sem partidas mostra o aviso', (tester) async {
    await tester.pumpWidget(_app(const []));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('As partidas aparecem aqui'),
      findsOneWidget,
    );
  });
}
