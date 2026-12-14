import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_group_standings_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_detail/tournament_pool_standings_widgets.dart';

void main() {
  final group = TournamentPoolStandingsGroup(
    poolId: 'A',
    poolLabel: 'Grupo A',
    teamCount: 2,
    matchCount: 1,
    isComplete: false,
    rows: [
      TournamentPoolStandingsRow(
        rank: 1,
        teamId: 't1',
        displayName: 'Dupla A',
        wins: 1,
        losses: 0,
        setsWon: 2,
        setsLost: 0,
        gamesWon: 21,
        gamesLost: 10,
        points: 2,
        qualifies: true,
        isAthleteTeam: false,
      ),
    ],
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    int qualifiersPerGroup = 2,
    int overallQualifiers = 0,
    int extraQualifiers = 0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TournamentPoolStandingsCard(
              group: group,
              qualifiersPerGroup: qualifiersPerGroup,
              overallQualifiers: overallQualifiers,
              extraQualifiers: extraQualifiers,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> pumpHeader(
    WidgetTester tester, {
    int qualifiersPerGroup = 2,
    int overallQualifiers = 0,
    int extraQualifiers = 0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TournamentGroupStandingsHeader(
            isComplete: false,
            qualifiersPerGroup: qualifiersPerGroup,
            overallQualifiers: overallQualifiers,
            extraQualifiers: extraQualifiers,
          ),
        ),
      ),
    );
  }

  testWidgets('explica as siglas no rodapé do card', (tester) async {
    await pumpCard(tester);

    // Sem o hover do portal, PF/PT/SP ficam ilegíveis se ninguém disser o que são.
    final legend = find.textContaining('SP saldo');
    expect(legend, findsOneWidget);

    final text = tester.widget<Text>(legend).data!;
    expect(text, contains('PF feitos'));
    expect(text, contains('PT tomados'));
  });

  testWidgets('mantém a regra de classificação no rodapé do card', (tester) async {
    await pumpCard(tester);

    expect(
      find.textContaining('Top 2 de cada grupo avançam'),
      findsOneWidget,
    );
  });

  testWidgets('melhores campanhas: o rodapé troca a regra por grupo pela geral',
      (tester) async {
    await pumpCard(tester, overallQualifiers: 8);

    expect(
      find.textContaining('8 melhores campanhas avançam.'),
      findsOneWidget,
    );
    expect(find.textContaining('de cada grupo'), findsNothing);
    // A legenda das siglas continua.
    expect(find.textContaining('SP saldo'), findsOneWidget);
  });

  testWidgets('cabeçalho da fase: por grupo mantém o texto de hoje',
      (tester) async {
    await pumpHeader(tester);

    expect(find.text('Classificam 2 por grupo'), findsOneWidget);
  });

  testWidgets('cabeçalho da fase: melhores campanhas mostra o total geral',
      (tester) async {
    await pumpHeader(tester, overallQualifiers: 8);

    expect(find.text('Classificam as 8 melhores campanhas'), findsOneWidget);
    expect(find.textContaining('por grupo'), findsNothing);
  });

  testWidgets('vagas extras: rodapé e cabeçalho com os melhores 3ºs',
      (tester) async {
    await pumpCard(tester, qualifiersPerGroup: 3, extraQualifiers: 4);
    expect(
      find.textContaining('2 por grupo + os 4 melhores 3ºs avançam.'),
      findsOneWidget,
    );
    expect(find.textContaining('Top 3'), findsNothing);

    await pumpHeader(tester, qualifiersPerGroup: 3, extraQualifiers: 4);
    expect(
      find.text('Classificam 2 por grupo + os 4 melhores 3ºs'),
      findsOneWidget,
    );
  });
}
