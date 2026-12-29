import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_review_island/agenda_review_island_controller.dart';

PendingArenaReview _review(String id) => PendingArenaReview(
  bookingId: id,
  arenaId: 'a1',
  arenaName: 'Arena CFC',
  courtName: 'Quadra 2',
  dateRaw: '2026-12-27',
  startTime: '18:00',
  endTime: '19:00',
);

void main() {
  late List<String> dismissed;
  late AgendaReviewIslandController island;

  setUp(() {
    dismissed = [];
    island = AgendaReviewIslandController(onDismissed: dismissed.add);
  });

  // testWidgets só pelo relógio falso.
  void timed(String name, Future<void> Function(WidgetTester tester) body) =>
      testWidgets(name, (tester) async {
        await body(tester);
        island.dispose();
      });

  timed('em repouso acompanha a reserva que o app oferecer', (_) async {
    expect(island.visible, isFalse);
    island.offer(_review('b1'));
    expect(island.review?.bookingId, 'b1');
    island.offer(_review('b2'));
    expect(island.review?.bookingId, 'b2');
    island.offer(null);
    expect(island.visible, isFalse);
  });

  timed('"Agora não" só vale quando os 6 segundos acabam', (tester) async {
    island
      ..offer(_review('b1'))
      ..dismiss();
    expect(island.phase, AgendaReviewIslandPhase.dismissed);
    await tester.pump(const Duration(milliseconds: 5900));
    expect(dismissed, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    expect(dismissed, ['b1']);
    expect(island.phase, AgendaReviewIslandPhase.gone);
  });

  timed('Desfazer devolve o convite e nada é gravado', (tester) async {
    island
      ..offer(_review('b1'))
      ..dismiss()
      ..undo();
    expect(island.phase, AgendaReviewIslandPhase.invite);
    expect(island.review?.bookingId, 'b1');
    await tester.pump(const Duration(seconds: 10));
    expect(dismissed, isEmpty);
  });

  timed('sair da tela antes dos 6 segundos já vale a dispensa', (_) async {
    island
      ..offer(_review('b1'))
      ..dismiss()
      ..settle();
    expect(dismissed, ['b1']);
    expect(island.phase, AgendaReviewIslandPhase.gone);
  });

  timed('a página que se desmonta leva a dispensa em aberto, uma vez só', (
    tester,
  ) async {
    island
      ..offer(_review('b1'))
      ..dismiss();
    expect(island.takeDismissal(), 'b1');
    expect(island.takeDismissal(), isNull);
    await tester.pump(const Duration(seconds: 10));
    expect(dismissed, isEmpty);
  });

  timed('voltar sem enviar devolve o convite sem nota', (_) async {
    island
      ..offer(_review('b1'))
      ..rate(4);
    expect(island.phase, AgendaReviewIslandPhase.opened);
    expect(island.rating, 4);
    island.cameBack();
    expect(island.phase, AgendaReviewIslandPhase.invite);
    expect(island.rating, isNull);
  });

  timed('enviada: confirma por 4 segundos e some', (tester) async {
    island
      ..offer(_review('b1'))
      ..rate(5)
      ..confirmSent();
    expect(island.phase, AgendaReviewIslandPhase.sent);
    await tester.pump(const Duration(milliseconds: 3900));
    expect(island.visible, isTrue);
    await tester.pump(const Duration(milliseconds: 200));
    expect(island.visible, isFalse);
  });

  timed('a próxima da fila não entra depois de enviar nem de dispensar', (
    tester,
  ) async {
    island
      ..offer(_review('b1'))
      ..rate(5)
      // A lista do app já anda com a tela de avaliar aberta.
      ..offer(_review('b2'))
      ..confirmSent()
      ..offer(_review('b2'));
    expect(island.review?.bookingId, 'b1');
    await tester.pump(const Duration(seconds: 5));
    island.offer(_review('b2'));
    expect(island.visible, isFalse);
  });

  timed('durante a dispensa não abre nem dispensa de novo', (_) async {
    island
      ..offer(_review('b1'))
      ..dismiss()
      ..rate(3);
    expect(island.phase, AgendaReviewIslandPhase.dismissed);
    expect(island.rating, isNull);
  });
}
