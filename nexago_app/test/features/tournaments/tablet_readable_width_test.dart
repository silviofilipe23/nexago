import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_stage.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_wizard/registration_wizard_scaffold.dart';

import 'team_profile/team_profile_test_support.dart';

void _useWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _wizard() {
  return MaterialApp(
    theme: AppTheme.dark,
    home: RegistrationWizardScaffold(
      title: 'Categoria',
      onBack: () {},
      children: const [SizedBox(key: Key('wizard-item'), height: 40)],
    ),
  );
}

void main() {
  setUpAll(setUpTeamProfileTests);

  group('perfil da equipe', () {
    testWidgets('capa e folha seguem a coluna, não a tela', (tester) async {
      _useWindow(tester, const Size(1180, 820));

      await TeamProfileHarness(tester).open(profile: duoProfile());

      // (1180 - 720) / 2 = 230 de cada lado.
      final stage = tester.getRect(find.byType(TeamProfileStage));
      expect(stage.left, 230);
      expect(stage.width, 720);
      expect(tester.getRect(find.byType(TeamProfileDock)).width, 720);
      // A foto enche a coluna: nem sobra faixa vazia, nem sai pela largura da
      // tela.
      final photo = tester.getRect(find.byType(TeamProfileCoverImage).first);
      expect(photo.left, lessThanOrEqualTo(230));
      expect(photo.right, greaterThanOrEqualTo(950));
      expect(photo.width, lessThan(768 * 1180 / 390));
    });
  });

  group('wizard de inscrição', () {
    testWidgets('no celular o formulário ocupa a largura toda', (tester) async {
      _useWindow(tester, const Size(390, 844));

      await tester.pumpWidget(_wizard());

      final rect = tester.getRect(find.byKey(const Key('wizard-item')));
      expect(rect.left, AppSpacing.screenH);
      expect(rect.width, 390 - 2 * AppSpacing.screenH);
    });

    testWidgets('no tablet o formulário fica numa coluna de 720 centralizada',
        (tester) async {
      _useWindow(tester, const Size(1180, 820));

      await tester.pumpWidget(_wizard());

      final rect = tester.getRect(find.byKey(const Key('wizard-item')));
      // (1180 - 720) / 2 = 230 de cada lado, mais o respiro da tela.
      expect(rect.left, 230 + AppSpacing.screenH);
      expect(rect.width, 720 - 2 * AppSpacing.screenH);
    });
  });
}
