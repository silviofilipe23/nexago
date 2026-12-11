import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/organizer/domain/tournament_create/tournament_create_draft.dart';
import 'package:nexago_app/features/organizer/presentation/tournament_create/widgets/organizer_category_format_section.dart';

/// O editor de categoria do app não edita o modo "melhores campanhas" (é do
/// portal), mas precisa mostrá-lo: com ele ligado, o stepper de classificados
/// por grupo deixa de representar a regra.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    int overallQualifiers = 0,
    TournamentBracketSystem bracketSystem =
        TournamentBracketSystem.groupsThenKnockout,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OrganizerCategoryFormatSection(
              bracketSystem: bracketSystem,
              teamsPerGroup: 4,
              qualifiersPerGroup: 2,
              overallQualifiers: overallQualifiers,
              onBracketSystemChanged: (_) {},
              onTeamsPerGroupChanged: (_) {},
              onQualifiersPerGroupChanged: (_) {},
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('por grupo: stepper de classificados como hoje', (tester) async {
    await pump(tester);

    expect(find.text('CLASSIFICAM'), findsOneWidget);
    expect(find.textContaining('melhores campanhas'), findsNothing);
  });

  testWidgets(
      'melhores campanhas: mostra o total e esconde o stepper por '
      'grupo', (tester) async {
    await pump(tester, overallQualifiers: 8);

    expect(find.text('8 melhores campanhas avançam'), findsOneWidget);
    expect(find.textContaining('portal do organizador'), findsOneWidget);
    expect(find.text('CLASSIFICAM'), findsNothing);
    expect(find.text('DUPLAS POR GRUPO'), findsOneWidget);
  });

  testWidgets('outro formato ignora o total guardado na categoria', (
    tester,
  ) async {
    await pump(
      tester,
      overallQualifiers: 8,
      bracketSystem: TournamentBracketSystem.singleElimination,
    );

    expect(find.textContaining('melhores campanhas'), findsNothing);
  });
}
