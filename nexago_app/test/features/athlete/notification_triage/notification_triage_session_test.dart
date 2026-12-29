import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';

void main() {
  const empty = NotificationTriageSession();

  test('gestos devolvem uma sessão nova e não mexem na anterior', () {
    final deferred = empty.defer('a');

    expect(empty.order.deferred, isEmpty);
    expect(deferred.order.deferred, ['a']);
  });

  test('adiar de novo manda para o fim', () {
    expect(empty.defer('a').defer('b').defer('a').order.deferred, ['b', 'a']);
  });

  test('adiar tira da frente; trazer tira dos adiados', () {
    final front = empty.bringToFront('a').bringToFront('b');
    expect(front.order.front, ['b', 'a']);
    expect(front.defer('b').order.front, ['a']);
    expect(front.defer('b').bringToFront('b').order.deferred, isEmpty);
  });

  test('pilha abre e recolhe', () {
    final open = empty.togglePile('copa');

    expect(open.openPiles, {'copa'});
    expect(open.togglePile('copa').openPiles, isEmpty);
  });

  test('desfazer devolve só a última dispensa', () {
    final session = empty
        .dismiss(const {'a'}, TriageDismissalKind.single)
        .closeUndo()
        .dismiss(const {'b', 'c'}, TriageDismissalKind.news);

    expect(session.dismissedIds, {'a', 'b', 'c'});
    expect(session.undo?.label, 'Novidades limpas');

    final undone = session.undoDismissal();
    expect(undone.dismissedIds, {'a'});
    expect(undone.undo, isNull);
    expect(undone.undoDismissal().dismissedIds, {'a'});
  });

  test('gravação que falhou devolve a notificação', () {
    final session = empty
        .dismiss(const {'a', 'b'}, TriageDismissalKind.pile)
        .closeUndo()
        .restore('a');

    expect(session.dismissedIds, {'b'});
  });

  test('copyWith troca só o que recebe, inclusive limpando o desfazer', () {
    final session = empty.defer('a').dismiss(const {
      'b',
    }, TriageDismissalKind.single);

    final next = session.copyWith(unreadOnly: true, undo: () => null);

    expect(next.unreadOnly, isTrue);
    expect(next.undo, isNull);
    expect(next.order.deferred, ['a']);
    expect(next.dismissedIds, {'b'});
  });

  test('recusa que falhou some da sessão', () {
    final session = empty.withDecline('a', TriageDeclineStage.sending);

    expect(session.declines, {'a': TriageDeclineStage.sending});
    expect(session.withDecline('a', null).declines, isEmpty);
  });

  test('uma linha dispensada tem o rótulo do aviso', () {
    expect(
      empty.dismiss(const {'a'}, TriageDismissalKind.single).undo?.label,
      'Dispensada',
    );
  });
}
