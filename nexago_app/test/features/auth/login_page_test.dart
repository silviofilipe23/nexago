import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/auth/domain/credential_pose.dart';
import 'package:nexago_app/features/auth/login_page.dart';
import 'package:nexago_app/features/auth/presentation/widgets/auth_loading_credential/credential_arrival.dart';
import 'package:nexago_app/features/auth/presentation/widgets/auth_loading_credential/credential_view.dart';

import '../athlete/onboarding/onboarding_opening_test_support.dart'
    show loadOpeningFonts;
import 'auth_loading_test_support.dart';
import 'login_credential_test_support.dart';

const _unknown = 'Não foi possível entrar. Tente novamente.';
const _googleUnknown = 'Não foi possível entrar com Google. Tente novamente.';

String _passwordText(WidgetTester tester) =>
    tester.widget<TextField>(passwordField).controller?.text ?? '';

bool _hasFocus(WidgetTester tester, Finder field) =>
    tester.widget<TextField>(field).focusNode?.hasFocus ?? false;

bool _isLive(WidgetTester tester, String text) => tester
    .widgetList<Semantics>(
      find.ancestor(of: find.textContaining(text), matching: find.byType(Semantics)),
    )
    .any((node) => node.properties.liveRegion ?? false);

void main() {
  setUpAll(loadOpeningFonts);

  Future<LoginHarness> openFilled(
    WidgetTester tester, {
    Future<UserCredential> Function()? onPassword,
    String email = 'bia@email.com',
    String password = 'segredo',
  }) async {
    final login = await pumpLogin(tester, onPassword: onPassword);
    await settleCover(tester);
    await openLoginForm(tester);
    await fillLogin(tester, email: email, password: password);
    return login;
  }

  group('capa', () {
    testWidgets('abre os campos pelo botão, com o foco no e-mail',
        (tester) async {
      await pumpLogin(tester);
      await settleCover(tester);
      expect(emailField.hitTestable(), findsNothing);

      await openLoginForm(tester);

      expect(emailField.hitTestable(), findsOneWidget);
      expect(_hasFocus(tester, emailField), isTrue);
      await unmountLoadingPage(tester);
    });

    testWidgets('abre os campos puxando a credencial', (tester) async {
      await pumpLogin(tester);
      await settleCover(tester);

      final gesture = await dragCredential(tester, const Offset(0, 120));
      expect(find.text('Solte para preencher'), findsOneWidget);
      await gesture.up();
      await advance(tester, 1000);

      expect(loginMotionOf(tester).isOpen, isTrue);
      await unmountLoadingPage(tester);
    });

    testWidgets('jogar de lado abre o cadastro', (tester) async {
      final login = await pumpLogin(tester);
      await settleCover(tester);

      final gesture = await dragCredential(tester, const Offset(150, 4));
      expect(find.text('Solte para criar conta'), findsOneWidget);
      await gesture.up();
      await advance(tester, 900);

      expect(login.location, AppRoutes.register);
      await unmountLoadingPage(tester);
    });

    testWidgets('arrasto curto não abre nada', (tester) async {
      final login = await pumpLogin(tester);
      await settleCover(tester);

      for (final by in const [Offset(50, 0), Offset(0, 40)]) {
        final gesture = await dragCredential(tester, by);
        await gesture.up();
        await advance(tester, 1500);
      }

      expect(login.location, AppRoutes.login);
      expect(loginMotionOf(tester).isOpen, isFalse);
      await unmountLoadingPage(tester);
    });

    testWidgets('Criar conta faz o mesmo que o gesto', (tester) async {
      final login = await pumpLogin(tester);
      await settleCover(tester);

      await tester.tap(find.text('Criar conta'));
      await advance(tester, 1200);

      expect(login.location, AppRoutes.register);
      await unmountLoadingPage(tester);
    });

    testWidgets('o relógio dorme com a credencial parada', (tester) async {
      await pumpLogin(tester);
      await advance(tester, 12000);

      expect(loginControllerOf(tester).isRunning, isFalse);
      await unmountLoadingPage(tester);
    });
  });

  group('campos', () {
    testWidgets('vazios: diz o que falta e não envia', (tester) async {
      final login = await pumpLogin(tester);
      await settleCover(tester);
      await openLoginForm(tester);

      await tester.tap(enterButton);
      await advance(tester, 800);

      expect(find.text('Informe o e-mail'), findsOneWidget);
      expect(find.text('Informe a senha'), findsOneWidget);
      expect(_isLive(tester, 'Informe o e-mail'), isTrue);
      expect(login.auth.sent, isEmpty);
      await unmountLoadingPage(tester);
    });

    testWidgets('e-mail torto: avisa, e escrever tira o aviso',
        (tester) async {
      final login = await openFilled(tester, email: 'bia@');

      await tester.tap(enterButton);
      await advance(tester, 800);
      expect(find.text('E-mail inválido'), findsOneWidget);
      expect(login.auth.sent, isEmpty);

      await tester.enterText(emailField, 'bia@e');
      await tester.pump();
      expect(find.text('E-mail inválido'), findsNothing);
      await unmountLoadingPage(tester);
    });

    testWidgets('o teclado do sistema passa do e-mail à senha e envia',
        (tester) async {
      final pending = Completer<UserCredential>();
      final login =
          await openFilled(tester, onPassword: () => pending.future);

      await tester.showKeyboard(emailField);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(_hasFocus(tester, passwordField), isTrue);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(login.auth.sent, [('bia@email.com', 'segredo')]);
      await unmountLoadingPage(tester);
    });

    testWidgets('puxar a credencial preenchida envia', (tester) async {
      final pending = Completer<UserCredential>();
      final login =
          await openFilled(tester, onPassword: () => pending.future);

      final gesture = await dragCredential(
        tester,
        const Offset(0, 130),
        from: tester.getCenter(emailField) - const Offset(0, 60),
      );
      expect(find.text('Solte para entrar'), findsOneWidget);
      await gesture.up();
      await tester.pump();

      expect(login.auth.sent, hasLength(1));
      await unmountLoadingPage(tester);
    });

    testWidgets('mostra e esconde a senha', (tester) async {
      await openFilled(tester);
      expect(tester.widget<TextField>(passwordField).obscureText, isTrue);

      await tester.tap(find.byTooltip('Mostrar senha'));
      await tester.pump();
      expect(tester.widget<TextField>(passwordField).obscureText, isFalse);

      await tester.tap(find.byTooltip('Ocultar senha'));
      await tester.pump();
      expect(tester.widget<TextField>(passwordField).obscureText, isTrue);
      await unmountLoadingPage(tester);
    });

    testWidgets('o sistema sabe preencher e-mail e senha', (tester) async {
      await openFilled(tester);

      expect(find.byType(AutofillGroup), findsOneWidget);
      expect(
        tester.widget<TextField>(emailField).autofillHints,
        containsAll([AutofillHints.email, AutofillHints.username]),
      );
      expect(
        tester.widget<TextField>(passwordField).autofillHints,
        [AutofillHints.password],
      );
      await unmountLoadingPage(tester);
    });

    testWidgets('Esqueceu a senha abre a recuperação', (tester) async {
      await openFilled(tester);

      await tester.tap(find.text('Esqueceu a senha?'));
      await tester.pumpAndSettle();

      expect(find.text('recuperar'), findsOneWidget);
      await unmountLoadingPage(tester);
    });

    testWidgets('voltar fecha os campos e fica no login', (tester) async {
      final login = await openFilled(tester);

      await tester.binding.handlePopRoute();
      await advance(tester, 1000);
      expect(loginMotionOf(tester).isOpen, isFalse);
      expect(login.location, AppRoutes.login);

      setLoginKeyboard(tester, 0);
      await openLoginForm(tester);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await advance(tester, 1000);
      expect(loginMotionOf(tester).isOpen, isFalse);
      await unmountLoadingPage(tester);
    });
  });

  group('login recusado', () {
    testWidgets('a senha fica, o erro vai para ela e o foco também',
        (tester) async {
      await openFilled(tester, onPassword: refusing('invalid-credential'));

      await tester.tap(enterButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(loginMotionOf(tester).shake.abs(), greaterThan(1));
      await advance(tester, 1000);

      const message = 'Credenciais inválidas. Verifique e-mail e senha.';
      expect(loginMessagesOf(tester).password, message);
      expect(find.textContaining(message), findsOneWidget);
      expect(_passwordText(tester), 'segredo');
      expect(_hasFocus(tester, passwordField), isTrue);
      expect(find.byType(SnackBar), findsNothing);
      await unmountLoadingPage(tester);
    });

    testWidgets('e-mail sem conta: o erro e o foco vão para o e-mail',
        (tester) async {
      await openFilled(tester, onPassword: refusing('user-not-found'));

      await tester.tap(enterButton);
      await advance(tester, 800);

      expect(
        loginMessagesOf(tester).email,
        'Não encontramos uma conta com este e-mail.',
      );
      expect(_hasFocus(tester, emailField), isTrue);
      await unmountLoadingPage(tester);
    });

    for (final (code, message) in const [
      ('network-request-failed', 'Falha de rede. Verifique sua conexão.'),
      (
        'too-many-requests',
        'Muitas tentativas. Tente novamente mais tarde.'
      ),
      ('user-disabled', 'Esta conta foi desativada.'),
    ]) {
      testWidgets('$code aparece na credencial e é anunciado',
          (tester) async {
        await openFilled(tester, onPassword: refusing(code));

        await tester.tap(enterButton);
        await advance(tester, 800);

        expect(loginMessagesOf(tester).failure, message);
        expect(find.textContaining(message).hitTestable(), findsOneWidget);
        expect(_isLive(tester, message), isTrue);
        expect(find.byType(SnackBar), findsNothing);
        await unmountLoadingPage(tester);
      });
    }

    testWidgets('erro cru nunca chega à tela', (tester) async {
      for (final refusal in [
        refusing('internal-error', 'An internal error has occurred.'),
        () async => throw StateError('Bad state'),
      ]) {
        await openFilled(tester, onPassword: refusal);
        await tester.tap(enterButton);
        await advance(tester, 800);

        expect(loginMessagesOf(tester).failure, _unknown);
        expect(find.textContaining('internal'), findsNothing);
        expect(find.textContaining('Bad state'), findsNothing);
        await unmountLoadingPage(tester);
      }
    });

    testWidgets('depois de recusar, dá para tentar de novo', (tester) async {
      final login = await openFilled(
        tester,
        onPassword: refusing('wrong-password'),
      );
      await tester.tap(enterButton);
      await advance(tester, 800);

      login.auth.onPassword = null;
      await tester.enterText(passwordField, 'segredo2');
      await tester.tap(enterButton);
      await advance(tester, 300);

      expect(login.auth.sent, hasLength(2));
      expect(login.analytics.logins, ['password']);
      await unmountLoadingPage(tester);
    });
  });

  group('um envio por vez', () {
    testWidgets('toque duplo, teclado e gesto mandam um só', (tester) async {
      final pending = Completer<UserCredential>();
      final login =
          await openFilled(tester, onPassword: () => pending.future);

      await tester.tap(enterButton);
      await tester.tap(enterButton);
      await tester.pump();
      expect(find.text('Entrando…'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      final gesture = await dragCredential(
        tester,
        const Offset(0, 130),
        from: tester.getCenter(emailField) - const Offset(0, 60),
      );
      await gesture.up();
      await tester.binding.handlePopRoute();
      await advance(tester, 400);

      expect(login.auth.sent, hasLength(1));
      expect(loginMotionOf(tester).isOpen, isTrue);
      await unmountLoadingPage(tester);
    });

    testWidgets('com o Google em curso o resto trava', (tester) async {
      final pending = Completer<UserCredential?>();
      final login = await pumpLogin(tester, onGoogle: () => pending.future);
      await settleCover(tester);

      await tester.tap(find.text('Continuar com Google'));
      await tester.pump();
      await tester.tap(find.text('Continuar com Google'));
      await tester.tap(find.text('Entrar com e-mail'));
      await tester.tap(find.text('Criar conta'));
      final gesture = await dragCredential(tester, const Offset(150, 0));
      await gesture.up();
      await advance(tester, 800);

      expect(login.auth.googleCalls, 1);
      expect(loginMotionOf(tester).isOpen, isFalse);
      expect(login.location, AppRoutes.login);
      await unmountLoadingPage(tester);
    });
  });

  group('Google', () {
    testWidgets('entra e vai para o carregamento', (tester) async {
      final login = await pumpLogin(tester);
      await settleCover(tester);

      await tester.tap(find.text('Continuar com Google'));
      await advance(tester, 500);

      expect(login.location, AppRoutes.authLoading);
      expect(login.analytics.logins, ['google']);
      await unmountLoadingPage(tester);
    });

    testWidgets('cancelado, volta em silêncio', (tester) async {
      final login = await pumpLogin(tester, onGoogle: () async => null);
      await settleCover(tester);

      await tester.tap(find.text('Continuar com Google'));
      await advance(tester, 500);

      expect(find.text('Preencha a credencial para entrar.'), findsOneWidget);
      expect(login.analytics.logins, isEmpty);
      await tester.tap(find.text('Entrar com e-mail'));
      await advance(tester, 300);
      expect(loginMotionOf(tester).isOpen, isTrue);
      await unmountLoadingPage(tester);
    });

    for (final (name, refusal, message) in <(
      String,
      Future<UserCredential?> Function(),
      String
    )>[
      (
        'sem rede',
        refusing('network-request-failed'),
        'Falha de rede. Verifique sua conexão.'
      ),
      (
        'erro cru',
        () async => throw StateError('PlatformException(sign_in_failed)'),
        _googleUnknown
      ),
      (
        'código sem tradução',
        refusing('account-exists', 'An account already exists'),
        _googleUnknown
      ),
    ]) {
      testWidgets('falha ($name) é dita na capa', (tester) async {
        await pumpLogin(tester, onGoogle: refusal);
        await settleCover(tester);
        final title = tester.getTopLeft(find.text('Quem vai jogar?'));

        await tester.tap(find.text('Continuar com Google'));
        await advance(tester, 800);

        expect(find.text(message), findsOneWidget);
        expect(tester.getTopLeft(find.text('Quem vai jogar?')), title);
        expect(_isLive(tester, message), isTrue);
        expect(find.byType(SnackBar), findsNothing);
        await unmountLoadingPage(tester);
      });
    }
  });

  group('a ida para o carregamento', () {
    testWidgets('o login entra, anota e salva a senha só no sucesso',
        (tester) async {
      final login = await openFilled(tester);
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        (call) async {
          if (call.method == 'TextInput.finishAutofillContext') {
            calls.add('${call.arguments}');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.textInput, null),
      );

      await tester.tap(enterButton);
      await advance(tester, 400);

      expect(login.location, AppRoutes.authLoading);
      expect(login.analytics.logins, ['password']);
      expect(calls.first, 'true');
      await unmountLoadingPage(tester);
    });

    testWidgets('uma credencial só em cena, do login ao carregamento',
        (tester) async {
      await openFilled(tester);
      await tester.tap(enterButton);

      var hasFlown = false;
      for (var t = 0; t < 1500; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        hasFlown = hasFlown || CredentialArrival.inFlight.value;
        expect(
          find.byType(CredentialView).evaluate().length,
          lessThanOrEqualTo(1),
          reason: 'aos $t ms',
        );
      }

      expect(hasFlown, isTrue);
      expect(CredentialArrival.inFlight.value, isFalse);
      expect(find.byType(CredentialView), findsOneWidget);
      await unmountLoadingPage(tester);
    });

    testWidgets('a peça pousa onde a do carregamento está', (tester) async {
      await openFilled(tester);
      await tester.tap(enterButton);
      List<Offset> at() {
        final view =
            tester.renderObject<RenderBox>(find.byType(CredentialView));
        final corners = CredentialStage.card;
        return [
          for (final corner in [
            corners.topLeft,
            corners.topRight,
            corners.bottomLeft,
            corners.bottomRight,
          ])
            MatrixUtils.transformPoint(view.getTransformTo(null), corner),
        ];
      }

      while (!CredentialArrival.inFlight.value) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      var last = <Offset>[];
      for (var t = 0; t < 2000 && CredentialArrival.inFlight.value; t += 10) {
        if (find.byType(CredentialView).evaluate().isNotEmpty) last = at();
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pump();

      final landed = at();
      expect(last, hasLength(4));
      for (var i = 0; i < 4; i++) {
        expect((last[i] - landed[i]).distance, lessThan(1));
      }
      await unmountLoadingPage(tester);
    });

    testWidgets('sem ninguém para receber, a credencial volta ao login',
        (tester) async {
      final login = await pumpLogin(tester, staysOnLogin: true);
      await settleCover(tester);
      await openLoginForm(tester);
      await fillLogin(tester);

      await tester.tap(enterButton);
      await advance(tester, loginGivesUpMs);

      expect(login.location, AppRoutes.login);
      expect(CredentialArrival.inFlight.value, isFalse);
      expect(loginMessagesOf(tester).failure, _unknown);
      expect(enterButton.hitTestable(), findsOneWidget);
      await unmountLoadingPage(tester);
    });

    testWidgets('desmontada no ar, não prende o carregamento', (tester) async {
      await openFilled(tester);
      await tester.tap(enterButton);
      await advance(tester, 100);
      expect(CredentialArrival.inFlight.value, isTrue);

      await unmountLoadingPage(tester);

      expect(CredentialArrival.inFlight.value, isFalse);
    });
  });

  group('reduzir movimento', () {
    testWidgets('abre, entra e troca de tela sem voo', (tester) async {
      final login = await pumpLogin(tester, reduceMotion: true);
      await tester.pump();

      await tester.tap(find.text('Entrar com e-mail'));
      await tester.pump();
      await tester.pump();
      expect(loginMotionOf(tester).open, 1);

      await fillLogin(tester);
      await tester.tap(enterButton);
      await tester.pump();
      expect(CredentialArrival.inFlight.value, isFalse);
      await advance(tester, 400);
      expect(login.location, AppRoutes.authLoading);
      await unmountLoadingPage(tester);
    });

    testWidgets('se o router não sair do login, a tela volta a servir',
        (tester) async {
      await pumpLogin(tester, reduceMotion: true, staysOnLogin: true);
      await tester.pump();
      await tester.tap(find.text('Entrar com e-mail'));
      await advance(tester, 40);
      await fillLogin(tester);

      await tester.tap(enterButton);
      await advance(tester, loginGivesUpMs);

      expect(loginMessagesOf(tester).failure, _unknown);
      expect(enterButton.hitTestable(), findsOneWidget);
      await unmountLoadingPage(tester);
    });

    testWidgets('Criar conta vai direto', (tester) async {
      final login = await pumpLogin(tester, reduceMotion: true);
      await tester.pump();

      await tester.tap(find.text('Criar conta'));
      await advance(tester, 60);

      expect(login.location, AppRoutes.register);
      await unmountLoadingPage(tester);
    });
  });

  group('cabe', () {
    for (final (size, keyboard, scale) in const [
      (Size(320, 568), 253.0, 1.0),
      (Size(320, 568), 253.0, 2.0),
      (Size(390, 844), 336.0, 2.0),
      (Size(844, 390), 200.0, 1.0),
      (Size(844, 390), 200.0, 2.0),
      (Size(1024, 1366), 410.0, 1.3),
    ]) {
      testWidgets(
        '${size.width.toInt()}×${size.height.toInt()} com a letra em $scale',
        (tester) async {
          await pumpLogin(
            tester,
            size: size,
            safeArea: const FakeViewPadding(top: 20),
            textScale: scale,
            onPassword: refusing('invalid-credential'),
          );
          await settleCover(tester);
          for (final label in const [
            'Entrar com e-mail',
            'Continuar com Google',
            'Criar conta',
          ]) {
            expect(find.text(label).hitTestable(), findsOneWidget);
          }

          await openLoginForm(tester, keyboard: keyboard);
          await fillLogin(tester);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await advance(tester, 1000);

          final visible = size.height - keyboard;
          final error = find.textContaining('Credenciais inválidas');
          expect(tester.getTopLeft(error).dy, greaterThanOrEqualTo(0));
          expect(tester.getBottomLeft(error).dy, lessThan(visible));

          await tester.ensureVisible(enterButton);
          await tester.pump();
          expect(tester.getBottomLeft(enterButton).dy, lessThan(visible));
          expect(enterButton.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
          await unmountLoadingPage(tester);
        },
      );
    }

    testWidgets('os alvos de toque têm 48', (tester) async {
      await pumpLogin(tester, size: const Size(320, 568));
      await settleCover(tester);
      await openLoginForm(tester, keyboard: 253);

      Size onScreen(Finder finder) => tester.getRect(finder).size;
      for (final finder in [
        find.widgetWithIcon(IconButton, Icons.visibility_outlined),
        find.ancestor(
          of: find.text('Esqueceu a senha?'),
          matching: find.byType(InkWell),
        ),
      ]) {
        expect(onScreen(finder).height, greaterThanOrEqualTo(47.9));
        expect(onScreen(finder).width, greaterThanOrEqualTo(47.9));
      }
      await unmountLoadingPage(tester);
    });
  });

  testWidgets('sair do login no meio do envio não quebra', (tester) async {
    final pending = Completer<UserCredential>();
    await openFilled(tester, onPassword: () => pending.future);
    await tester.tap(enterButton);
    await tester.pump();

    await unmountLoadingPage(tester);
    pending.completeError(FirebaseAuthException(code: 'wrong-password'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(LoginPage), findsNothing);
  });
}
