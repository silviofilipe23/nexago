import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_providers.dart';
import 'package:nexago_app/features/auth/presentation/account_created/account_created_look.dart';

import 'account_created_test_support.dart';

final Finder _primary = find.byKey(const Key('account-created-primary'));
final Finder _later = find.byKey(const Key('account-created-later'));

double _opacityOf(WidgetTester tester, Finder finder) => tester
    .widgetList<Opacity>(
      find.ancestor(of: finder, matching: find.byType(Opacity)),
    )
    .fold(1, (total, widget) => total * widget.opacity);

List<String> _recordHaptics(WidgetTester tester) {
  final haptics = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add('${call.arguments}');
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return haptics;
}

void main() {
  setUpAll(loadAccountCreatedFonts);

  group('conteúdo', () {
    testWidgets('mostra a confirmação, o e-mail da sessão e os três passos',
        (tester) async {
      await pumpAccountCreated(tester);

      expect(find.bySemanticsLabel('Conta criada!'), findsOneWidget);
      expect(find.text('Enviamos a confirmação para'), findsOneWidget);
      expect(find.text('marina@email.com'), findsOneWidget);
      for (final step in AccountCreatedStep.values) {
        expect(find.text(step.label), findsOneWidget);
      }
      expect(find.textContaining('confirmado'), findsNothing);
    });

    for (final email in [null, '', '  ']) {
      testWidgets('sem e-mail na sessão ("$email") não inventa endereço',
          (tester) async {
        await pumpAccountCreated(tester, email: email);

        expect(find.text('o e-mail da sua conta'), findsOneWidget);
        expect(find.textContaining('@'), findsNothing);
      });
    }

    testWidgets('e-mail longo termina em reticências numa linha',
        (tester) async {
      const email =
          'maximiliano.albuquerque.vasconcellos@departamento.empresa.com.br';
      await pumpAccountCreated(tester, email: email);

      final text = tester.widget<Text>(find.text(email));
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.maxLines, 1);
      expect(tester.getSize(find.text(email)).height, lessThan(24));
      expect(tester.getRect(find.text(email)).right, lessThan(phone.width));
    });

    testWidgets('é igual no tema claro e usa ícones claros na barra de status',
        (tester) async {
      await pumpAccountCreated(tester, mode: ThemeMode.light);

      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AccountCreatedLook.ground,
      );
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );
      expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.dark);
    }, variant: TargetPlatformVariant.mobile());
  });

  group('folha', () {
    testWidgets('toque na pega abre e recolhe, com um haptic por encaixe',
        (tester) async {
      final haptics = _recordHaptics(tester);
      await pumpAccountCreated(tester);
      final resting = sheetTop(tester);
      final note = find.textContaining('spam');
      expect(_opacityOf(tester, note), 0);

      await tapGrab(tester);
      expect(sheetTop(tester), lessThan(resting - 150));
      expect(_opacityOf(tester, note), 1);
      expect(haptics, ['HapticFeedbackType.selectionClick']);

      await tapGrab(tester);
      expect(sheetTop(tester), closeTo(resting, 0.5));
      expect(haptics, hasLength(2));
    });

    testWidgets('segue o dedo e volta quando o arraste é curto',
        (tester) async {
      await pumpAccountCreated(tester);
      final resting = sheetTop(tester);

      final finger = await tester.startGesture(Offset(195, resting + 60));
      await finger.moveBy(const Offset(0, -20));
      await finger.moveBy(const Offset(0, -30));
      await tester.pump();
      expect(sheetTop(tester), closeTo(resting - 30, 20));
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await advanceFrames(tester, 900);
      expect(sheetTop(tester), closeTo(resting, 0.5));
    });

    testWidgets('um impulso curto para cima abre; para baixo recolhe',
        (tester) async {
      await pumpAccountCreated(tester);
      final resting = sheetTop(tester);

      await tester.flingFrom(
        Offset(195, resting + 60),
        const Offset(0, -50),
        1200,
      );
      await advanceFrames(tester, 1000);
      final open = sheetTop(tester);
      expect(open, lessThan(resting - 150));

      await tester.flingFrom(Offset(195, open + 60), const Offset(0, 50), 1200);
      await advanceFrames(tester, 1000);
      expect(sheetTop(tester), closeTo(resting, 0.5));
    });

    testWidgets('resiste além dos dois encaixes e volta', (tester) async {
      await pumpAccountCreated(tester);
      final resting = sheetTop(tester);

      Future<double> pulled(Offset from, double dy) async {
        final finger = await tester.startGesture(from);
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(Offset(0, dy / 10));
        }
        await tester.pump();
        final top = sheetTop(tester);
        await finger.up();
        await advanceFrames(tester, 1200);
        return top;
      }

      final below = await pulled(Offset(195, resting + 60), 200);
      expect(below, inExclusiveRange(resting + 10, resting + 130));
      expect(sheetTop(tester), closeTo(resting, 0.5));

      await tapGrab(tester);
      final open = sheetTop(tester);
      final above = await pulled(Offset(195, open + 60), -200);
      expect(above, inExclusiveRange(open - 130, open - 10));
      expect(sheetTop(tester), closeTo(open, 0.5));
    });

    testWidgets('pode ser agarrada no meio do caminho', (tester) async {
      await pumpAccountCreated(tester);
      await tester.tapAt(tester.getTopLeft(grab) + const Offset(120, 12));
      await advanceFrames(tester, 100);

      final finger =
          await tester.startGesture(Offset(195, sheetTop(tester) + 60));
      await tester.pump();
      final held = sheetTop(tester);
      await advanceFrames(tester, 400);
      expect(sheetTop(tester), closeTo(held, 0.5));

      await finger.up();
      await advanceFrames(tester, 900);
      expect(sheetTop(tester), isNot(closeTo(held, 1)));
    });

    testWidgets('o arraste que começa no botão move a folha sem tocar nele',
        (tester) async {
      final h = await pumpAccountCreated(tester);
      final resting = sheetTop(tester);

      await tester.fling(_primary, const Offset(0, -120), 1500);
      await advanceFrames(tester, 1000);

      expect(sheetTop(tester), lessThan(resting - 150));
      expect(h.location, contains(AppRoutes.register));
    });

    testWidgets('a foto acima da folha não move a folha', (tester) async {
      await pumpAccountCreated(tester);
      final resting = sheetTop(tester);

      final title = find.text('Conta');
      final before = tester.getTopLeft(title);
      final finger = await tester.startGesture(const Offset(300, 420));
      await finger.moveBy(const Offset(-30, 0));
      await finger.moveBy(const Offset(-80, -40));
      await tester.pump();
      expect(sheetTop(tester), resting);
      expect(tester.getTopLeft(title).dx, greaterThan(before.dx));

      await finger.up();
      await advanceFrames(tester, 2500);
      expect(tester.getTopLeft(title), before);
    });
  });

  group('ações', () {
    testWidgets('completar perfil zera o rascunho e vai direto ao esporte',
        (tester) async {
      final h = await pumpAccountCreated(tester);
      h.container
          .read(athleteOnboardingDraftProvider.notifier)
          .setPrimarySport('tennis');

      await tester.tap(_primary);
      await tester.pumpAndSettle();

      expect(h.location, AppRoutes.athleteOnboardingPrimarySport);
      expect(h.draft.primarySportId, isNull);
    });

    testWidgets('entrar depois mostra que está saindo e vai ao login',
        (tester) async {
      final signedOut = Completer<void>();
      var calls = 0;
      final h = await pumpAccountCreated(
        tester,
        signOut: () {
          calls++;
          return signedOut.future;
        },
      );

      await tester.tap(_later);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Saindo…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(_later);
      await tester.tap(_primary);
      await tester.pump();
      expect(calls, 1);
      expect(h.location, contains(AppRoutes.register));

      signedOut.complete();
      await tester.pumpAndSettle();
      expect(h.location, AppRoutes.login);
    });

    testWidgets('se sair falhar, os botões voltam', (tester) async {
      final h = await pumpAccountCreated(
        tester,
        signOut: () => Future<void>.error(Exception('sem rede')),
      );

      await tester.tap(_later);
      await tester.pump();
      await tester.pump();

      expect(find.text('Entrar depois'), findsOneWidget);
      expect(h.location, contains(AppRoutes.register));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });
  });

  group('movimento', () {
    testWidgets('a entrada parte do escuro e termina no repouso',
        (tester) async {
      await pumpAccountCreated(tester, settled: false);
      final hidden = sheetTop(tester);
      expect(hidden, greaterThanOrEqualTo(phone.height));

      await finishEntrance(tester);
      expect(sheetTop(tester), lessThan(phone.height * 0.7));
    });

    testWidgets('a entrada espera o portão que cobre a tela', (tester) async {
      final profile = StreamController<AthleteProfile?>();
      addTearDown(profile.close);
      await pumpAccountCreated(
        tester,
        profile: profile.stream,
        settled: false,
      );
      await advanceFrames(tester, 2000);
      expect(sheetTop(tester), greaterThanOrEqualTo(phone.height));

      profile.add(null);
      await tester.pump();
      await tester.pump();
      await finishEntrance(tester);
      final resting = sheetTop(tester);
      expect(resting, lessThan(phone.height * 0.7));

      // Tocada uma vez: o perfil mudar de novo não a repete.
      profile.add(null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(sheetTop(tester), resting);
    });

    testWidgets('o sol respira e descansa: a tela assenta sozinha',
        (tester) async {
      await pumpAccountCreated(tester);
      expect(tester.binding.hasScheduledFrame, isTrue);

      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('em segundo plano não pede quadros', (tester) async {
      await pumpAccountCreated(tester);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      addTearDown(() {
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      });
      await tester.pump(const Duration(milliseconds: 16));

      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('movimento reduzido: estado final direto, sem animação',
        (tester) async {
      await pumpAccountCreated(tester, reduceMotion: true, settled: false);
      expect(tester.binding.hasScheduledFrame, isFalse);
      final resting = sheetTop(tester);
      expect(resting, lessThan(phone.height * 0.7));

      await tester.tapAt(tester.getTopLeft(grab) + const Offset(120, 12));
      await tester.pump();
      expect(sheetTop(tester), lessThan(resting - 150));
      expect(tester.binding.hasScheduledFrame, isFalse);
      // O descarte dos providers lidos por fora fica num timer zero.
      await tester.pump(const Duration(milliseconds: 1));
    });
  });

  group('acessibilidade', () {
    testWidgets('título é cabeçalho, pega diz o estado e alvos têm 48',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAccountCreated(tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Conta criada!')),
        isSemantics(isHeader: true),
      );
      expect(
        tester.getSemantics(grab),
        isSemantics(
          label: AccountCreatedCopy.expand,
          isButton: true,
          hasExpandedState: true,
          isExpanded: false,
          hasTapAction: true,
        ),
      );
      expect(
        find.bySemanticsLabel(
          'Passo 2: Nível. Como você joga hoje.',
        ),
        findsOneWidget,
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      tester.semantics.tap(find.semantics.byLabel(AccountCreatedCopy.expand));
      await advanceFrames(tester, 700);
      expect(
        tester.getSemantics(grab),
        isSemantics(label: AccountCreatedCopy.collapse, isExpanded: true),
      );
      semantics.dispose();
    });
  });

  group('tamanhos', () {
    for (final size in const [
      Size(320, 568),
      Size(360, 640),
      Size(390, 844),
      Size(430, 932),
      Size(1024, 1366),
      Size(844, 390),
    ]) {
      for (final scale in const [1.0, 1.3, 2.0, 3.1]) {
        testWidgets(
            '${size.width.toInt()}x${size.height.toInt()} com letra $scale: '
            'sem estouro, botões na tela e tudo ao alcance', (tester) async {
          await pumpAccountCreated(
            tester,
            size: size,
            textScale: scale,
            safeArea: const FakeViewPadding(top: 24, bottom: 16),
          );
          final screen = Offset.zero & size;
          bool inside(Finder finder) {
            final rect = tester.getRect(finder);
            return screen.contains(rect.topLeft) &&
                rect.right <= size.width &&
                rect.bottom <= size.height;
          }

          expect(tester.takeException(), isNull);
          expect(inside(_primary), isTrue);
          expect(inside(_later), isTrue);
          expect(tester.getSize(_later).height, greaterThanOrEqualTo(48));

          await tapGrab(tester);
          await tester.dragFrom(
            tester.getTopLeft(grab) + const Offset(150, 40),
            const Offset(0, -2000),
          );
          await advanceFrames(tester, 1200);
          final last = find.text(AccountCreatedStep.profile.detail);
          expect(
            tester.getRect(last).bottom,
            lessThanOrEqualTo(tester.getRect(_primary).top),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
