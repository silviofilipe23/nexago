import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_review_island/agenda_review_invite.dart';

/// Apoio dos testes da ilha de avaliação da Agenda.

/// Nome longo de arena e de quadra; quatro dias antes do "agora" dos testes
/// da Agenda.
const otherReview = PendingArenaReview(
  bookingId: 'reserva-08',
  arenaId: 'arena-bpz',
  arenaName: 'Arena Beach Point Zona Sul',
  courtName: 'Quadra Central 1',
  dateRaw: '2027-01-08',
  startTime: '20:00',
  endTime: '21:30',
  sport: 'beachTennis',
);

/// De verdade no passado: a tela de avaliar confere o horário no relógio do
/// aparelho, e não no dos testes da Agenda.
const playedReview = PendingArenaReview(
  bookingId: 'reserva-jan',
  arenaId: 'arena-litoral',
  arenaName: 'Arena Litoral',
  courtName: 'Quadra 1',
  dateRaw: '2026-01-09',
  startTime: '09:00',
  endTime: '10:00',
);

final islandCapsule = find.byType(AgendaReviewInvite);
final islandDismiss = find.byKey(const ValueKey('agenda-review-dismiss'));
final islandUndo = find.byKey(const ValueKey('agenda-review-undo'));

Finder islandStar(int star) => find.byKey(ValueKey('agenda-review-star-$star'));

/// Deixa a ilha chegar ao tamanho dela.
Future<void> settleIsland(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Da nota à tela aberta (ou da volta à ilha): o instante de espera e a
/// passagem inteira.
Future<void> openFromIsland(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Vibrações pedidas daqui em diante.
List<String> hapticsOf(WidgetTester tester) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      calls.add(call.arguments as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}
