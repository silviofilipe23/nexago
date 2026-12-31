import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/ui/toast/app_toast_controller.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/onboarding_credential_motion.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_handle.dart';
import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';
import 'package:nexago_app/features/auth/presentation/widgets/auth_loading_credential/credential_handoff.dart';
import 'package:nexago_app/features/auth/presentation/widgets/auth_loading_credential/credential_screen.dart';
import 'package:nexago_app/features/auth/presentation/widgets/auth_loading_credential/credential_view.dart';

import 'auth_loading_test_support.dart';

const _retry = 'Tentar novamente';
const _signOut = 'Sair da conta e voltar ao login';
const _slow = 'Está demorando mais que o normal';
const _failed = 'Não conseguimos carregar seus dados.';

CredentialScreen _screen(WidgetTester tester) =>
    tester.widget(find.byType(CredentialScreen));

double _luminanceGap(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

void main() {
  tearDown(AppToastController.instance.dismissAll);

  testWidgets('a linha acompanha os passos de verdade', (tester) async {
    await pumpLoadingPage(tester);

    await advance(tester, 200);
    expect(find.text('Conectando'), findsOneWidget);
    await advance(tester, 300);
    expect(find.text('Conferindo seu acesso'), findsOneWidget);
    expect(find.text('Atleta'), findsNothing);
    await advance(tester, 500);
    expect(find.text('Atleta'), findsOneWidget);
    expect(find.text('BI'), findsNothing);
    await advance(tester, 450);
    expect(find.text('Atleta · Intermediário 1'), findsOneWidget);
    expect(find.text('BI'), findsOneWidget);
    await unmountLoadingPage(tester);
  });

  group('abertura do app, com a sessão ainda sendo lida', () {
    Future<(StreamController<User?>, List<int>)> open(
      WidgetTester tester,
    ) async {
      final session = StreamController<User?>();
      addTearDown(session.close);
      final loads = <int>[];
      await pumpLoadingPage(
        tester,
        session: session.stream,
        bootstrap: ({onProgress}) {
          loads.add(loads.length);
          return Completer<PostLoginBootstrapResult>().future;
        },
      );
      return (session, loads);
    }

    testWidgets('a credencial só abre e carrega depois que a sessão chega', (
      tester,
    ) async {
      final (session, loads) = await open(tester);

      await advance(tester, 300);
      expect(_screen(tester).clock.now, 0);
      expect(_screen(tester).identity.accountName, isNull);
      expect(loads, isEmpty);

      session.add(MockUser(uid: 'u1', displayName: 'Bia Martins'));
      await advance(tester, 300);
      expect(_screen(tester).clock.now, greaterThan(0));
      expect(_screen(tester).identity.accountName, 'Bia Martins');
      expect(loads, hasLength(1));
      await unmountLoadingPage(tester);
    });

    testWidgets('sem sessão a credencial não abre e nada carrega', (
      tester,
    ) async {
      final (session, loads) = await open(tester);

      session.add(null);
      await advance(tester, 300);

      expect(_screen(tester).clock.now, 0);
      expect(loads, isEmpty);
      await unmountLoadingPage(tester);
    });
  });

  testWidgets('concluiu: vibra uma vez, vai ao destino e a peça se desfaz', (
    tester,
  ) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    final harness = await pumpLoadingPage(tester);

    await advance(tester, 1350);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    expect(
      harness.container.read(sessionBootstrapProvider),
      SessionBootstrapState.complete,
    );
    // Já na Início por baixo, com a peça completa ainda à vista.
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(CredentialScreen), findsOneWidget);

    await advance(tester, 700);
    expect(find.byType(CredentialScreen), findsNothing);
    expect(find.text('home').hitTestable(), findsOneWidget);
    await unmountLoadingPage(tester);
  });

  testWidgets('outro destino recebe a mesma navegação', (tester) async {
    await pumpLoadingPage(
      tester,
      profile: null,
      destination: () async => AppRoutes.athleteOnboardingWelcome,
    );

    await advance(tester, 2000);
    expect(find.text('cadastro').hitTestable(), findsOneWidget);
    expect(find.byType(CredentialScreen), findsNothing);
    await unmountLoadingPage(tester);
  });

  testWidgets('nas boas-vindas a peça vai até a de lá, que só então cai', (
    tester,
  ) async {
    await pumpLoadingPage(
      tester,
      profile: null,
      realWelcome: true,
      destination: () async => AppRoutes.athleteOnboardingWelcome,
    );
    OnboardingCredentialMotion waiting() => tester
        .widget<OnboardingCredentialHandle>(
          find.byType(OnboardingCredentialHandle, skipOffstage: false),
        )
        .controller
        .motion;

    await advance(tester, 1800);
    final leaving = tester.widget<CredentialView>(find.byType(CredentialView));
    expect(leaving.pose.exit.shift.distance, greaterThan(0));
    expect(credentialHandoffInFlight.value, isTrue);
    expect([waiting().lanyardAway, waiting().waiting], [1, 1]);

    await advance(tester, 300);
    expect(find.byType(CredentialScreen), findsNothing);
    expect(credentialHandoffInFlight.value, isFalse);
    await advance(tester, 1200);
    expect([waiting().lanyardAway, waiting().waiting], [0, 0]);
    expect(find.text('Começar').hitTestable(), findsOneWidget);
    await unmountLoadingPage(tester);
  });

  testWidgets('após 5 s avisa da demora; após o teto o aviso segue igual', (
    tester,
  ) async {
    await pumpLoadingPage(
      tester,
      scripts: const [LoadingScript(account: 350, timesOutAt: 15000)],
    );

    await advance(tester, 4900, step: 100);
    expect(find.text(_slow), findsNothing);
    await advance(tester, 400, step: 100);
    expect(find.text(_slow), findsOneWidget);
    expect(find.text('Seguimos tentando.'), findsOneWidget);
    expect(find.text(_retry), findsNothing);

    await advance(tester, 9900, step: 100);
    expect(
      find.text('Alguns dados demoraram; continuando…'),
      findsOneWidget,
    );
    expect(find.text('home'), findsOneWidget);
    await unmountLoadingPage(tester);
  });

  for (final (step, script, line) in const [
    ('conta', LoadingScript(failsAt: 900), 'Conta não conferida'),
    (
      'acesso',
      LoadingScript(account: 350, failsAt: 900),
      'Acesso não conferido',
    ),
    (
      'perfil',
      LoadingScript(account: 350, access: 700, failsAt: 900),
      'Perfil não carregado',
    ),
  ]) {
    testWidgets('falha em $step: diz o que faltou, as saídas e para', (
      tester,
    ) async {
      await pumpLoadingPage(tester, scripts: [script]);
      await advance(tester, 1800);

      expect(find.text(line), findsOneWidget);
      expect(find.text(_failed), findsOneWidget);
      expect(find.text('Verifique sua conexão.'), findsOneWidget);
      expect(find.text(_retry).hitTestable(), findsOneWidget);
      expect(find.text(_signOut).hitTestable(), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await unmountLoadingPage(tester);
    });
  }

  testWidgets('tentar de novo mantém os picotes feitos e conclui', (
    tester,
  ) async {
    await pumpLoadingPage(
      tester,
      scripts: const [
        LoadingScript(account: 350, failsAt: 900),
        LoadingScript.typical,
      ],
    );
    await advance(tester, 1800);

    await tester.tap(find.text(_retry));
    await advance(tester, 100);
    final progress = _screen(tester).progress;
    expect(progress.hasFailed, isFalse);
    expect(progress.isDone(PostLoginStep.account), isTrue);
    expect(progress.current, PostLoginStep.access);

    await advance(tester, 2000);
    expect(find.text('home').hitTestable(), findsOneWidget);
    await unmountLoadingPage(tester);
  });

  testWidgets('sair da conta chama o signOut', (tester) async {
    final harness = await pumpLoadingPage(
      tester,
      scripts: const [LoadingScript(failsAt: 700)],
    );
    await advance(tester, 1600);

    await tester.tap(find.text(_signOut));
    await tester.pump();
    expect(harness.auth.signOuts, 1);
    await unmountLoadingPage(tester);
  });

  testWidgets('um carregamento antigo não picota a peça do atual', (
    tester,
  ) async {
    late PostLoginBootstrapProgress first;
    var calls = 0;
    await pumpLoadingPage(
      tester,
      bootstrap: ({onProgress}) {
        calls++;
        if (calls > 1) return Completer<PostLoginBootstrapResult>().future;
        first = onProgress!;
        return Future.value(const PostLoginBootstrapResult(success: false));
      },
    );
    await advance(tester, 900);
    await tester.tap(find.text(_retry));
    await advance(tester, 100);

    first(PostLoginStep.account, PostLoginStepPhase.finished);
    await tester.pump();
    expect(_screen(tester).progress.isDone(PostLoginStep.account), isFalse);
    await unmountLoadingPage(tester);
  });

  testWidgets('reduzir movimento: legível já no início e sem animação', (
    tester,
  ) async {
    await pumpLoadingPage(
      tester,
      reduceMotion: true,
      scripts: const [LoadingScript(account: 350)],
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.text('Conferindo seu acesso'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await unmountLoadingPage(tester);
  });

  testWidgets('reduzir movimento: a entrega é um fade e chega ao destino', (
    tester,
  ) async {
    await pumpLoadingPage(tester, reduceMotion: true);
    await advance(tester, 2000);

    expect(find.byType(CredentialScreen), findsNothing);
    expect(find.text('home').hitTestable(), findsOneWidget);
    await unmountLoadingPage(tester);
  });

  testWidgets('tema claro: todo texto tem contraste com o fundo', (
    tester,
  ) async {
    await pumpLoadingPage(
      tester,
      mode: ThemeMode.light,
      scripts: const [LoadingScript(account: 350, failsAt: 900)],
    );
    await advance(tester, 1800);

    for (final text in [
      'Acesso não conferido',
      _failed,
      'Verifique sua conexão.',
    ]) {
      final color = tester.widget<Text>(find.text(text)).style!.color!;
      expect(_luminanceGap(color, Colors.white), greaterThan(4.5),
          reason: text);
    }
    await unmountLoadingPage(tester);
  });

  testWidgets('letra em 200% no menor aparelho não estoura', (tester) async {
    await pumpLoadingPage(
      tester,
      size: const Size(360, 640),
      textScale: 2,
      scripts: const [LoadingScript(account: 350, failsAt: 900)],
    );
    await advance(tester, 1800);

    expect(tester.takeException(), isNull);
    expect(find.text(_retry).hitTestable(), findsOneWidget);
    expect(find.text(_signOut).hitTestable(), findsOneWidget);
    await unmountLoadingPage(tester);
  });
}
