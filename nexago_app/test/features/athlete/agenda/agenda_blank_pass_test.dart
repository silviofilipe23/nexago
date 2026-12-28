import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_blank_pass.dart';

import 'agenda_pass_card_test_support.dart';
import 'agenda_pass_test_support.dart';

void main() {
  setUpAll(setUpAgendaPassTests);

  Future<List<AgendaBlankPassKind>> pumpBlank(
    WidgetTester tester, {
    int freeArenas = 0,
    bool friendlyMatchEnabled = true,
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) async {
    setAgendaPassSurface(tester, size: size, textScale: textScale);
    // Escopo novo a cada montagem: senão os providers guardam o de antes.
    await tester.pumpWidget(const SizedBox());
    final actions = <AgendaBlankPassKind>[];
    await pumpAgendaPassHost(
      tester,
      Padding(
        padding: const EdgeInsets.only(top: 80, bottom: 100),
        child: AgendaBlankPassCarousel(key: UniqueKey(), onAction: actions.add),
      ),
      brightness: brightness,
      overrides: agendaPassOverrides(
        freeArenas: freeArenas,
        friendlyMatchEnabled: friendlyMatchEnabled,
      ),
    );
    await tester.pump();
    return actions;
  }

  Finder tab(int index) => find.byKey(ValueKey('agenda-blank-tab-$index'));
  const action = Key('agenda-blank-action');

  testWidgets('cada passe tem seus textos e o botão chama a ação dele', (
    tester,
  ) async {
    final actions = await pumpBlank(tester);
    const passes = [
      (AgendaBlankPassKind.rentals, 'Sem jogos marcados.', 'Reservar quadra'),
      (AgendaBlankPassKind.tournaments, 'Entre na chave.', 'Ver torneios'),
      (AgendaBlankPassKind.classes, 'Comece a treinar.', 'Ver treinos'),
      (AgendaBlankPassKind.friendly, 'Falta parceiro?', 'Achar um jogo'),
    ];
    for (final (index, (kind, title, label)) in passes.indexed) {
      await tester.tap(tab(index));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      await tester.tap(find.byKey(action));
      expect(actions.last, kind);
    }
    expect(actions, AgendaBlankPassKind.values);
  });

  testWidgets('arrastar troca o passe e o botão junto', (tester) async {
    final actions = await pumpBlank(tester);
    await tester.drag(find.byType(PageView), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(find.text('Ver torneios'), findsOneWidget);
    await tester.tapAt(const Offset(150, 300));
    expect(actions, [AgendaBlankPassKind.tournaments]);
  });

  testWidgets('número de arenas só com contagem real', (tester) async {
    await pumpBlank(tester, freeArenas: 3);
    expect(find.text('PERTO DE VOCÊ'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('arenas livres'), findsOneWidget);

    await pumpBlank(tester, freeArenas: 1);
    expect(find.text('arena livre'), findsOneWidget);

    await pumpBlank(tester);
    expect(find.textContaining('livres'), findsNothing);
    expect(find.text('Sua quadra'), findsOneWidget);
  });

  testWidgets('Bora Jogar desligado não aparece', (tester) async {
    await pumpBlank(tester, friendlyMatchEnabled: false);
    expect(find.text('Aulas'), findsWidgets);
    expect(tab(2), findsOneWidget);
    expect(tab(3), findsNothing);
    expect(find.text('Bora Jogar'), findsNothing);
  });

  testWidgets('abas com 44 de alvo e marcadas para o leitor de tela', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpBlank(tester, size: const Size(320, 568));
    for (var i = 0; i < 4; i++) {
      final size = tester.getSize(tab(i));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(size.width, greaterThanOrEqualTo(44));
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel('Reservas')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('nada estoura: tamanhos, fonte grande e os dois temas', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      for (final (size, textScale) in [
        (const Size(390, 844), 1.0),
        (const Size(390, 844), 1.3),
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 1.3),
      ]) {
        await pumpBlank(
          tester,
          size: size,
          textScale: textScale,
          brightness: brightness,
          freeArenas: 12,
        );
        for (var i = 0; i < 4; i++) {
          await tester.tap(tab(i));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'passe $i, $size, x$textScale, $brightness',
          );
        }
      }
    }
  });
}
