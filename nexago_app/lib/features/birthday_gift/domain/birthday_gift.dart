import 'package:cloud_firestore/cloud_firestore.dart';

/// Quanto tempo o "só parabéns" (sem cupom) fica na Início.
const int birthdayGreetingVisibleDays = 3;

enum BirthdayGiftStatus { sent, greeting, held, unknown }

BirthdayGiftStatus _statusOf(Object? raw) => switch (raw) {
      'sent' => BirthdayGiftStatus.sent,
      'greeting' => BirthdayGiftStatus.greeting,
      'held' => BirthdayGiftStatus.held,
      _ => BirthdayGiftStatus.unknown,
    };

/// Cupom pessoal da Loja dado no aniversário.
class BirthdayCoupon {
  const BirthdayCoupon({
    required this.code,
    required this.percent,
    required this.minOrderCents,
    required this.expiresOn,
  });

  final String code;
  final int percent;
  final int? minOrderCents;

  /// Último dia de uso (inclusivo), data civil de São Paulo.
  final DateTime expiresOn;

  static BirthdayCoupon? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final code = raw['code'];
    final percent = raw['percent'];
    final expires = DateTime.tryParse('${raw['expiresOn'] ?? ''}');
    if (code is! String || code.isEmpty || percent is! num || expires == null) {
      return null;
    }
    final min = raw['minOrderCents'];
    return BirthdayCoupon(
      code: code,
      percent: percent.toInt(),
      minOrderCents: min is num && min > 0 ? min.toInt() : null,
      expiresOn: DateTime(expires.year, expires.month, expires.day),
    );
  }
}

/// O presente do ano (`birthdayGiftGrants/{ano}_{uid}`), gravado pelo servidor.
class BirthdayGift {
  const BirthdayGift({
    required this.id,
    required this.year,
    required this.status,
    required this.birthday,
    required this.title,
    required this.body,
    required this.coupon,
    required this.openedAt,
  });

  final String id;
  final int year;
  final BirthdayGiftStatus status;

  /// Dia comemorado (data civil).
  final DateTime birthday;
  final String title;
  final String body;
  final BirthdayCoupon? coupon;
  final DateTime? openedAt;

  static BirthdayGift? fromMap(String id, Map<String, dynamic> data) {
    final year = data['year'];
    final birthday = DateTime.tryParse('${data['birthday'] ?? ''}');
    if (year is! num || birthday == null) return null;
    final opened = data['openedAt'];
    return BirthdayGift(
      id: id,
      year: year.toInt(),
      status: _statusOf(data['status']),
      birthday: DateTime(birthday.year, birthday.month, birthday.day),
      title: '${data['title'] ?? ''}'.trim(),
      body: '${data['body'] ?? ''}'.trim(),
      coupon: BirthdayCoupon.fromMap(data['gift']),
      openedAt: opened is Timestamp ? opened.toDate() : null,
    );
  }

  bool get isDelivered =>
      status == BirthdayGiftStatus.sent ||
      status == BirthdayGiftStatus.greeting;

  /// Último dia em que o card aparece na Início.
  DateTime get visibleUntil =>
      coupon?.expiresOn ??
      birthday.add(const Duration(days: birthdayGreetingVisibleDays - 1));

  /// Entregue e dentro do prazo (o dia todo do último dia conta).
  bool isActiveOn(DateTime now) {
    if (!isDelivered) return false;
    final today = DateTime(now.year, now.month, now.day);
    return !today.isBefore(birthday) && !today.isAfter(visibleUntil);
  }

  /// Dias até o cupom vencer contando hoje (vence hoje = 1); `null` sem cupom.
  int? daysLeft(DateTime now) {
    final c = coupon;
    if (c == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    return c.expiresOn.difference(today).inDays + 1;
  }
}

/// O presente que a Início mostra: o mais recente entre os anos olhados que
/// ainda está valendo (aniversário em dezembro vale em janeiro).
BirthdayGift? activeBirthdayGift(Iterable<BirthdayGift?> gifts, DateTime now) {
  final active =
      gifts.whereType<BirthdayGift>().where((g) => g.isActiveOn(now));
  if (active.isEmpty) return null;
  return active.reduce((a, b) => a.year >= b.year ? a : b);
}

/// `DD/MM`.
String birthdayDayMonth(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// "faltam 30 dias", "último dia", "venceu".
String birthdayDaysLeftLabel(int? daysLeft) {
  if (daysLeft == null) return '';
  if (daysLeft <= 0) return 'venceu';
  if (daysLeft == 1) return 'último dia';
  return 'faltam $daysLeft dias';
}

/// R$ sem centavos quando redondo ("R$ 80", "R$ 79,90").
String birthdayBrl(int cents) {
  final reais = cents ~/ 100;
  final rest = cents % 100;
  return rest == 0
      ? 'R\$ $reais'
      : 'R\$ $reais,${rest.toString().padLeft(2, '0')}';
}
