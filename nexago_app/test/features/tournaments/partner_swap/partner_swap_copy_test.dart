import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/partner_swap/partner_swap_copy.dart';
import 'package:nexago_app/features/tournaments/domain/partner_swap/partner_swap_roster.dart';
import 'package:nexago_app/features/tournaments/domain/registration_partner_seat/partner_seat_person.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'partner_swap_test_support.dart';

PartnerSeatPerson _person(String uid) =>
    partnerSwapPerson(uid, null, sport: '', name: swapNames[uid]);

PartnerSwapRoster _roster(
  MyTournamentRegistration registration, {
  String myUid = 'bia',
}) => PartnerSwapRoster.of(
  registration,
  profiles: const {},
  myUid: myUid,
  tournamentSport: '',
);

PartnerSwapCopy _copy({
  String leaving = 'mari',
  List<String> staying = const ['bia'],
  bool isTeam = false,
  PartnerSwapPayment payment = PartnerSwapPayment.paid,
  bool hasEntering = true,
}) => PartnerSwapCopy(
  leaving: _person(leaving),
  staying: [for (final uid in staying) _person(uid)],
  entering: hasEntering ? _person('carol') : null,
  myUid: 'bia',
  isTeam: isTeam,
  teamName: isTeam ? 'Areia Braba' : null,
  payment: payment,
  entryFee: 180,
);

/// O `R$` do app separa com espaço que não quebra.
String _plain(String? text) => (text ?? '').replaceAll('\u00a0', ' ');

void main() {
  group('PartnerSwapPayment', () {
    test('segue o que a inscrição diz', () {
      PartnerSwapPayment of(MyTournamentRegistration? registration) =>
          PartnerSwapPayment.of(registration);

      expect(of(null), PartnerSwapPayment.unpaid);
      expect(of(swapRegistration()), PartnerSwapPayment.paid);
      expect(of(swapRegistration(entryFee: 0)), PartnerSwapPayment.free);
      expect(of(swapRegistration(isPaid: false)), PartnerSwapPayment.unpaid);
      expect(
        of(swapRegistration(isPaid: false, hasPartialPayment: true)),
        PartnerSwapPayment.partial,
      );
    });
  });

  group('PartnerSwapRoster', () {
    test('na dupla, eu venho primeiro e quem sai é a outra pessoa', () {
      final roster = _roster(swapRegistration(uids: const ['mari', 'bia']));

      expect(roster.members.map((person) => person.userId), ['bia', 'mari']);
      expect(roster.firstToLeave, 'mari');
      expect(roster.block, isNull);
      expect(roster.unitName, 'dupla');
    });

    test('na equipe é preciso apontar quem sai', () {
      final roster = _roster(swapTeam(const ['bia', 'mari', 'ju', 'lu']));

      expect(roster.isTeam, isTrue);
      expect(roster.unitName, 'Areia Braba');
      expect(roster.firstToLeave, isNull);
      expect(roster.without('mari'), hasLength(3));
    });

    test('quem não criou a equipe não troca', () {
      final roster = _roster(
        swapTeam(const ['bia', 'mari', 'ju', 'lu']),
        myUid: 'mari',
      );
      expect(roster.block, PartnerSwapBlock.notCaptain);
    });

    test('quem está fora da inscrição não troca', () {
      final roster = _roster(swapRegistration(), myUid: 'ju');
      expect(roster.block, PartnerSwapBlock.unavailable);
    });

    test('sem perfil nem nome, a pessoa é Atleta', () {
      expect(partnerSwapPerson('x', null, sport: '').name, 'Atleta');
    });
  });

  group('PartnerSwapCopy', () {
    test('com quem sai e quem entra', () {
      final copy = _copy();
      expect(copy.title, ['Sai Mari,', 'entra Carol']);
    });

    test('sem quem entra, a pergunta', () {
      expect(_copy(hasEntering: false).title, [
        'Quem entra',
        'no lugar de Mari?',
      ]);
    });

    test('no próprio lugar, fala com quem está com o aparelho', () {
      final copy = _copy(leaving: 'bia', staying: const ['mari']);
      expect(copy.title, ['Carol joga', 'com Mari']);
      expect(copy.leavingPlate, 'Você sai');
      expect(copy.silence, 'Mari só recebe aviso quando Carol aceitar');
    });

    test('na equipe, o nome dela', () {
      final copy = _copy(isTeam: true, staying: const ['bia', 'ju', 'lu']);
      expect(copy.stayingLabel, 'Areia Braba');
      expect(copy.header, 'Trocar na equipe');
    });

    test('o dinheiro de cada situação', () {
      String money(PartnerSwapPayment payment) =>
          _plain(_copy(payment: payment).money);

      expect(money(PartnerSwapPayment.paid), contains(r'R$ 180,00 pagos'));
      expect(money(PartnerSwapPayment.unpaid), contains(r'R$ 90,00'));
      expect(_copy(payment: PartnerSwapPayment.free).money, isNull);
    });
  });
}
