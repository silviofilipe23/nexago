import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/core/live_activity/pix_live_activity_models.dart';
import 'package:nexago_app/features/arenas/data/payment_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_payment_method.dart';

import 'wallet_test_support.dart';

/// As regras do dinheiro na carteira: o que se cobra, quando, e o que diz que
/// caiu.
void main() {
  String brl(int cents) => formatBRLFromCents(cents);
  void expectAction(String text) => expect(
    find.descendant(of: walletKey('wallet-action'), matching: find.text(text)),
    findsOneWidget,
  );

  group('regra 1 · valores', () {
    testWidgets('antes é a prévia; depois, só o que o servidor cobrou', (
      tester,
    ) async {
      final scene = WalletScene(
        payments: FakeWalletPayments(
          pix: (now, _) => ArenaBookingPixPaymentResult(
            paymentId: 'p1',
            qrCode: walletPixCode,
            qrCodeBase64: '',
            expiresAt: now.add(const Duration(minutes: 20)),
            amountToPayNowReais: 90,
            chargedReais: 83.33,
            cashbackAppliedReais: 6.67,
          ),
        ),
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-cashback');
      expectAction('Gerar Pix de ${brl(7800)}');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single.useCashback, isTrue);
      expect(find.bySemanticsLabel(brl(8333)), findsWidgets);
      expect(find.text('${brl(9000)} − ${brl(667)} de cashback'), findsOne);
      expect(find.textContaining(brl(7800)), findsNothing);
    });

    testWidgets('a cobrança leva quanto, cashback e código escolhidos', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-amount-full');
      await tapWallet(tester, 'wallet-cashback');
      await tapWallet(tester, 'wallet-code');
      await tester.enterText(walletKey('squad-code-field'), 'praia5');
      await tester.pump();
      await tapWallet(tester, 'squad-code-apply');
      await tapWallet(tester, 'squad-code-keep');
      expectAction('Gerar Pix de ${brl(18000 - 900 - 1200)}');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single, (
        method: 'pix',
        registrationId: 'reg-1',
        amountType: 'full',
        useCashback: true,
        squadCode: 'PRAIA5',
        cpf: walletCpf,
      ));
    });
  });

  group('regra 2 · quanto', () {
    testWidgets('mudar o valor ou o meio recalcula o botão', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      expectAction('Gerar Pix de ${brl(9000)}');
      await tapWallet(tester, 'wallet-amount-full');
      expectAction('Gerar Pix de ${brl(18000)}');
      await swapTo(tester, 'card');
      expectAction('Pagar ${brl(18852)} no cartão');
      await tapWallet(tester, 'wallet-amount-share');
      expectAction('Pagar ${brl(9452)} no cartão');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single.method, 'card');
      expect(scene.payments.charges.single.amountType, 'share');
      expect(scene.payments.opened, [walletInvoice]);
    });

    testWidgets('alguém já pagou: só resta a própria parte', (tester) async {
      final scene = WalletScene(
        amountType: 'full',
        isAmountOpen: false,
        paidUids: const ['bia'],
        paidAmount: 90,
      );
      await scene.pump(tester);
      expect(walletKey('wallet-amount-full'), findsNothing);
      expect(find.text('Bia já pagou ${brl(9000)}'), findsOne);
      expectAction('Gerar Pix de ${brl(9000)}');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges.single.amountType, 'share');
    });

    testWidgets('a parte da dupla cai com "inteira" escolhida', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-amount-full');
      await scene.update(tester, scene.snap(paidUids: ['bia'], paidAmount: 90));
      expectAction('Gerar Pix de ${brl(9000)}');
    });

    testWidgets('equipe fala de equipe', (tester) async {
      final scene = WalletScene(
        category: walletTeam,
        teamName: 'Areia Forte',
        uids: const ['mari', 'bia', 'julia', 'ana'],
      );
      await scene.pump(tester);
      expect(find.text('Equipe inteira'), findsOne);
      expect(find.text('Sua parte na equipe Areia Forte'), findsOne);
      expectAction('Gerar Pix de ${brl(6000)}');
    });

    testWidgets('sem dupla, abre na dupla inteira; quem escolheu, fica', (
      tester,
    ) async {
      final scene = WalletScene(uids: const ['mari'], isPartnerPending: true);
      await scene.pump(tester);
      expectAction('Gerar Pix de ${brl(18000)}');
      await tapWallet(tester, 'wallet-amount-share');
      await scene.update(tester, scene.snap());
      expectAction('Gerar Pix de ${brl(9000)}');
    });

    testWidgets('valor que já veio escolhido pela rota não muda sozinho', (
      tester,
    ) async {
      final scene = WalletScene(
        uids: const ['mari'],
        isPartnerPending: true,
        isAmountOpen: false,
      );
      await scene.pump(tester);
      expectAction('Gerar Pix de ${brl(9000)}');
    });
  });

  group('regra 3 · uma cobrança por vez', () {
    testWidgets('toque duplo pede uma só', (tester) async {
      final gate = Completer<void>();
      final scene = WalletScene(payments: FakeWalletPayments(gate: gate));
      await scene.pump(tester);
      final spot = tester.getCenter(walletKey('wallet-action'));
      await tester.tapAt(spot);
      await tester.tapAt(spot);
      await tester.pump();
      await tester.tapAt(spot);
      await tester.pump();
      expect(scene.payments.charges, hasLength(1));
      gate.complete();
    });

    testWidgets('deslizar e tocar pede uma só', (tester) async {
      final gate = Completer<void>();
      final scene = WalletScene(payments: FakeWalletPayments(gate: gate));
      await scene.pump(tester);
      await tester.dragFrom(const Offset(195, 340), const Offset(0, -130));
      await tester.tap(walletKey('wallet-action'), warnIfMissed: false);
      await tester.pump();
      expect(scene.payments.charges, hasLength(1));
      gate.complete();
    });

    testWidgets('trocar o meio cancela a viva antes de escolher', (
      tester,
    ) async {
      final gate = Completer<void>();
      final scene = WalletScene(payments: FakeWalletPayments(cancelGate: gate));
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tapWallet(tester, 'wallet-change');
      // Enquanto o cancelamento não responde, nada novo se cobra.
      expect(scene.payments.log, ['cobrar pix', 'cancelar']);
      expect(walletKey('wallet-amount-share'), findsNothing);
      gate.complete();
      await tester.pump(const Duration(seconds: 1));
      expectAction('Pagar ${brl(9452)} no cartão');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.log, ['cobrar pix', 'cancelar', 'cobrar card']);
      expect(scene.activity.ended.single, (
        'pay_p1',
        PixLiveActivityOutcome.dismissed,
      ));
    });

    testWidgets('com um meio só, "Mudar o valor" também cancela antes', (
      tester,
    ) async {
      final scene = WalletScene(methods: const [RegistrationPaymentMethod.pix]);
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      expect(find.text('Mudar o valor'), findsOne);
      await tapWallet(tester, 'wallet-change');
      await tapWallet(tester, 'wallet-amount-full');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.log, ['cobrar pix', 'cancelar', 'cobrar pix']);
      expect(scene.payments.charges.last.amountType, 'full');
    });
  });

  group('regra 4 · sair com a cobrança viva', () {
    testWidgets('pelo cabeçalho não cancela nada', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('rota: antes'), findsOne);
      expect(scene.payments.cancels, isEmpty);
    });

    testWidgets('pelo sistema também não', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('rota: antes'), findsOne);
      expect(scene.payments.cancels, isEmpty);
      expect(scene.invites.cancelled, isEmpty);
    });
  });

  group('regra 5 · quem diz que pagou', () {
    testWidgets('voltar do checkout ou a dupla pagar não dizem', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await swapTo(tester, 'card');
      await tapWallet(tester, 'wallet-action');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await scene.update(tester, scene.snap(paidUids: ['bia'], paidAmount: 90));
      expect(find.text('Sua parte está paga'), findsNothing);
      expectAction('Abrir pagamento seguro');
    });
  });

  group('regra 6 · a folga para cobrar', () {
    testWidgets('com menos de cinco minutos não abre cobrança nova', (
      tester,
    ) async {
      final scene = WalletScene(left: const Duration(minutes: 4));
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges, isEmpty);
      expect(find.textContaining('Não há mais tempo para concluir'), findsOne);
    });

    testWidgets('a que já está viva segue valendo', (tester) async {
      final scene = WalletScene(left: const Duration(minutes: 6));
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.pump(const Duration(minutes: 3));
      await tester.pump();
      expect(walletKey('wallet-copy-plate'), findsOne);
      expect(scene.payments.cancels, isEmpty);
    });
  });

  group('regra 7 · o prazo', () {
    testWidgets('o Pix vence com tempo: volta à escolha e avisa', (
      tester,
    ) async {
      final scene = WalletScene(
        payments: FakeWalletPayments(life: const Duration(minutes: 5)),
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.pump(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('O código Pix venceu. Gere outro para pagar.'),
        findsOne,
      );
      expect(scene.payments.cancels, ['reg-1']);
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.charges, hasLength(2));
      expect(walletKey('wallet-copy-plate'), findsOne);
    });

    testWidgets('a vaga vence: acabou, e o caminho é o torneio', (
      tester,
    ) async {
      final scene = WalletScene(left: const Duration(minutes: 6));
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await tester.pump(const Duration(minutes: 6));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Prazo da vaga encerrado'), findsOne);
      expect(scene.payments.cancels, ['reg-1']);
      expect(scene.activity.ended.single, (
        'pay_p1',
        PixLiveActivityOutcome.expired,
      ));
      await tapWallet(tester, 'wallet-action');
      expect(find.text('rota: tournamentDetail'), findsOne);
      expect(scene.routes, hasLength(1));
    });

    testWidgets('vence com a cobrança a caminho: espera, e só então desfaz', (
      tester,
    ) async {
      final gate = Completer<void>();
      final scene = WalletScene(
        left: const Duration(minutes: 6),
        payments: FakeWalletPayments(gate: gate),
      );
      await scene.pump(tester);
      await tester.tap(walletKey('wallet-action'));
      await tester.pump(const Duration(minutes: 7));
      expect(scene.payments.charges, hasLength(1));
      expect(scene.payments.cancels, isEmpty);
      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Prazo da vaga encerrado'), findsOne);
      expect(scene.payments.cancels, ['reg-1']);
      expect(walletKey('wallet-copy-plate'), findsNothing);
      expect(scene.activity.started, isEmpty);
    });

    testWidgets('o pagamento que cai depois do prazo vence o prazo', (
      tester,
    ) async {
      final scene = WalletScene(left: const Duration(seconds: -1));
      await scene.pump(tester);
      expect(find.text('Prazo da vaga encerrado'), findsOne);
      await scene.payMine(tester);
      expect(find.text('Sua parte está paga'), findsOne);
    });

    testWidgets('prazo esticado com a tela aberta reabre a escolha', (
      tester,
    ) async {
      final scene = WalletScene(left: const Duration(seconds: -1));
      await scene.pump(tester);
      await scene.update(
        tester,
        scene.snap(holdExpiresAt: scene.now().add(const Duration(hours: 1))),
      );
      expectAction('Gerar Pix de ${brl(9000)}');
    });

    testWidgets('sem prazo ou com convite vivo não há relógio', (tester) async {
      await WalletScene(left: null).pump(tester);
      expect(walletKey('wallet-clock'), findsNothing);
      expect(find.text('Sem prazo'), findsOne);
    });

    testWidgets('convite sem resposta segura a vaga além do relógio', (
      tester,
    ) async {
      final scene = WalletScene(
        uids: const ['mari'],
        isPartnerPending: true,
        hasInvite: true,
        left: const Duration(minutes: 1),
      );
      await scene.pump(tester);
      expect(walletKey('wallet-clock'), findsNothing);
      await tester.pump(const Duration(minutes: 2));
      expect(find.text('Vaga reservada'), findsOne);
      expect(find.text('Prazo da vaga encerrado'), findsNothing);
    });

    testWidgets('o relógio é um só: o menor entre a vaga e a cobrança', (
      tester,
    ) async {
      final scene = WalletScene(
        left: const Duration(minutes: 25),
        payments: FakeWalletPayments(life: const Duration(minutes: 10)),
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      expect(find.textContaining('09:59'), findsOne);
      expect(find.textContaining('24:'), findsNothing);
      expect(scene.activity.started.single.amountReais, 90);
    });
  });

  group('regra 8 · pago', () {
    testWidgets('a minha parte: a tela fica e chama a dupla', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await scene.payMine(tester);
      expect(find.text('Sua parte está paga'), findsOne);
      expect(find.text('Pago no Pix'), findsOne);
      expect(find.text('Não vence mais'), findsOne);
      expect(scene.success, isNull);
      expect(scene.activity.ended.single, (
        'pay_p1',
        PixLiveActivityOutcome.paid,
      ));
      await tapWallet(tester, 'wallet-action');
      expect(scene.shared.single, contains(brl(9000)));
      expect(scene.shared.single, contains('Open de Verão Areia Viva'));
    });

    testWidgets('todo mundo: confirma e segue uma vez, com o pagamento', (
      tester,
    ) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await scene.payAll(tester);
      expect(find.text('Inscrição confirmada'), findsOne);
      expect(scene.success, isNull);
      await scene.payAll(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(scene.success?.paymentId, 'pay_p1');
      expect(scene.routes, hasLength(1));
    });

    testWidgets('aberta já paga vai direto, sem a cena', (tester) async {
      final scene = WalletScene(
        paidUids: const ['mari', 'bia'],
        paidAmount: 180,
        isPaid: true,
      );
      await scene.pump(tester);
      expect(scene.success, isNotNull);
      expect(scene.routes, hasLength(1));
      expect(scene.payments.charges, isEmpty);
    });

    testWidgets('solo que pagou tudo fica, com o convite', (tester) async {
      final scene = WalletScene(uids: const ['mari'], isPartnerPending: true);
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-action');
      await scene.payAll(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(scene.success, isNull);
      expect(find.text('Sua vaga está paga'), findsOne);
      expect(find.textContaining('quem entrar com você não paga'), findsOne);
      await tapWallet(tester, 'wallet-action');
      expect(scene.routes, hasLength(1));
    });

    testWidgets('cartão aprovado fecha o checkout', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await swapTo(tester, 'card');
      await tapWallet(tester, 'wallet-action');
      expect(scene.payments.closes, 0);
      await scene.payMine(tester);
      expect(scene.payments.closes, 1);
      expect(find.text('Pago no cartão'), findsOne);
    });
  });

  testWidgets('regra 9 · sem parte paga ninguém lê que a vaga não vence', (
    tester,
  ) async {
    await WalletScene(left: null).pump(tester);
    expect(find.textContaining('vence mais'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await WalletScene(
      uids: const ['mari'],
      isPartnerPending: true,
    ).pump(tester);
    expect(find.textContaining('vence mais'), findsNothing);
  });

  group('regra 10 · cancelar', () {
    testWidgets('sem nada pago: pergunta, e só então cancela', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-exit');
      await tapWallet(tester, 'wallet-cancel-keep');
      expect(scene.invites.cancelled, isEmpty);
      await tapWallet(tester, 'wallet-exit');
      await tapWallet(tester, 'wallet-cancel-confirm');
      expect(scene.invites.cancelled, ['reg-1']);
      expect(find.text('Reserva cancelada'), findsOne);
      await tester.pump(const Duration(hours: 1));
      expect(find.text('Reserva cancelada'), findsOne);
      expect(scene.payments.charges, isEmpty);
    });

    testWidgets('pagou com o painel aberto: não cancela', (tester) async {
      final scene = WalletScene();
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-exit');
      await scene.payMine(tester);
      await tapWallet(tester, 'wallet-cancel-confirm');
      expect(scene.invites.cancelled, isEmpty);
    });

    testWidgets('com algo pago, quem decide é o organizador', (tester) async {
      final scene = WalletScene(paidUids: const ['bia'], paidAmount: 90);
      await scene.pump(tester);
      expect(find.text('Cancelar reserva'), findsNothing);
      expect(find.text('Solicitar cancelamento'), findsOne);
      await tapWallet(tester, 'wallet-exit');
      expect(walletKey('wallet-cancel-confirm'), findsNothing);
      expect(scene.invites.cancelled, isEmpty);
    });

    testWidgets('pedido em análise abre o estado e o contato', (tester) async {
      final scene = WalletScene(
        left: null,
        paidUids: const ['mari'],
        paidAmount: 90,
        request: walletPendingRequest,
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-exit');
      expect(find.text('Cancelamento solicitado'), findsOne);
      await tester.tap(find.text('Falar com o organizador'));
      await tester.pump();
      expect(scene.invites.contacted, ['t1']);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('quem não é capitão sai da equipe', (tester) async {
      final scene = WalletScene(
        category: walletTeam,
        teamName: 'Areia Forte',
        uids: const ['bia', 'mari', 'julia', 'ana'],
        captain: 'bia',
      );
      await scene.pump(tester);
      await tapWallet(tester, 'wallet-people');
      await tester.tap(find.text('Sair da equipe'));
      await settleWallet(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Sair da equipe'));
      await settleWallet(tester);
      expect(scene.invites.left, ['reg-1']);
    });
  });
}
