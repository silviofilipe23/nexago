import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/organizer/domain/category_ops/category_ops_models.dart';
import 'package:nexago_app/features/organizer/presentation/category_ops/widgets/organizer_group_draw_widgets.dart';

/// Sorteio de grupos do organizador nos dois modos de classificação do
/// grupos + mata-mata: por grupo (`overallQualifiers` 0) e "melhores
/// campanhas" (K > 0), em que o grupo não tem linha de corte.
OrganizerCategoryTeamRow _team(String teamId, String name) {
  return OrganizerCategoryTeamRow(
    registrationId: 'r-$teamId',
    teamId: teamId,
    player1: OrganizerCategoryPlayerInfo(uid: 'p1-$teamId', name: name),
    player2: OrganizerCategoryPlayerInfo(uid: 'p2-$teamId', name: 'Parceiro'),
    status: OrganizerTeamRegistrationStatus.confirmed,
    expectedAmountCents: 10000,
    paidAmountCents: 10000,
  );
}

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  Widget card({int overallQualifiers = 0}) => OrganizerGroupDrawCard(
        group: const CategoryGroupPreview(id: 'A', teamIds: ['t1', 't2', 't3']),
        teamsById: {
          't1': _team('t1', 'Dupla Um'),
          't2': _team('t2', 'Dupla Dois'),
          't3': _team('t3', 'Dupla Três'),
        },
        qualifiersPerGroup: 2,
        primaryHeadCount: 0,
        overallRankByTeamId: const {},
        overallQualifiers: overallQualifiers,
      );

  testWidgets('card por grupo: "N CLASSIFICAM" e linha de corte', (
    tester,
  ) async {
    await _pump(tester, card());

    expect(find.text('2 CLASSIFICAM'), findsOneWidget);
    expect(find.byType(OrganizerGroupCutoffLine), findsOneWidget);
  });

  testWidgets('card melhores campanhas: sem corte por colocação no grupo', (
    tester,
  ) async {
    await _pump(tester, card(overallQualifiers: 8));

    expect(find.text('VAGA PELA CLASSIFICAÇÃO GERAL'), findsOneWidget);
    expect(find.textContaining('CLASSIFICAM'), findsNothing);
    expect(find.byType(OrganizerGroupCutoffLine), findsNothing);
  });

  testWidgets('resumo por grupo mostra classificados por grupo', (
    tester,
  ) async {
    await _pump(
      tester,
      const OrganizerGroupDrawStatsRow(
        teamCount: 12,
        qualifiersPerGroup: 2,
        totalQualifiers: 6,
      ),
    );

    expect(find.text('classificam\npor grupo'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
  });

  testWidgets('resumo melhores campanhas mostra o total geral', (tester) async {
    await _pump(
      tester,
      const OrganizerGroupDrawStatsRow(
        teamCount: 12,
        qualifiersPerGroup: 2,
        totalQualifiers: 8,
        overallQualifiers: 8,
      ),
    );

    expect(find.text('melhores\ncampanhas'), findsOneWidget);
    expect(find.text('classificam\npor grupo'), findsNothing);
    expect(find.text('8'), findsNWidgets(2));
  });

  testWidgets('aviso explica a regra nos dois modos', (tester) async {
    String? text() => tester
        .widget<Text>(
          find
              .descendant(
                of: find.byType(OrganizerGroupDrawInfoBanner),
                matching: find.byType(Text),
              )
              .last,
        )
        .textSpan
        ?.toPlainText();

    await _pump(
      tester,
      const OrganizerGroupDrawInfoBanner(qualifiersPerGroup: 2),
    );
    expect(text(), contains('2 melhores de cada grupo avançam'));

    await _pump(
      tester,
      const OrganizerGroupDrawInfoBanner(
        qualifiersPerGroup: 2,
        overallQualifiers: 8,
      ),
    );
    expect(
      text(),
      contains('8 melhores campanhas entre todos os grupos avançam'),
    );
    expect(text(), isNot(contains('de cada grupo')));
  });

  testWidgets('alerta de mata-mata: por grupo fala de grupos × classificados', (
    tester,
  ) async {
    await _pump(
      tester,
      const OrganizerGroupDrawKnockoutWarningBanner(
        totalQualifiers: 6,
        groupCount: 3,
        qualifiersPerGroup: 2,
      ),
    );

    expect(
      find.textContaining('6 classificados (3 grupos × 2)'),
      findsOneWidget,
    );
  });

  testWidgets(
      'alerta de mata-mata: melhores campanhas que não cabem nas '
      'duplas mandam ao portal', (tester) async {
    await _pump(
      tester,
      const OrganizerGroupDrawKnockoutWarningBanner(
        totalQualifiers: 16,
        groupCount: 3,
        qualifiersPerGroup: 2,
        overallQualifiers: 16,
        teamCount: 12,
      ),
    );

    expect(
      find.textContaining(
        'não dá para classificar as 16 melhores campanhas',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('portal do organizador'), findsOneWidget);
    expect(find.textContaining('grupos ×'), findsNothing);
  });
}
