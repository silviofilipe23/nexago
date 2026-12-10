import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/organizer/presentation/widgets/organizer_wizard_scaffold.dart';
import 'package:nexago_app/features/organizer_public_profile/presentation/widgets/organizer_profile_hero.dart';

void _useWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wizard() {
  return MaterialApp(
    theme: AppTheme.dark,
    home: const OrganizerWizardScaffold(
      title: 'Criar torneio',
      stepLabel: 'PASSO 1',
      stepNumber: 1,
      totalSteps: 3,
      stepTitle: 'Identidade',
      stepSubtitle: 'Nome e capa',
      body: SizedBox(key: Key('body'), height: 40),
      footer: SizedBox(key: Key('footer'), height: 52, width: double.infinity),
    ),
  );
}

Widget _hero() {
  return MaterialApp(
    theme: AppTheme.dark,
    home: const Scaffold(
      body: SingleChildScrollView(
        child: OrganizerProfileHero(name: 'Liga Areia', initials: 'LA'),
      ),
    ),
  );
}

void main() {
  group('OrganizerWizardScaffold', () {
    testWidgets('no celular o formulário e o botão usam a tela toda', (
      tester,
    ) async {
      _useWindow(tester, const Size(390, 844));
      await tester.pumpWidget(_wizard());

      // Corpo: tela menos 20 de cada lado; rodapé: a tela inteira.
      expect(tester.getSize(find.byKey(const Key('body'))).width, 350);
      expect(tester.getSize(find.byKey(const Key('footer'))).width, 390);
    });

    testWidgets('no tablet o formulário e o botão ficam na coluna de 720', (
      tester,
    ) async {
      _useWindow(tester, const Size(1024, 768));
      await tester.pumpWidget(_wizard());

      final body = tester.getRect(find.byKey(const Key('body')));
      expect(body.width, 680);
      expect(body.center.dx, 512);

      final footer = tester.getRect(find.byKey(const Key('footer')));
      expect(footer.width, 720);
      expect(footer.center.dx, 512);
    });
  });

  group('OrganizerProfileHero', () {
    double coverHeight(WidgetTester tester) {
      final hero = find.byType(OrganizerProfileHero);
      final stack = find.descendant(of: hero, matching: find.byType(Stack));
      final cover = tester.getSize(stack.first);
      return cover.height -
          OrganizerProfileHero.logoSize +
          OrganizerProfileHero.logoOverlap;
    }

    testWidgets('no celular a capa segue 3:1 da largura', (tester) async {
      _useWindow(tester, const Size(390, 844));
      await tester.pumpWidget(_hero());

      expect(coverHeight(tester), 130);
    });

    testWidgets('no tablet a capa não passa da altura de 720 de largura', (
      tester,
    ) async {
      _useWindow(tester, const Size(1024, 768));
      await tester.pumpWidget(_hero());

      expect(coverHeight(tester), 240);
      expect(tester.getSize(find.byType(OrganizerProfileHero)).width, 1024);
    });
  });
}
