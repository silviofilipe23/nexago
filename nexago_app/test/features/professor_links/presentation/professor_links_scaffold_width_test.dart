import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/professor_links/presentation/widgets/professor_links_ui.dart';

import '../professor_links_test_support.dart' show loadProfessorLinksFonts;

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: ProfessorLinksScaffold(
        title: 'Minhas arenas',
        subtitle: 'MODO PROFESSOR',
        onBack: () {},
        body: const SizedBox.expand(),
      ),
    ),
  );
}

Offset _backButton(WidgetTester tester) =>
    tester.getTopLeft(find.bySemanticsLabel('Voltar'));

void main() {
  setUpAll(loadProfessorLinksFonts);

  testWidgets('no celular o header fica colado na margem de 20',
      (tester) async {
    await _pump(tester, const Size(390, 844));

    expect(_backButton(tester).dx, 20);
    expect(tester.getSize(find.byType(Row).first).width, 350);
  });

  testWidgets('no tablet o header centraliza na coluna de leitura',
      (tester) async {
    await _pump(tester, const Size(1180, 820));

    // Coluna de 720 centrada: (1180 − 720) / 2 + 20 de padding = 250.
    expect(_backButton(tester).dx, 250);
    expect(tester.getSize(find.byType(Row).first).width, 680);
  });

  testWidgets('num painel de detalhe estreito o header ocupa o painel',
      (tester) async {
    await _pump(tester, const Size(700, 820));

    expect(_backButton(tester).dx, 20);
    expect(tester.getSize(find.byType(Row).first).width, 660);
  });
}
