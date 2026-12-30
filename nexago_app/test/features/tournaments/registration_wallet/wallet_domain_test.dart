import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/features/tournaments/domain/registration_payment_method.dart';
import 'package:nexago_app/features/tournaments/domain/registration_wallet/wallet_copy.dart';
import 'package:nexago_app/features/tournaments/domain/registration_wallet/wallet_deadline.dart';
import 'package:nexago_app/features/tournaments/domain/registration_wallet/wallet_price.dart';
import 'package:nexago_app/features/tournaments/domain/registration_wallet/wallet_scene.dart';

const _pix = RegistrationPaymentMethod.pix;
const _card = RegistrationPaymentMethod.card;
String _brl(int cents) => formatBRLFromCents(cents);

const _mari = WalletPerson(name: 'Mari Costa', initials: 'MC', isMe: true);
const _bia = WalletPerson(name: 'Bia Martins', initials: 'BM');
const _unknown = WalletPerson(name: null, initials: '');

WalletCopy _copy({
  WalletKind kind = WalletKind.duo,
  List<WalletPerson> people = const [_mari, _bia],
  String? teamName,
  String categoryName = 'Feminino Intermediário',
  String? venue = 'Arena Areia Viva',
}) => WalletCopy(
  kind: kind,
  people: people,
  teamName: teamName,
  tournamentName: 'Open de Verão',
  categoryName: categoryName,
  dateLabel: '16–17 Jan',
  venue: venue,
);

void main() {
  group('a cena', () {
    WalletStage stage({
      bool isPaid = false,
      bool isPartnerPending = false,
      bool isMine = false,
      bool isCancelled = false,
      bool isExpired = false,
      bool isGenerating = false,
      RegistrationPaymentMethod? live,
    }) => walletStage(
      isRegistrationPaid: isPaid,
      isPartnerPending: isPartnerPending,
      isMySharePaid: isMine,
      isCancelled: isCancelled,
      isExpired: isExpired,
      isGenerating: isGenerating,
      liveMethod: live,
    );

    test('segue da escolha à cobrança viva', () {
      expect(stage(), WalletStage.choosing);
      expect(stage(isGenerating: true), WalletStage.generating);
      expect(stage(live: _pix), WalletStage.pix);
      expect(stage(live: _card), WalletStage.card);
    });

    test('pago vence prazo vencido e reserva cancelada', () {
      expect(
        stage(isMine: true, isExpired: true, isCancelled: true),
        WalletStage.paid,
      );
      expect(stage(isPaid: true, isExpired: true), WalletStage.confirmed);
    });

    test('solo que pagou tudo ainda não está confirmado', () {
      expect(stage(isPaid: true, isPartnerPending: true), WalletStage.paid);
    });

    test('prazo vencido e reserva cancelada tiram a cobrança da frente', () {
      expect(stage(isExpired: true, live: _pix), WalletStage.expired);
      expect(stage(isCancelled: true, isExpired: true), WalletStage.cancelled);
    });
  });

  test('a inteira só enquanto ninguém pagou nada', () {
    expect(walletCanPayFull(paidAmount: 0, sharePaidUids: const []), isTrue);
    expect(
      walletCanPayFull(paidAmount: 0.001, sharePaidUids: const []),
      isTrue,
    );
    expect(walletCanPayFull(paidAmount: 90, sharePaidUids: const []), isFalse);
    expect(
      walletCanPayFull(paidAmount: 0, sharePaidUids: const ['bia']),
      isFalse,
    );
  });

  test('os cartões giram, com a inscrição grátis na frente', () {
    final all = walletCards(methods: const [_pix, _card], hasFreeShare: true);
    expect(all, [WalletCard.free, WalletCard.pix, WalletCard.card]);
    expect(walletBackCard(all, WalletCard.free), WalletCard.pix);
    expect(walletBackCard(all, WalletCard.card), WalletCard.free);
    final one = walletCards(methods: const [_pix], hasFreeShare: false);
    expect(walletBackCard(one, WalletCard.pix), isNull);
  });

  test('como se sai da inscrição', () {
    WalletExit exit({bool has = true, bool can = true, bool asked = false}) =>
        walletExit(
          hasRegistration: has,
          isCancellable: can,
          hasPendingRequest: asked,
        );
    expect(exit(has: false), WalletExit.none);
    expect(exit(), WalletExit.cancel);
    expect(exit(can: false), WalletExit.request);
    expect(exit(can: false, asked: true), WalletExit.pending);
  });

  group('a conta por extenso', () {
    List<String> lines(WalletPrice price, [RegistrationPaymentMethod? m]) => [
      for (final line in walletPriceLines(price, method: m ?? _pix)) line.text,
    ];

    test('sem nada a explicar não há linha', () {
      expect(
        lines(const WalletPrice(priceCents: 9000, totalCents: 9000)),
        isEmpty,
      );
    });

    test('descontos somam numa conta que fecha', () {
      const price = WalletPrice(
        priceCents: 9000,
        codeDiscountCents: 450,
        cashbackCents: 1200,
        totalCents: 7350,
      );
      expect(lines(price), [
        '${_brl(9000)} − ${_brl(450)} do código',
        '− ${_brl(1200)} de cashback',
      ]);
    });

    test('o cartão mostra o que cobra a mais', () {
      const price = WalletPrice(
        priceCents: 9000,
        cardFeeCents: 452,
        totalCents: 9452,
      );
      expect(price.baseCents, 9000);
      expect(lines(price, _card), [
        '${_brl(9000)} + ${_brl(452)} de taxas do cartão',
      ]);
    });

    test('com dois descontos a taxa do cartão entra na última linha', () {
      const price = WalletPrice(
        priceCents: 9000,
        codeDiscountCents: 450,
        cashbackCents: 1200,
        cardFeeCents: 379,
        totalCents: 7729,
      );
      final all = walletPriceLines(price, method: _card);
      expect(all.last.text, endsWith('+ ${_brl(379)} de taxas'));
      expect(all.last.kinds, {WalletLineKind.cashback, WalletLineKind.cardFee});
    });

    test('taxa de serviço e desconto de embaixador têm nome', () {
      const price = WalletPrice(
        priceCents: 9000,
        perkDiscountCents: 900,
        serviceFeeCents: 450,
        totalCents: 8550,
      );
      expect(lines(price), [
        '${_brl(9000)} − ${_brl(900)} de embaixador',
        'Inclui ${_brl(450)} de taxa de serviço',
      ]);
    });

    test('depois da cobrança o total é o do servidor, sem recalcular', () {
      final price = WalletPrice.charged(
        priceReais: 90,
        chargedReais: 71.11,
        cashbackReais: 12,
      );
      expect(price.totalCents, 7111);
      expect(price.total, _brl(7111));
    });

    test('o cartão de trás diz só a diferença', () {
      expect(walletBackSummary(_pix, cardFeeCents: 0), isNull);
      expect(
        walletBackSummary(_pix, cardFeeCents: 452),
        '${_brl(452)} a menos',
      );
      expect(
        walletBackSummary(_card, cardFeeCents: 452),
        '${_brl(452)} de taxas',
      );
    });
  });

  group('o prazo', () {
    final now = DateTime(2026, 12, 29, 11);
    WalletDeadline at(
      Duration? left, {
      WalletStage stage = WalletStage.choosing,
      int paid = 0,
      bool isInvite = false,
    }) => walletDeadline(
      stage: stage,
      deadline: left == null ? null : now.add(left),
      now: now,
      window: const Duration(minutes: 30),
      parts: 2,
      paidParts: paid,
      isWaitingInvite: isInvite,
    );

    test('conta, acende os gomos e avisa abaixo de dez minutos', () {
      final calm = at(const Duration(minutes: 27, seconds: 44));
      expect((calm.clock, calm.light), ('27:44', WalletLight.counting));
      expect(calm.litSegments, 28);
      expect(calm.spoken, 'Faltam 28 minutos para pagar');
      final low = at(const Duration(minutes: 9, seconds: 59));
      expect((low.light, low.detail), (WalletLight.low, 'Resta pouco'));
    });

    test('vaga e gomos nunca passam do limite', () {
      expect(at(const Duration(hours: 3)).litSegments, 30);
      expect(at(const Duration(seconds: -5)).clock, '00:00');
    });

    test('"não vence mais" só com uma parte paga de verdade', () {
      expect(at(null).title, 'Sem prazo');
      expect(at(null, isInvite: true).title, 'Vaga reservada');
      final secured = at(null, paid: 1);
      expect(secured.detail, 'Não vence mais');
      expect(secured.litSegments, 15);
    });

    test('fim de linha não conta nada', () {
      expect(
        at(const Duration(minutes: 5), stage: WalletStage.expired).clock,
        isNull,
      );
      expect(
        at(null, stage: WalletStage.confirmed, paid: 2).detail,
        '2 de 2 partes',
      );
    });

    test('horas e dias', () {
      expect(
        walletClock(const Duration(hours: 1, minutes: 12, seconds: 5)),
        '1:12:05',
      );
      expect(walletClock(const Duration(days: 2, hours: 3)), '2d 03h');
    });
  });

  group('os textos', () {
    test('dizem de quem é o valor', () {
      expect(_copy().payingFor(isFull: false), 'Sua parte na dupla com Bia');
      expect(_copy().payingFor(isFull: true), 'Sua parte e a de Bia');
      final team = _copy(kind: WalletKind.team, teamName: 'Areia Forte');
      expect(team.payingFor(isFull: true), 'A equipe Areia Forte inteira');
      expect(team.fullOption, 'Equipe inteira');
      expect(
        _copy(kind: WalletKind.individual).payingFor(isFull: false),
        'Sua inscrição',
      );
    });

    test('nome desconhecido não vira nome inventado', () {
      final copy = _copy(people: const [_mari, _unknown]);
      expect(copy.payingFor(isFull: false), 'Sua parte na dupla');
      expect(copy.pairLabel, isNull);
      expect(copy.paidAction, 'Chamar sua dupla para pagar');
      expect(
        copy.paidBody(isWholePaid: false, shareCents: 9000),
        contains('quando sua dupla pagar'),
      );
      expect(copy.confirmedBody, startsWith('Feminino Intermediário'));
    });

    test('solo sabe que quem entrar depois não paga', () {
      final solo = _copy(kind: WalletKind.solo, people: const [_mari]);
      expect(
        solo.settlementNote(isFull: true, shareCents: 9000),
        'Quem entrar depois não paga',
      );
      expect(
        solo.settlementNote(isFull: false, shareCents: 9000),
        'Quem entrar depois paga ${_brl(9000)}',
      );
      expect(
        solo.paidBody(isWholePaid: true, shareCents: 9000),
        contains('quem entrar com você não paga'),
      );
    });

    test('a confirmação concorda com o lugar e a categoria', () {
      expect(
        _copy().confirmedBody,
        'Bia e Mari no Feminino Intermediário, 16–17 Jan, na Arena Areia '
        'Viva.',
      );
      expect(
        _copy(categoryName: 'Dupla Mista', venue: 'CT Brava').confirmedBody,
        'Bia e Mari na Dupla Mista, 16–17 Jan, em CT Brava.',
      );
    });

    test('as mensagens levam torneio, categoria, valor e o código ou link', () {
      final code = _copy().codeMessage(totalCents: 9000, code: 'PIX123');
      expect(code, contains('Open de Verão'));
      expect(code, contains(_brl(9000)));
      expect(code, contains('PIX123'));
      final call = _copy().callMessage(shareCents: 9000, link: 'https://x.y');
      expect(call, contains('Open de Verão'));
      expect(call, contains('Feminino Intermediário'));
      expect(call, contains(_brl(9000)));
      expect(call, contains('https://x.y'));
    });

    test('o documento mostra só o fim', () {
      expect(walletDocumentTail('12345678909'), '789-09');
      expect(walletDocumentTail('11222333000181'), '0001-81');
      expect(walletDocumentTail('123'), '');
    });

    test('o cartão diz o que o gesto vai fazer', () {
      String hint(WalletCard card, {bool pay = false, bool swap = false}) =>
          walletSwipeHint(
            card,
            isPastPay: pay,
            isPastSwap: swap,
            canSwipe: true,
          );
      expect(hint(WalletCard.pix), 'Deslize para pagar');
      expect(hint(WalletCard.pix, pay: true), 'Solte para pagar');
      expect(hint(WalletCard.card, swap: true), 'Solte para trocar');
      expect(hint(WalletCard.free, pay: true), 'Solte para confirmar');
      expect(
        walletSwipeHint(
          WalletCard.pix,
          isPastPay: false,
          isPastSwap: false,
          canSwipe: false,
        ),
        '',
      );
    });
  });
}
