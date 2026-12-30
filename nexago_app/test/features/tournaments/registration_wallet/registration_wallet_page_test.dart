import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/features/arenas/data/payment_service.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';
import 'package:nexago_app/features/tournaments/domain/registration_payment_method.dart';

import 'wallet_test_support.dart';

/// O que a carteira faz com o dedo, o CPF, o embaixador e os avisos.
void main() {
  String brl(int cents) => formatBRLFromCents(cents);
  void expectAction(String text) => expect(
    find.descendant(of: walletKey('wallet-action'), matching: find.text(text)),
    findsOneWidget,
  );
  const onCard = Offset(195, 340);

  group('o gesto', () {
    testWidgets('passar do limiar gera o Pix, igual ao botão', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tester.dragFrom(onCard, const Offset(0, -130));
      await settleWallet(tester);
      expect(scene.payments.charges.single.method, 'pix');
      expect(walletKey('wallet-copy-plate'), findsOne);
    });

    testWidgets('soltar antes do limiar devolve o cartão', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tester.dragFrom(onCard, const Offset(0, -80));
      await settleWallet(tester);
      expect(scene.payments.charges, isEmpty);
      expectAction('Gerar Pix de ${brl(9000)}');
    });

    testWidgets('o cartão avisa quando soltar já paga, e dá para desistir', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(tester);
      final finger = await tester.startGesture(onCard);
      await finger.moveBy(const Offset(0, -20));
      await finger.moveBy(const Offset(0, -110));
      await tester.pump();
      expect(find.text('Solte para pagar'), findsOne);
      await finger.moveBy(const Offset(0, 90));
      await tester.pump();
      expect(find.text('Solte para pagar'), findsNothing);
      await finger.up();
      await settleWallet(tester);
      expect(scene.payments.charges, isEmpty);
    });

    testWidgets('puxar para baixo troca o meio sem cobrar', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tester.dragFrom(onCard, const Offset(0, 120));
      await settleWallet(tester);
      expectAction('Pagar ${brl(9452)} no cartão');
      expect(scene.payments.charges, isEmpty);
    });

    testWidgets('com um meio só não há para onde trocar', (tester) async {
      final scene = WalletScene(methods: const [RegistrationPaymentMethod.pix]);
      await scene.pump(tester);
      await tester.dragFrom(onCard, const Offset(0, 200));
      await settleWallet(tester);
      expectAction('Gerar Pix de ${brl(9000)}');
      expect(find.text('Este torneio recebe só por Pix'), findsOne);
    });

    testWidgets('na tela que rola, o dedo rola: só o botão paga', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(
        tester,
        size: const Size(360, 640),
        safeArea: const EdgeInsets.only(top: 24),
      );
      final before = tester.getTopLeft(walletKey('wallet-amount-share')).dy;
      await tester.dragFrom(const Offset(180, 300), const Offset(0, -200));
      await settleWallet(tester);
      expect(scene.payments.charges, isEmpty);
      expect(
        tester.getTopLeft(walletKey('wallet-amount-share')).dy,
        lessThan(before),
      );
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges, hasLength(1));
    });

    testWidgets('o leitor de tela troca o meio e paga sem o gesto', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final scene = WalletScene();
      await scene.pump(tester);
      expect(
        find.bySemanticsLabel(
          'Pagar com cartão de crédito, ${brl(9452)}, ${brl(452)} de taxas',
        ),
        findsOne,
      );
      expect(find.bySemanticsLabel('Gerar Pix de ${brl(9000)}'), findsOne);
      expect(find.bySemanticsLabel(RegExp('^Faltam 28 minutos')), findsOne);
      handle.dispose();
    });
  });

  group('regra 11 · embaixador', () {
    testWidgets('a grátis vem na frente e confirma sem cobrança', (
      tester,
    ) async {
      final scene = WalletScene(
        squad: walletAmbassador(
          const SquadOwnPerk.free(available: true, remaining: 2),
        ),
      );
      await scene.pump(tester);
      expect(walletKey('wallet-cashback'), findsNothing);
      expectAction('Confirmar grátis');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.freeCalls, ['reg-1']);
      expect(scene.payments.charges, isEmpty);
      // Só a inscrição diz que valeu.
      expect(find.text('Sua parte está paga'), findsNothing);
      await scene.payMine(tester);
      expect(find.text('Sua parte está paga'), findsOne);
      expect(find.text('Confirmada'), findsOne);
    });

    testWidgets('a grátis cobre só a própria parte', (tester) async {
      final scene = WalletScene(
        squad: walletAmbassador(
          const SquadOwnPerk.free(available: true, remaining: 2),
        ),
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-amount-full');
      expectAction('Gerar Pix de ${brl(18000)}');
      expect(find.text('Sua inscrição grátis cobre só a sua parte'), findsOne);
    });

    testWidgets('quem tem a grátis ainda pode pagar', (tester) async {
      final scene = WalletScene(
        squad: walletAmbassador(
          const SquadOwnPerk.free(available: true, remaining: 1),
        ),
      );
      await scene.pump(tester);
      await swapTo(tester, 'pix');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single.method, 'pix');
      expect(scene.payments.freeCalls, isEmpty);
    });
  });

  group('regra 12 · CPF', () {
    testWidgets('sem CPF, o gesto pede o CPF e segue sozinho', (tester) async {
      final scene = WalletScene(cpf: null);
      await scene.pump(tester);
      await tester.dragFrom(onCard, const Offset(0, -130));
      await settleWallet(tester);
      expect(scene.payments.charges, isEmpty);
      final field = tester.widget<TextField>(
        walletKey('wallet-document-field'),
      );
      expect(field.keyboardType, TextInputType.number);
      await tester.enterText(walletKey('wallet-document-field'), '52998224725');
      await tester.pump();
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single.cpf, '52998224725');
      expect(scene.profiles.saved.single.cpfCnpj, '52998224725');
    });

    testWidgets('CPF inválido não sai do lugar', (tester) async {
      final scene = WalletScene(cpf: null);
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.enterText(walletKey('wallet-document-field'), '11111111111');
      await tester.pump();
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges, isEmpty);
      expect(walletKey('wallet-document-field'), findsOne);
    });

    testWidgets('sem marcar "salvar", o perfil fica como está', (tester) async {
      final scene = WalletScene(cpf: null);
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.enterText(walletKey('wallet-document-field'), '52998224725');
      await tester.pump();
      await tapWallet(tester, 'wallet-document-save');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges, hasLength(1));
      expect(scene.profiles.saved, isEmpty);
    });

    testWidgets('perfil que chega depois preenche o campo vazio', (
      tester,
    ) async {
      final scene = WalletScene(cpf: null);
      await scene.pump(tester);
      expect(find.text('Informar'), findsOne);
      scene.athletes.add(walletAthlete());
      await settleWallet(tester);
      expect(find.text('789-09'), findsOne);
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single.cpf, walletCpf);
    });

    testWidgets('e não passa por cima do que a pessoa digitou', (tester) async {
      final scene = WalletScene(cpf: null);
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.enterText(walletKey('wallet-document-field'), '52998224725');
      await tester.pump();
      scene.athletes.add(walletAthlete());
      await settleWallet(tester);
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single.cpf, '52998224725');
    });

    testWidgets('"Salvar" só aparece se for diferente do perfil', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-document');
      expect(walletKey('wallet-document-save'), findsNothing);
      await tester.enterText(walletKey('wallet-document-field'), '52998224725');
      await tester.pump();
      expect(walletKey('wallet-document-save'), findsOne);
    });

    testWidgets('desistir devolve o CPF de antes; voltar só fecha o campo', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-document');
      await tester.enterText(walletKey('wallet-document-field'), '529');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await settleWallet(tester);
      expect(find.text('789-09'), findsOne);
      expect(find.text('rota: antes'), findsNothing);
    });

    testWidgets('trocar o CPF pela opção não cobra', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-document');
      await tester.enterText(walletKey('wallet-document-field'), '52998224725');
      await tester.pump();
      await tapWallet(tester, 'wallet-action');
      expect(find.text('247-25'), findsOne);
      expect(scene.payments.charges, isEmpty);
    });
  });

  testWidgets('regra 12 · perfil incompleto não paga', (tester) async {
    final scene = WalletScene(canAccess: false);
    await scene.pump(tester);
    await tapWallet(tester, 'wallet-action');
    expect(scene.payments.charges, isEmpty);
    expect(find.textContaining('Complete seu perfil'), findsWidgets);
  });

  group('o código Pix', () {
    testWidgets('copiar muda o estado, vibra e pode repetir', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      scene.copied.clear();
      await tapWallet(tester, 'wallet-action');
      expect(scene.copied, containsAll([walletPixCode, 'vibrou']));
      expect(find.text('Copiar código Pix'), findsNothing);
      await tapWallet(tester, 'wallet-copy-plate');
      expect(scene.copied.where((c) => c == walletPixCode), hasLength(2));
    });

    testWidgets('mandar para alguém leva o valor e o código, nunca o CPF', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tapWallet(tester, 'wallet-send-code');
      final text = scene.shared.single;
      expect(text, contains('Open de Verão Areia Viva'));
      expect(text, contains(brl(9000)));
      expect(text, contains(walletPixCode));
      expect(text, isNot(contains(walletCpf)));
      expect(text, isNot(contains('123.456.789-09')));
    });

    testWidgets('o QR pequeno abre grande e fecha', (tester) async {
      await WalletScene().pump(tester);
      await tapWallet(tester, 'wallet-action');
      expect(walletKey('wallet-qr-panel'), findsNothing);
      await tapWallet(tester, 'wallet-qr');
      expect(walletKey('wallet-qr-panel'), findsOne);
      await tester.tap(find.bySemanticsLabel('Fechar o QR code'));
      await settleWallet(tester);
      expect(walletKey('wallet-qr-panel'), findsNothing);
    });

    testWidgets('imagem inválida some; o código continua', (tester) async {
      final scene = WalletScene(
        payments: FakeWalletPayments(
          pix: (now, _) => ArenaBookingPixPaymentResult(
            paymentId: 'p1',
            qrCode: walletPixCode,
            qrCodeBase64: base64Encode(utf8.encode('isto não é um png')),
            expiresAt: now.add(const Duration(minutes: 20)),
            amountToPayNowReais: 90,
          ),
        ),
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await settleWallet(tester);
      expect(walletKey('wallet-qr'), findsNothing);
      expect(walletKey('wallet-copy-plate'), findsOne);
    });
  });

  group('quando falha', () {
    testWidgets('mostra a mensagem do servidor e deixa tentar de novo', (
      tester,
    ) async {
      final payments = FakeWalletPayments(
        error: PaymentException('Categoria encerrada.'),
      );
      final scene = WalletScene(payments: payments);
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      expect(find.textContaining('Categoria encerrada.'), findsOne);
      payments.error = null;
      await tapWallet(tester, 'wallet-action');
      expect(walletKey('wallet-copy-plate'), findsOne);
    });

    testWidgets('não promete que nada foi cobrado: só repete o servidor', (
      tester,
    ) async {
      const message = 'Sua parcela já foi paga.';
      final scene = WalletScene(
        payments: FakeWalletPayments(error: PaymentException(message)),
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      expect(find.text(message), findsOne);
    });

    testWidgets('erro desconhecido nunca aparece cru', (tester) async {
      final scene = WalletScene(
        payments: FakeWalletPayments(error: StateError('socket 0x3f')),
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      expect(find.textContaining('socket'), findsNothing);
      expect(find.textContaining('Não foi possível gerar o Pix'), findsOne);
    });

    testWidgets('sair no meio da cobrança não quebra', (tester) async {
      final gate = Completer<void>();
      final scene = WalletScene(payments: FakeWalletPayments(gate: gate));
      await scene.pump(tester);
      await tester.tap(walletKey('wallet-action'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('torneio que não carregou: paga o que veio pela rota', (
    tester,
  ) async {
    final scene = WalletScene(category: null, names: const {});
    await scene.pump(tester);
    expect(walletKey('wallet-amount-full'), findsNothing);
    expect(find.text('Sua parte na dupla'), findsOne);
    expectAction('Gerar Pix de ${brl(9000)}');
    await tapWallet(tester, 'wallet-action');
    expect(scene.payments.charges.single.amountType, 'share');
  });

  testWidgets('com movimento ligado a cobrança também chega ao fim', (
    tester,
  ) async {
    final scene = WalletScene();
    await scene.pump(tester, isStill: false);
    await tester.dragFrom(onCard, const Offset(0, -130));
    await settleWallet(tester);
    expect(walletKey('wallet-copy-plate'), findsOne);
    await scene.payAll(tester);
    await tester.pump(const Duration(seconds: 2));
    await settleWallet(tester);
    expect(scene.success, isNotNull);
  });

  testWidgets('com movimento ligado, do CPF ao código sem quebrar o bolso', (
    tester,
  ) async {
    final scene = WalletScene(cpf: null);
    await scene.pump(tester, isStill: false);
    await tapWallet(tester, 'wallet-action');
    await tester.enterText(walletKey('wallet-document-field'), '52998224725');
    await tester.pump();
    await tapWallet(tester, 'wallet-action');
    expect(walletKey('wallet-copy-plate'), findsOne);
    expect(tester.takeException(), isNull);
  });

  testWidgets('com movimento reduzido nada fica animando', (tester) async {
    await WalletScene(left: null).pump(tester);
    await tapWallet(tester, 'wallet-action');
    expect(tester.binding.transientCallbackCount, 0);
  });

  group('cabe', () {
    for (final (name, size, scale) in const [
      ('360×640', Size(360, 640), 1.0),
      ('360×640 com fonte 130%', Size(360, 640), 1.3),
      ('390×844 com fonte 130%', Size(390, 844), 1.3),
      ('iPad', Size(834, 1194), 1.0),
      ('deitado', Size(844, 390), 1.0),
    ]) {
      testWidgets('$name: rola, com a ação à vista', (tester) async {
        final scene = WalletScene();
        await scene.pump(tester, size: size, textScale: scale);
        void onScreen() => expect(
          tester.getRect(walletKey('wallet-action')).bottom,
          lessThanOrEqualTo(size.height),
        );
        onScreen();
        await tapWallet(tester, 'wallet-action');
        onScreen();
        await scene.payMine(tester);
        onScreen();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
