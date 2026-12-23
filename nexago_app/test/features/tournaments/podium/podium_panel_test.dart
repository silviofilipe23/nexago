import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_panel.dart';

import 'podium_panel_test_support.dart';

void main() {
  setUpAll(loadPodiumFonts);

  Future<void> pumpPanel(
    WidgetTester tester,
    PodiumCategoryView category, {
    int place = 1,
    VoidCallback? onOpenFinal,
    ValueChanged<PodiumCampaignStageView>? onOpenStage,
    VoidCallback? onOpenAward,
    ValueChanged<String>? onOpenTeamProfile,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
    bool settle = true,
  }) async {
    await tester.pumpWidget(
      podiumApp(
        SingleChildScrollView(
          child: PodiumPanel(
            category: category,
            selectedPlace: place,
            accent: goldAccent,
            onAccent: goldInk,
            onOpenFinal: onOpenFinal ?? () {},
            onOpenStage: onOpenStage ?? (_) {},
            onOpenAward: onOpenAward ?? () {},
            onOpenTeamProfile: onOpenTeamProfile ?? (_) {},
            onOpenBracket: () {},
          ),
        ),
        brightness: brightness,
        reduceMotion: reduceMotion,
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  testWidgets('o painel do 1º conta tudo o que há sobre o degrau', (
    tester,
  ) async {
    useScreen(tester);
    await pumpPanel(tester, femCategory);

    for (final text in [
      'Campeãs',
      '1º entre 12 duplas',
      'R\$ 900',
      'de prêmio',
      'Placar da final',
      'Carol Nunes e Dani Farias',
      'Campanha',
      '5 jogos, 5 vitórias',
      '1º do grupo',
      'Carol Nunes',
      'Melhor jogadora, eleita por votação',
      'Perfil da dupla',
      'Chave da categoria',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('sem prêmio declarado não escreve valor nenhum', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, quartetoCategory, place: 3);

    expect(find.text('3º lugar'), findsOneWidget);
    expect(find.textContaining('R\$'), findsNothing);
    expect(find.text('de prêmio'), findsNothing);
  });

  testWidgets('o 3º lugar não mostra o placar da final', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, femCategory, place: 3);

    expect(find.text('Placar da final'), findsNothing);
    expect(find.text('Disputa de 3º'), findsOneWidget);
  });

  testWidgets('tocar no placar abre a final', (tester) async {
    useScreen(tester);
    var opened = 0;
    await pumpPanel(tester, femCategory, onOpenFinal: () => opened++);

    await tester.tap(find.text('Placar da final'));

    expect(opened, 1);
  });

  testWidgets('as parciais das duas linhas ficam na mesma coluna', (
    tester,
  ) async {
    useScreen(tester, width: 360);
    await pumpPanel(tester, femCategory);

    // Vencedora 21 17 15 | 2 sobre 18 21 12 | 1.
    double right(String text, {bool last = false}) {
      final found = find.text(text);
      return tester.getTopRight(last ? found.last : found.first).dx;
    }

    expect(right('18'), right('21'));
    expect(right('17'), right('21', last: true));
    expect(right('15'), right('12'));
    expect(right('2'), right('1'));
  });

  testWidgets('etapa com partida abre; resumo do grupo não é botão', (
    tester,
  ) async {
    useScreen(tester);
    final opened = <String?>[];
    await pumpPanel(
      tester,
      femCategory,
      onOpenStage: (stage) => opened.add(stage.matchId),
    );

    await tester.tap(find.text('Semifinal'));
    await tester.tap(find.text('Grupo B'));

    expect(opened, ['match-semi']);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Semifinal, 21-19, venceu')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('Grupo B')),
      isSemantics(isButton: false, hasTapAction: false),
    );
  });

  testWidgets('os degraus da campanha sobem até a fase decisiva', (
    tester,
  ) async {
    useScreen(tester);
    await pumpPanel(tester, femCategory);

    final heights = [
      for (final score in ['2V 0D', '21-14', '21-19', '2 × 1'])
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.text(score),
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .height,
    ];

    expect(heights, orderedEquals([...heights]..sort()));
    expect(heights.toSet(), hasLength(4));
  });

  testWidgets('destaque e perfil chamam quem abre', (tester) async {
    useScreen(tester);
    var award = 0;
    final teams = <String>[];
    await pumpPanel(
      tester,
      femCategory,
      onOpenAward: () => award++,
      onOpenTeamProfile: teams.add,
    );

    await tester.tap(find.text('Melhor jogadora, eleita por votação'));
    await tester.tap(find.text('Perfil da dupla'));

    expect(award, 1);
    expect(teams, ['team-1']);
  });

  testWidgets('individual: sem perfil de equipe, com o recado do formato', (
    tester,
  ) async {
    useScreen(tester);
    await pumpPanel(tester, rainhaCategory);

    expect(find.text('Campeã'), findsOneWidget);
    expect(find.textContaining('Perfil d'), findsNothing);
    expect(find.text('Placar da final'), findsNothing);
    expect(
      find.text(
        'Formato individual: na final, cada finalista joga com um parceiro.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('o recado do formato quebra em duas linhas em 360', (
    tester,
  ) async {
    useScreen(tester, width: 360);
    await pumpPanel(tester, rainhaCategory);

    final note = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.textContaining('Formato individual'),
        matching: find.byType(RichText),
      ),
    );
    final lineTops = {
      for (final box in note.getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: note.text.toPlainText().length,
        ),
      ))
        box.top.round(),
    };
    expect(lineTops, hasLength(2));
    expect(note.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('atleta de fora: a campanha dele e a chave', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, quartetoCategory, place: PodiumPanel.outsiderPlace);

    expect(find.text('Você ficou em 4º'), findsOneWidget);
    expect(find.text('Rede Furada'), findsOneWidget);
    expect(find.text('Disputa de 3º'), findsOneWidget);
    expect(find.text('Chave da categoria'), findsOneWidget);
    expect(find.text('Campeões'), findsNothing);
    expect(find.textContaining('Perfil d'), findsNothing);
  });

  testWidgets('final por jogar: lista as finalistas', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, mistoCategory);

    for (final name in ['Rafa Lima', 'Ju Paes', 'Gabi Torres', 'Enzo Vidal']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Duas duplas na final'), findsOneWidget);
    expect(find.text('Chave da categoria'), findsOneWidget);
    expect(find.text('Campanha'), findsNothing);
  });

  testWidgets('final por jogar sem título do contrato não escreve título', (
    tester,
  ) async {
    useScreen(tester);
    await pumpPanel(tester, pendingTeams(2));

    // Quatro atletas e o atalho.
    expect(find.text('Finalistas'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(PodiumPanel),
        matching: find.byWidgetPredicate(
          (widget) => widget is Text && (widget.data?.length ?? 0) > 2,
        ),
      ),
      findsNWidgets(5),
    );
  });

  testWidgets('finalistas de 3 ou mais ficam separadas; duplas, não', (
    tester,
  ) async {
    useScreen(tester);
    double gap(String above, String below) =>
        tester.getTopLeft(find.text(below)).dy -
        tester.getTopLeft(find.text(above)).dy;

    await pumpPanel(tester, pendingTeams(4, title: 'Duas equipes na final'));
    expect(find.text('Duas equipes na final'), findsOneWidget);
    expect(
      gap('Davi Reis', 'Caio Braga'),
      greaterThan(gap('Rafa Lima', 'Davi Reis')),
    );
    final inside = gap('Rafa Lima', 'Davi Reis');

    // Trio: a terceira pílula fecha a linha e a outra equipe começa embaixo.
    await pumpPanel(tester, pendingTeams(3));
    expect(gap('Davi Reis', 'Caio Braga'), greaterThan(inside));

    await pumpPanel(tester, pendingTeams(2));
    expect(gap('Rafa Lima', 'Caio Braga'), inside);
  });

  testWidgets('categoria em jogo: só o atalho da chave', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, manyCategories.last);

    expect(find.byType(Text), findsOneWidget);
    expect(find.text('Chave da categoria'), findsOneWidget);
  });

  testWidgets('set único não repete os pontos na parcial', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, longCategory(sets: const [(21, 18)]));

    expect(find.text('21'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
  });

  testWidgets('trocar de degrau troca o conteúdo na hora', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, femCategory);
    await pumpPanel(tester, femCategory, place: 3, settle: false);

    expect(find.text('Campeãs'), findsNothing);
    expect(find.text('3º lugar'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('com menos movimento a troca não anima', (tester) async {
    useScreen(tester);
    await pumpPanel(tester, femCategory, reduceMotion: true);
    await pumpPanel(
      tester,
      femCategory,
      place: 3,
      reduceMotion: true,
      settle: false,
    );

    expect(find.text('3º lugar'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('nada estoura', () {
    for (final width in [360.0, 430.0]) {
      for (final brightness in Brightness.values) {
        for (final textScale in [1.0, 1.6]) {
          testWidgets(
            '${width.toInt()}, ${brightness.name}, texto $textScale',
            (tester) async {
              useScreen(tester, width: width);
              tester.platformDispatcher.textScaleFactorTestValue = textScale;
              addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue,
              );

              for (final sets in [1, 2, 3, 5]) {
                await pumpPanel(
                  tester,
                  longCategory(sets: List.filled(sets, (21, 18))),
                  brightness: brightness,
                );
                expect(tester.takeException(), isNull, reason: '$sets sets');
              }
              for (final category in [
                ...manyCategories,
                pendingTeams(3, title: 'Duas equipes na final'),
              ]) {
                for (final place in [1, 2, 3, PodiumPanel.outsiderPlace]) {
                  await pumpPanel(
                    tester,
                    category,
                    place: place,
                    brightness: brightness,
                  );
                  expect(
                    tester.takeException(),
                    isNull,
                    reason: '${category.categoryId} $place',
                  );
                }
              }
            },
          );
        }
      }
    }
  });
}
