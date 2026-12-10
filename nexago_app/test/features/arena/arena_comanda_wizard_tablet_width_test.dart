import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arena/presentation/comandas/widgets/arena_comanda_wizard_scaffold.dart';

/// O assistente da comanda é a casca de 5 telas: no tablet o corpo e o botão
/// do rodapé ficam numa coluna de leitura centralizada; no celular nada muda.
void main() {
  const bodyKey = Key('wizard-body');
  const footerKey = Key('wizard-footer');

  Future<void> pumpWizard(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: ArenaComandaWizardScaffold(
          stepLabel: 'PASSO 1 DE 3',
          title: 'Nova comanda',
          currentStep: 0,
          body: SizedBox(key: bodyKey, height: 200),
          footer: ArenaComandaWizardContinueButton(
            key: footerKey,
            label: 'Continuar',
            onPressed: null,
          ),
        ),
      ),
    );
  }

  testWidgets('no celular o corpo ocupa a largura toda menos as margens',
      (tester) async {
    await pumpWizard(tester, const Size(390, 844));

    final body = tester.getRect(find.byKey(bodyKey));
    expect(body.left, 20);
    expect(body.width, 350);
  });

  testWidgets('no tablet corpo e rodapé ficam numa coluna centralizada',
      (tester) async {
    await pumpWizard(tester, const Size(1180, 820));

    final body = tester.getRect(find.byKey(bodyKey));
    // Coluna de 720 (com as margens de 20) centralizada em 1180.
    expect(body.width, 680);
    expect(body.center.dx, 590);

    final button = tester.getRect(find.byType(FilledButton));
    expect(button.width, lessThanOrEqualTo(720));
    expect(button.center.dx, closeTo(590, 0.5));
  });
}
