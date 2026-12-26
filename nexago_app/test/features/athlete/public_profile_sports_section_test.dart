import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_sports_section.dart';

void main() {
  AthletePublicSportEntry e(
    String label, {
    bool primary = false,
    int segments = 1,
    int? rank,
  }) => AthletePublicSportEntry(
    label: label,
    levelLabel: 'Iniciante 1',
    levelSegments: segments,
    isPrimary: primary,
    rankingPosition: rank,
  );

  Widget wrap(List<AthletePublicSportEntry> sports) => MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(
      body: SingleChildScrollView(
        child: PublicProfileSportsSection(sports: sports),
      ),
    ),
  );

  testWidgets('some quando não há esporte', (tester) async {
    await tester.pumpWidget(wrap(const []));
    expect(tester.getSize(find.byType(PublicProfileSportsSection)), Size.zero);
  });

  testWidgets('um cartão por esporte, e só o principal leva o selo', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap([e('Vôlei de praia', primary: true), e('Futebol')]),
    );

    // Todos à vista na tira: não há mais aba para escolher o esporte.
    expect(find.text('Vôlei de praia'), findsOneWidget);
    expect(find.text('Futebol'), findsOneWidget);
    expect(find.text('Principal'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Principal')).dy,
      moreOrLessEquals(
        tester.getCenter(find.text('Vôlei de praia')).dy,
        epsilon: 2,
      ),
    );
    expect(
      tester.getTopLeft(find.text('Vôlei de praia')).dx,
      lessThan(tester.getTopLeft(find.text('Futebol')).dx),
    );
  });

  testWidgets('sem esporte principal não há selo', (tester) async {
    await tester.pumpWidget(wrap([e('Futebol')]));
    expect(find.text('Principal'), findsNothing);
  });

  testWidgets('ELO sem posição mostra travessão, não zero', (tester) async {
    await tester.pumpWidget(wrap([e('Vôlei de praia')]));

    expect(find.text('Ranking'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('ELO com posição mostra a colocação', (tester) async {
    await tester.pumpWidget(wrap([e('Vôlei de praia', rank: 1240)]));

    expect(find.text('#1240'), findsOneWidget);
  });

  testWidgets('lista encolhida não deixa a rolagem apontar para fora', (
    tester,
  ) async {
    await tester.pumpWidget(wrap([e('A'), e('B'), e('C')]));
    await tester.drag(find.text('A'), const Offset(-2000, 0));
    await tester.pumpAndSettle();

    // O perfil recarrega com menos esportes: o terceiro cartão não existe mais.
    await tester.pumpWidget(wrap([e('A')]));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('A').hitTestable(), findsOneWidget);
  });

  testWidgets('três esportes de nome longo não estouram', (tester) async {
    await tester.pumpWidget(
      wrap([
        e('Vôlei de praia', primary: true),
        e('Vôlei de quadra'),
        e('Futebol de areia de nome comprido demais'),
      ]),
    );

    expect(tester.takeException(), isNull);
  });
}
