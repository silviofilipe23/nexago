import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/deep_link/deep_link_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_options.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_providers.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/onboarding_credential_motion.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/athlete_onboarding_opening_page.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_painter.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_disc_button.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_level_rung.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';

import 'onboarding_opening_test_support.dart';

const _sportStep = AppRoutes.athleteOnboardingPrimarySport;
const _level = AppRoutes.athleteOnboardingLevel;
const _profile = AppRoutes.athleteOnboardingProfile;

final _submit = find.text('Concluir cadastro');
final _form = find
    .ancestor(
      of: find.text('Na credencial'),
      matching: find.byType(SingleChildScrollView),
    )
    .first;

OnboardingPrimaryButton _continueOf(WidgetTester tester) => tester.widget(
      find.widgetWithText(OnboardingPrimaryButton, 'Continuar'),
    );

Finder _credentialSaying(String text) =>
    find.bySemanticsLabel(RegExp(RegExp.escape(text)));

/// A foto desenhada na credencial.
bool _hasPhoto(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<OnboardingCredentialPainter>()
    .any((painter) => painter.face.content.photo != null);

void _withPhoto(AthleteOnboardingDraftNotifier draft) => fillProfile(
      draft..setAvatar(bytes: onboardingPhoto(), contentType: 'image/png'),
    );

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  setUpAll(loadOpeningFonts);

  group('nível', () {
    testWidgets('entrada direta: os sete níveis, em ordem e sem rolar', (
      tester,
    ) async {
      await pumpOpening(tester, location: _level, sport: 'beach_volleyball');
      await advance(tester, 1500);

      expect(find.text('Passo 2 de 3'), findsOneWidget);
      expect(
        find.text('Seu nível no Vôlei de praia?', findRichText: true),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<OnboardingLevelRung>(find.byType(OnboardingLevelRung))
            .map((rung) => rung.option),
        AthleteOnboardingOptions.levels,
      );
      for (final level in AthleteOnboardingOptions.levels) {
        expect(find.text(level.label).hitTestable(), findsOneWidget);
        expect(find.text(level.description).hitTestable(), findsOneWidget);
      }
      expect(_continueOf(tester).onPressed, isNull);
    });

    testWidgets('sem esporte no rascunho pergunta pelo esporte', (
      tester,
    ) async {
      await pumpOpening(tester, location: _level);
      await advance(tester, 1500);
      expect(
        find.text('Seu nível no esporte?', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('escolher escreve, fura, vibra uma vez e libera Continuar', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final haptics = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final harness =
          await pumpOpening(tester, location: _level, sport: 'padel');
      await advance(tester, 1500);
      final page = tester.state(find.byType(AthleteOnboardingOpeningPage));
      final motion = motionOf(tester);
      expect(motion.cut(OnboardingCredentialField.level), isNull);

      final rung = find.widgetWithText(OnboardingLevelRung, 'Avançado 1');
      await tester.tap(rung);
      await advance(tester, 1000);
      await tester.tap(rung);
      await advance(tester, 200);

      expect(haptics, ['HapticFeedbackType.lightImpact']);
      expect(
        harness.container.read(athleteOnboardingDraftProvider).level,
        'Avançado 1',
      );
      expect(motion.cut(OnboardingCredentialField.level), 1);
      expect(_credentialSaying('Nível: Avançado 1'), findsOneWidget);
      expect(
        tester.getSemantics(rung),
        isSemantics(
          label: 'Avançado 1. '
              'Nível alto, disputo torneios regionais com destaque.',
          isButton: true,
          isChecked: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );

      await tester.tap(find.text('Continuar'));
      await advance(tester, 1500);
      expect(harness.location, _profile);
      expect(tester.state(find.byType(AthleteOnboardingOpeningPage)), page);
      semantics.dispose();
    });
  });

  group('ir e voltar', () {
    final ways = <String, Future<void> Function(WidgetTester tester)>{
      'pelo botão': (tester) => tester.tap(find.bySemanticsLabel('Voltar')),
      'pelo sistema': (tester) async => tester.binding.handlePopRoute(),
    };
    for (final MapEntry(key: name, value: goBack) in ways.entries) {
      testWidgets('$name, passo a passo, com o rascunho inteiro', (
        tester,
      ) async {
        final harness = await pumpOpening(
          tester,
          location: _profile,
          sport: 'padel',
          level: 'Open',
        );
        await advance(tester, 1500);
        await tester.enterText(find.byType(TextField).first, 'Ana Lima');

        for (final previous in [
          _level,
          _sportStep,
          AppRoutes.athleteOnboardingWelcome,
        ]) {
          await goBack(tester);
          await advance(tester, 1500);
          expect(harness.location, previous);
        }

        await tester.tap(find.text('Começar'));
        await advance(tester, 1500);
        await tester.tap(find.text('Continuar'));
        await advance(tester, 1500);
        await tester.tap(find.text('Continuar'));
        await advance(tester, 1500);
        expect(harness.location, _profile);
        expect(find.text('Ana Lima').hitTestable(), findsOneWidget);
        final draft = harness.container.read(athleteOnboardingDraftProvider);
        expect(
          [draft.primarySportId, draft.level, draft.name],
          ['padel', 'Open', 'Ana Lima'],
        );
      });
    }
  });

  group('credencial ao vivo', () {
    testWidgets('o nome aparece enquanto digita e o apelido vira o principal', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpOpening(
        tester,
        location: _profile,
        accountName: null,
        sport: 'padel',
        level: 'Open',
      );
      await advance(tester, 1500);
      expect(_credentialSaying('Sua credencial começa aqui'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Beatriz Lima');
      await tester.pump();
      expect(_credentialSaying('Credencial de Beatriz Lima'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'Bia');
      await tester.pump();
      expect(_credentialSaying('Credencial de Bia Lima'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), '');
      await tester.pump();
      expect(_credentialSaying('Credencial de Beatriz Lima'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a foto escolhida aparece no disco e muda os textos', (
      tester,
    ) async {
      final harness = await pumpOpening(tester, location: _profile);
      await advance(tester, 1500);
      expect(find.text('Escolher'), findsOneWidget);
      expect(_hasPhoto(tester), isFalse);

      harness.container
          .read(athleteOnboardingDraftProvider.notifier)
          .setAvatar(bytes: onboardingPhoto(), contentType: 'image/png');
      await tester.pump();
      await loadCredentialPhoto(tester);
      expect(_hasPhoto(tester), isTrue);
      expect(find.text('Ajustar'), findsOneWidget);
      await advance(tester, 600);
      expect(motionOf(tester).photo, 1);
    });

    testWidgets('bytes que não abrem deixam a tela de pé', (tester) async {
      await pumpOpening(
        tester,
        location: _profile,
        prepare: (draft) => draft.setAvatar(
          bytes: Uint8List.fromList(const [1, 2, 3]),
          contentType: 'image/png',
        ),
      );
      await loadCredentialPhoto(tester);
      expect(_hasPhoto(tester), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('o disco é um botão que acompanha a credencial ao rolar', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpOpening(tester, location: _profile);
      await advance(tester, 1500);
      final disc = find.byType(OnboardingDiscButton);
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Escolher foto de perfil'),
        ),
        isSemantics(isButton: true, hasTapAction: true),
      );
      final open = tester.getSize(disc);

      await tester.drag(_form, const Offset(0, -400));
      await advance(tester, 600);
      expect(motionOf(tester).tuck, 1);
      expect(tester.getSize(disc).height, lessThan(open.height));
      expect(tester.getSize(disc).height, greaterThanOrEqualTo(48));
      semantics.dispose();
    });
  });

  group('validação', () {
    testWidgets('vazio: sobe até a foto e mostra todos os erros', (
      tester,
    ) async {
      final harness = await pumpOpening(tester, location: _profile);
      await advance(tester, 1500);
      await tester.drag(_form, const Offset(0, -900));
      await advance(tester, 600);
      await tester.tap(_submit);
      await advance(tester, 900);

      expect(
        find.text('Escolha uma foto pra concluir').hitTestable(),
        findsOneWidget,
      );
      for (final message in [
        'Informe seu nome',
        'Informe um WhatsApp válido com DDD',
        'Data inválida (dd/mm/aaaa)',
        'Selecione o gênero',
        'Selecione a cidade',
      ]) {
        expect(find.text(message), findsOneWidget, reason: message);
      }
      expect(harness.location, _profile);
    });

    final gaps = <String, (void Function(AthleteOnboardingDraftNotifier), String)>{
      'nome': ((draft) => draft.setName(''), 'Informe seu nome'),
      'WhatsApp': (
        (draft) => draft.setPhoneNumber('62'),
        'Informe um WhatsApp válido com DDD',
      ),
      'nascimento': (
        (draft) => draft.setBirthDate('01/01/1850'),
        'Data inválida (dd/mm/aaaa)',
      ),
      'cidade': ((draft) => draft.setCity(''), 'Selecione a cidade'),
    };
    for (final MapEntry(key: name, value: (empty, message)) in gaps.entries) {
      for (final reduceMotion in [false, true]) {
        testWidgets(
            'só $name errado: rola até ele '
            '(${reduceMotion ? 'sem' : 'com'} movimento)', (tester) async {
          await pumpOpening(
            tester,
            location: _profile,
            size: const Size(320, 568),
            safeArea: const FakeViewPadding(top: 20),
            reduceMotion: reduceMotion,
            prepare: (draft) {
              _withPhoto(draft);
              empty(draft);
            },
          );
          await advance(tester, 1500);
          await tester.tap(_submit);
          await advance(tester, 900);
          expect(find.text(message).hitTestable(), findsOneWidget);
        });
      }
    }
  });

  group('teclado', () {
    for (final (size, keyboard) in const [
      (Size(320, 568), 253.0),
      (Size(390, 844), 336.0),
      (Size(844, 390), 200.0),
    ]) {
      testWidgets(
          'o campo em uso fica inteiro à vista em '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        await pumpOpening(
          tester,
          location: _profile,
          size: size,
          safeArea: const FakeViewPadding(top: 20),
        );
        await advance(tester, 1500);
        final count = find.byType(TextField).evaluate().length;
        for (var i = 0; i < count; i++) {
          final field = find.byType(TextField).at(i);
          await tester.showKeyboard(field);
          setKeyboard(tester, keyboard);
          await advance(tester, 900);

          final rect = tester.getRect(field);
          final view = tester.getRect(_form);
          expect(rect.top, greaterThanOrEqualTo(view.top), reason: '$i');
          expect(rect.bottom, lessThanOrEqualTo(view.bottom), reason: '$i');
          expect(view.bottom, lessThan(size.height - keyboard));
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('envio', () {
    testWidgets('mostra a etapa, trava e, pronto, se despede sobre o destino', (
      tester,
    ) async {
      final upload = Completer<String>();
      final repository = FakeOnboardingRepository(upload: () => upload.future);
      final harness = await pumpOpening(
        tester,
        location: _profile,
        sport: 'padel',
        level: 'Open',
        prepare: _withPhoto,
        repository: repository,
      );
      await loadCredentialPhoto(tester);
      await advance(tester, 1500);
      await tester.tap(_submit);
      await advance(tester, 200);
      expect(find.textContaining('Enviando foto'), findsOneWidget);
      expect(
        tester
            .widget<OnboardingPrimaryButton>(
              find.widgetWithText(OnboardingPrimaryButton, 'Enviando foto…'),
            )
            .isBusy,
        isTrue,
      );

      upload.complete('https://cdn.test/a.jpg');
      await tester.pump();
      await tester.pump();
      expect(harness.location, AppRoutes.discover);
      expect(repository.saved.single.level, 'Open');

      await advance(tester, 500);
      expect(find.byType(AthleteOnboardingOpeningPage), findsNothing);
      expect(_hasPhoto(tester), isTrue);
      await advance(tester, 900);
      expect(_hasPhoto(tester), isFalse);
      expect(find.text('início').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await advance(tester, 300);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('com link pendente vai para ele', (tester) async {
      final harness = await pumpOpening(
        tester,
        location: _profile,
        sport: 'padel',
        level: 'Open',
        prepare: _withPhoto,
      );
      harness.container.read(pendingDeepLinkPathProvider.notifier).state =
          '/convite/abc';
      await advance(tester, 1500);
      await tester.tap(_submit);
      await advance(tester, 1500);
      expect(harness.location, '/convite/abc');
    });

    testWidgets('erro ao salvar: avisa, fica e deixa tentar de novo', (
      tester,
    ) async {
      final harness = await pumpOpening(
        tester,
        location: _profile,
        sport: 'padel',
        level: 'Open',
        prepare: _withPhoto,
        repository: FakeOnboardingRepository(
          save: () => Future.error(StateError('falhou')),
        ),
      );
      await advance(tester, 1500);
      await tester.tap(_submit);
      await advance(tester, 700);
      expect(harness.location, _profile);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(_submit, findsOneWidget);
      expect(
        motionOf(tester).cut(OnboardingCredentialField.profile),
        isNull,
      );
      await advance(tester, 6000, step: 100);
    });

    testWidgets('movimento reduzido: navega sem despedida', (tester) async {
      final harness = await pumpOpening(
        tester,
        location: _profile,
        sport: 'padel',
        level: 'Open',
        reduceMotion: true,
        prepare: _withPhoto,
      );
      await loadCredentialPhoto(tester);
      await advance(tester, 300);
      await tester.tap(_submit);
      await advance(tester, 600);
      expect(harness.location, AppRoutes.discover);
      expect(_hasPhoto(tester), isFalse);
    });
  });

  for (final location in [_level, _profile]) {
    testWidgets('parada, $location não pede quadro nenhum', (tester) async {
      await pumpOpening(tester, location: location, sport: 'padel');
      await advance(tester, 12000, step: 16);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('Sair encerra a sessão em $location', (tester) async {
      final harness = await pumpOpening(tester, location: location);
      await advance(tester, 1500);
      await tester.tap(find.byIcon(Icons.logout_rounded).hitTestable());
      await advance(tester, 600);
      expect(harness.signOuts, 1);
      expect(harness.location, AppRoutes.login);
    });
  }

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(360, 640), 1.3),
    (Size(390, 844), 1.6),
    (Size(430, 932), 1.0),
    (Size(568, 320), 1.3),
    (Size(844, 390), 2.0),
    (Size(1024, 1366), 1.3),
  ]) {
    testWidgets(
        'cabem em ${size.width.toInt()}x${size.height.toInt()} '
        'com letra $scale', (tester) async {
      await pumpOpening(
        tester,
        location: _level,
        sport: 'beach_volleyball',
        size: size,
        safeArea: const FakeViewPadding(top: 20),
        textScale: scale,
        reduceMotion: true,
      );
      await advance(tester, 300);
      final last = find.byType(OnboardingLevelRung).last;
      await tester.ensureVisible(last);
      await tester.pump();
      expect(tester.getSize(last).height, greaterThanOrEqualTo(48));
      await tester.tap(last);
      await advance(tester, 300);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Continuar'));
      await advance(tester, 300);
      await tester.tap(_submit.hitTestable());
      await advance(tester, 300);
      await tester.ensureVisible(find.byType(TextField).last);
      await advance(tester, 300);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('alvos de toque passam nas diretrizes', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      for (final location in [_level, _profile]) {
        await pumpOpening(
          tester,
          location: location,
          mode: mode,
          sport: 'padel',
        );
        await advance(tester, 1500);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
    semantics.dispose();
  });

  testWidgets('Tab percorre os campos na ordem da tela', (tester) async {
    await pumpOpening(tester, location: _profile);
    await advance(tester, 1500);
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await advance(tester, 300);
    final nickname = find.byType(TextField).at(1);
    expect(
      find.descendant(
        of: nickname,
        matching: find.byWidgetPredicate(
          (w) => w is EditableText && w.focusNode.hasFocus,
        ),
      ),
      findsOneWidget,
    );
  });

  test('textos sobre campos e degraus passam de 4,5:1', () {
    for (final brightness in Brightness.values) {
      final tones = OnboardingCredentialTones.of(brightness);
      for (final (name, ink, ground) in [
        ('nome no campo', tones.palette.text, tones.field),
        ('rótulo no campo', tones.palette.textSoft, tones.field),
        ('dica no campo', tones.hintText, tones.field),
        ('erro no campo', tones.danger, tones.field),
        ('erro no fundo', tones.danger, tones.palette.canvas),
        ('ação no campo', tones.accentText, tones.field),
        ('nome no degrau', tones.palette.text, tones.step),
        ('frase no degrau', tones.palette.textSoft, tones.step),
        ('nome no aceso', tones.palette.text, tones.climbed),
        ('frase no aceso', tones.palette.textSoft, tones.climbed),
      ]) {
        expect(
          _contrast(ink, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$name em ${brightness.name}',
        );
      }
    }
  });
}
