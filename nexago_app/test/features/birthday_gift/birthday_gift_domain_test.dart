import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/birthday_gift/domain/birthday_gift.dart';

Map<String, dynamic> grantMap({
  int year = 2026,
  String status = 'sent',
  String birthday = '2026-12-10',
  Map<String, dynamic>? gift = const {
    'code': 'NIVERABC234',
    'percent': 15,
    'minOrderCents': 8000,
    'expiresOn': '2027-01-08',
  },
  Object? openedAt,
}) =>
    {
      'uid': 'u1',
      'year': year,
      'status': status,
      'birthday': birthday,
      'title': 'Parabéns, Marina!',
      'body': 'Seu presente de aniversário chegou.',
      'gift': gift,
      'openedAt': openedAt,
    };

void main() {
  group('BirthdayGift.fromMap', () {
    test('lê o presente com cupom', () {
      final g = BirthdayGift.fromMap('2026_u1', grantMap())!;
      expect(g.status, BirthdayGiftStatus.sent);
      expect(g.coupon?.code, 'NIVERABC234');
      expect(g.coupon?.minOrderCents, 8000);
      expect(g.coupon?.expiresOn, DateTime(2027, 1, 8));
      expect(g.openedAt, isNull);
    });

    test('lê a abertura e aceita presente sem cupom', () {
      final g = BirthdayGift.fromMap(
        'x',
        grantMap(
          status: 'greeting',
          gift: null,
          openedAt: Timestamp.fromDate(DateTime(2026, 12, 10, 9)),
        ),
      )!;
      expect(g.coupon, isNull);
      expect(g.openedAt, DateTime(2026, 12, 10, 9));
    });

    test('sem ano ou dia comemorado, não há presente', () {
      expect(BirthdayGift.fromMap('x', {'status': 'sent'}), isNull);
    });
  });

  group('quando aparece', () {
    final gift = BirthdayGift.fromMap('a', grantMap())!;

    test('do dia do aniversário até o último dia do cupom', () {
      expect(gift.isActiveOn(DateTime(2026, 12, 9, 23)), isFalse);
      expect(gift.isActiveOn(DateTime(2026, 12, 10, 9)), isTrue);
      expect(gift.isActiveOn(DateTime(2027, 1, 8, 23, 59)), isTrue);
      expect(gift.isActiveOn(DateTime(2027, 1, 9)), isFalse);
    });

    test('só parabéns fica 3 dias', () {
      final greeting = BirthdayGift.fromMap(
        'b',
        grantMap(status: 'greeting', gift: null),
      )!;
      expect(greeting.isActiveOn(DateTime(2026, 12, 12)), isTrue);
      expect(greeting.isActiveOn(DateTime(2026, 12, 13)), isFalse);
    });

    test('segurado não aparece', () {
      final held = BirthdayGift.fromMap('c', grantMap(status: 'held'))!;
      expect(held.isActiveOn(DateTime(2026, 12, 10)), isFalse);
    });

    test('em janeiro vale o presente do ano passado', () {
      final active = activeBirthdayGift([
        null,
        gift,
      ], DateTime(2027, 1, 3));
      expect(active?.year, 2026);
    });
  });

  test('dias restantes e rótulos', () {
    final gift = BirthdayGift.fromMap('a', grantMap())!;
    expect(gift.daysLeft(DateTime(2026, 12, 10)), 30);
    expect(birthdayDaysLeftLabel(30), 'faltam 30 dias');
    expect(birthdayDaysLeftLabel(1), 'último dia');
    expect(birthdayDaysLeftLabel(0), 'venceu');
    expect(birthdayDayMonth(DateTime(2027, 1, 8)), '08/01');
    expect(birthdayBrl(8000), 'R\$ 80');
    expect(birthdayBrl(7990), 'R\$ 79,90');
  });
}
