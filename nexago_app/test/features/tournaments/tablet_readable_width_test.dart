import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_public_profile_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_wizard/registration_wizard_scaffold.dart';

void _useWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

TeamPublicProfile _profile() {
  AthleteProfile athlete(String id) => AthleteProfile(
        id: id,
        name: 'Atleta $id',
        sport: 'Beach tennis',
        level: 'INICIANTE',
        city: 'Goiânia',
        primarySportFirestoreId: 'BEACH_TENNIS',
      );
  return TeamPublicProfile(
    team: TournamentTeam(
      id: 't1',
      player1Id: 'u1',
      player2Id: 'u2',
      memberUids: const ['u1', 'u2'],
    ),
    members: [
      for (final uid in ['u1', 'u2'])
        TeamMemberEntry(uid: uid, profile: athlete(uid)),
    ],
  );
}

Finder _boxWithHeight(double height) => find.byWidgetPredicate(
      (w) => w is SizedBox && w.height == height,
      description: 'SizedBox(height: $height)',
    );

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
  group('capa da dupla', () {
    testWidgets('segue a largura do cabeçalho, não a da tela', (tester) async {
      _useWindow(tester, const Size(1180, 820));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 720,
                child: SingleChildScrollView(
                  child: TeamProfileHeader(profile: _profile(), onBack: () {}),
                ),
              ),
            ),
          ),
        ),
      );

      // 720 / (4/3) = 540; com a largura da tela seriam 885.
      expect(_boxWithHeight(540), findsOneWidget);
      expect(_boxWithHeight(885), findsNothing);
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
