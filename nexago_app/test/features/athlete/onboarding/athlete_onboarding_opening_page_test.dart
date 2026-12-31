import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_options.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_providers.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/athlete_onboarding_opening_page.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_handle.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_sport_card.dart';

import 'onboarding_opening_test_support.dart';

const _welcome = AppRoutes.athleteOnboardingWelcome;
const _step = AppRoutes.athleteOnboardingPrimarySport;
const _question = 'Seu esporte principal?';

final _beach = find.byType(OnboardingSportCard).first;

List<Object?> _recordHaptics(WidgetTester tester) {
  final haptics = <Object?>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return haptics;
}

bool _isLocked(WidgetTester tester) =>
    tester
        .widget<OnboardingPrimaryButton>(
          find.widgetWithText(OnboardingPrimaryButton, 'Continuar'),
        )
        .onPressed ==
    null;

void main() {
  setUpAll(loadOpeningFonts);

  testWidgets('com nome: a credencial é descrita com o que falta', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpOpening(tester);
    await advance(tester, 1500);

    expect(
      find.bySemanticsLabel(
        'Credencial de Marina Duarte. Conta criada. '
        'Faltam esporte, nível e perfil',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('nexaGO.', findRichText: true), findsOneWidget);
    expect(find.text(_question), findsNothing);
    semantics.dispose();
  });

  testWidgets('sem nome: não inventa um', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpOpening(tester, accountName: null);
    await advance(tester, 1500);

    expect(
      find.bySemanticsLabel(RegExp('^Sua credencial começa aqui')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('quem voltou vê o que já preencheu', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpOpening(tester, sport: 'padel', level: 'Open');
    await advance(tester, 1500);

    expect(
      find.bySemanticsLabel(
        RegExp(r'Esporte: Padel\. Nível: Open\. Falta perfil$'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('Começar leva ao passo 1 sem remontar a credencial', (
    tester,
  ) async {
    final harness = await pumpOpening(tester);
    await advance(tester, 1500);
    final before = tester.state(find.byType(AthleteOnboardingOpeningPage));

    await tester.tap(find.text('Começar'));
    await advance(tester, 1500);

    expect(harness.location, _step);
    expect(tester.state(find.byType(AthleteOnboardingOpeningPage)), before);
    expect(find.text(_question).hitTestable(), findsOneWidget);
    expect(find.text('Começar'), findsNothing);
    expect(
      find.byType(OnboardingSportCard),
      findsNWidgets(AthleteOnboardingOptions.sports.length),
    );
    expect(_isLocked(tester), isTrue);
  });

  testWidgets('puxar pouco e soltar: a credencial volta', (tester) async {
    final haptics = _recordHaptics(tester);
    final harness = await pumpOpening(tester);
    await advance(tester, 1500);

    final gesture = await pullCredential(tester, 90);
    await tester.pump();
    expect(find.text('Puxe mais um pouco'), findsOneWidget);
    await gesture.up();
    await advance(tester, 1500);

    expect(harness.location, _welcome);
    expect(motionOf(tester).pull, closeTo(0, 0.5));
    expect(find.text('Começar').hitTestable(), findsOneWidget);
    expect(haptics, isEmpty);
  });

  testWidgets('puxar além do limite: avisa, vibra uma vez e começa', (
    tester,
  ) async {
    final haptics = _recordHaptics(tester);
    final harness = await pumpOpening(tester);
    await advance(tester, 1500);

    final gesture = await pullCredential(tester, 220);
    await tester.pump();
    expect(find.text('Solte para começar'), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.mediumImpact']);
    expect(harness.location, _welcome);

    await gesture.up();
    await advance(tester, 1500);
    expect(harness.location, _step);
    expect(haptics, hasLength(1));
  });

  testWidgets('escolher escreve na credencial e libera Continuar', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await pumpOpening(tester, location: _step);
    await advance(tester, 1200);
    expect(_isLocked(tester), isTrue);

    await tester.tap(_beach);
    await advance(tester, 1000);

    expect(
      harness.container.read(athleteOnboardingDraftProvider).primarySportId,
      'beach_volleyball',
    );
    expect(
      find.bySemanticsLabel(RegExp('Esporte: Vôlei de praia')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(_beach),
      isSemantics(
        label: 'Vôlei de praia',
        isButton: true,
        isChecked: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    expect(_isLocked(tester), isFalse);

    await tester.tap(find.text('Continuar'));
    await advance(tester, 600);
    expect(harness.location, AppRoutes.athleteOnboardingLevel);
    semantics.dispose();
  });

  testWidgets('entrada direta no passo 1, e a volta do nível', (tester) async {
    final harness = await pumpOpening(tester, location: _step, sport: 'tennis');
    await advance(tester, 1000);
    expect(motionOf(tester).travel, 1);
    expect(_isLocked(tester), isFalse);

    harness.router.go(AppRoutes.athleteOnboardingLevel);
    await advance(tester, 600);
    harness.router.go(_step);
    await advance(tester, 1000);
    expect(find.text(_question).hitTestable(), findsOneWidget);
    expect(_isLocked(tester), isFalse);
  });

  group('voltar do passo 1', () {
    final ways = <String, Future<void> Function(WidgetTester tester)>{
      'pelo botão': (tester) => tester.tap(find.bySemanticsLabel('Voltar')),
      'pelo sistema': (tester) async =>
          tester.binding.handlePopRoute(),
      'puxando a faixa': (tester) async {
        final strip =
            tester.getRect(find.byType(OnboardingCredentialHandle));
        await tester.dragFrom(
          Offset(strip.center.dx, strip.bottom - 40),
          const Offset(0, 120),
        );
      },
    };
    for (final MapEntry(key: name, value: goBack) in ways.entries) {
      testWidgets(name, (tester) async {
        final harness = await pumpOpening(tester, location: _step);
        await advance(tester, 1200);
        await tester.tap(_beach);
        await advance(tester, 300);

        await goBack(tester);
        await advance(tester, 1500);

        expect(harness.location, _welcome);
        expect(find.text('Começar').hitTestable(), findsOneWidget);
        expect(find.text(_question), findsNothing);
        expect(motionOf(tester).travelUnit, lessThan(0.01));
      });
    }
  });

  for (final location in [_welcome, _step]) {
    testWidgets('Sair encerra a sessão em $location', (tester) async {
      final harness = await pumpOpening(tester, location: location);
      await advance(tester, 1500);

      await tester.tap(find.byIcon(Icons.logout_rounded).hitTestable());
      await advance(tester, 600);

      expect(harness.signOuts, 1);
      expect(harness.location, AppRoutes.login);
    });
  }

  testWidgets('parada, a tela não pede quadro nenhum', (tester) async {
    await pumpOpening(tester);
    await advance(tester, 12000, step: 16);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('movimento reduzido: tudo no lugar, sem balanço', (tester) async {
    final harness = await pumpOpening(tester, reduceMotion: true);
    await advance(tester, 400);
    expect(tester.binding.transientCallbackCount, 0);
    expect(find.text('Começar').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Começar'));
    await advance(tester, 300);
    expect(harness.location, _step);
    expect(motionOf(tester).travel, 1);
    expect(find.text(_question).hitTestable(), findsOneWidget);
    await advance(tester, 300);
    expect(tester.binding.transientCallbackCount, 0);
  });

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 1.3),
    (Size(320, 568), 2.0),
    (Size(360, 640), 1.3),
    (Size(568, 320), 1.3),
    (Size(844, 390), 2.0),
    (Size(1024, 1366), 1.3),
  ]) {
    testWidgets(
        'cabe em ${size.width.toInt()}x${size.height.toInt()} '
        'com letra $scale', (tester) async {
      await pumpOpening(
        tester,
        size: size,
        safeArea: const FakeViewPadding(top: 20),
        textScale: scale,
      );
      await advance(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(find.text('Começar').hitTestable(), findsOneWidget);

      await tester.tap(find.text('Começar'));
      await advance(tester, 1500);
      expect(tester.takeException(), isNull);

      final last = find.byType(OnboardingSportCard).last;
      await tester.ensureVisible(last);
      await tester.pump();
      await tester.tap(last);
      await advance(tester, 600);
      expect(find.text('Continuar').hitTestable(), findsOneWidget);
      expect(_isLocked(tester), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('alvos de toque passam nas diretrizes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      await pumpOpening(tester, mode: mode);
      await advance(tester, 1500);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.tap(find.text('Começar'));
      await advance(tester, 1500);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.pumpWidget(const SizedBox.shrink());
    }
    semantics.dispose();
  });
}
