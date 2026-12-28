import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/club_session_board.dart';

import 'club_session_test_support.dart';

List<ClubSlot> _slots(
  ArenaClubSession session,
  List<ClubParticipant>? list, {
  bool canJoin = true,
}) =>
    buildClubSlots(
      session: session,
      participants: list,
      myId: testMyId,
      canJoin: canJoin,
    );

int _count(List<ClubSlot> slots, ClubSlotKind kind) =>
    slots.where((s) => s.kind == kind).length;

void main() {
  group('buildClubSlots', () {
    test('segue a ordem de entrada e numera de 1 até a capacidade', () {
      final slots = _slots(testSession(), [...testConfirmed, testPending]);

      expect([for (final s in slots) s.number], [for (var i = 1; i <= 16; i++) i]);
      expect([for (final s in slots.take(11)) s.label], testNames);
      expect(slots[11].kind, ClubSlotKind.pending);
      expect(slots[12].label, 'Sua vaga');
      expect([for (final s in slots.skip(13)) s.label], everyElement('Livre'));
    });

    test('quem confirma o PIX fica na mesma vaga', () {
      final before = _slots(testSession(), [testPending, ...testConfirmed]);
      final after = _slots(
        testSession(confirmed: 12, pending: 0),
        [testParticipant('Nico'), ...testConfirmed],
      );

      expect(before.first.kind, ClubSlotKind.pending);
      expect(after.first.label, 'Nico');
      expect(after.first.number, before.first.number);
    });

    test('pendente de outra pessoa é anônimo, o meu é meu', () {
      final slots = _slots(
        testSession(pending: 2),
        [...testConfirmed, testPending, testMe(status: 'pending_payment')],
        canJoin: false,
      );

      expect(slots[11].participant, isNull);
      expect(slots[11].isMine, isFalse);
      expect(slots[12].participant?.athleteName, 'Sil');
      expect(slots[12].isMine, isTrue);
      expect(slots[12].label, 'Aguardando PIX');
      expect(slots.any((s) => s.isNext), isFalse);
    });

    test('sem a lista de nomes, as vagas saem ocupadas e nenhuma se perde', () {
      final slots = _slots(testSession(), null, canJoin: false);

      expect(slots, hasLength(16));
      expect(_count(slots, ClubSlotKind.taken), 11);
      expect(_count(slots, ClubSlotKind.pending), 1);
      expect(_count(slots, ClubSlotKind.free), 4);
    });

    test('capacidade 0 não desenha vaga', () {
      expect(
        _slots(testSession(capacity: 0, confirmed: 0, pending: 0), []),
        isEmpty,
      );
    });

    test('gente além da capacidade aparece e não sobra vaga livre', () {
      final slots = _slots(
        testSession(capacity: 8),
        [...testConfirmed, testPending],
      );

      expect(slots, hasLength(12));
      expect(_count(slots, ClubSlotKind.free), 0);
    });

    test('livres nunca passam das vagas da sessão', () {
      // A lista ainda não recebeu dois que a sessão já conta.
      final slots = _slots(testSession(confirmed: 13), testConfirmed);

      expect(_count(slots, ClubSlotKind.free), 2);
      expect(_count(slots, ClubSlotKind.taken), 2);
    });

    test('quem saiu, expirou ou foi estornado não ocupa vaga', () {
      final slots = _slots(testSession(confirmed: 0, pending: 0), [
        for (final status in ['expired', 'canceled', 'canceled_refunded'])
          testParticipant(status, status: status),
      ]);

      expect(_count(slots, ClubSlotKind.free), 16);
    });

    test('cancelada e concluída deixam as vazias fechadas', () {
      for (final status in ['canceled', 'completed']) {
        final slots = _slots(
          testSession(status: status, confirmed: 0, pending: 0),
          const [],
          canJoin: false,
        );
        expect(_count(slots, ClubSlotKind.closed), 16, reason: status);
      }
    });
  });

  test('ação: a mesma precedência de sempre', () {
    final full = testSession(confirmed: 16, pending: 0);
    final canceled = testSession(status: 'canceled');
    final pendingMe = testMe(status: 'pending_payment');

    expect(clubSessionActionFor(canceled, testMe()), ClubSessionAction.closed);
    expect(
      clubSessionActionFor(testSession(status: 'completed'), null),
      ClubSessionAction.closed,
    );
    expect(clubSessionActionFor(full, testMe()), ClubSessionAction.inList);
    expect(clubSessionActionFor(full, pendingMe), ClubSessionAction.pay);
    expect(clubSessionActionFor(full, null), ClubSessionAction.full);
    expect(clubSessionActionFor(testSession(), null), ClubSessionAction.join);
    expect(
      clubSessionActionFor(testSession(), testMe(status: 'expired')),
      ClubSessionAction.join,
    );
  });

  test('leitor de tela diz vaga, quem e estado', () {
    final slots = _slots(testSession(), [...testConfirmed, testPending]);

    expect(slots[2].spokenLabel(canJoin: true), 'Vaga 3, Nanda, confirmado');
    expect(slots[11].spokenLabel(canJoin: true), 'Vaga 12, aguardando PIX');
    expect(
      slots[12].spokenLabel(canJoin: true),
      'Vaga 13, livre, entrar na lista',
    );
    expect(slots[12].spokenLabel(canJoin: false), 'Vaga 13, livre');
  });

  test('contagem usa a lista e, sem ela, o número da sessão', () {
    expect(
      clubConfirmedCount(testSession(), [...testConfirmed, testPending]),
      11,
    );
    expect(clubConfirmedCount(testSession(), null), 11);
  });

  test('tom da ficha é estável e usa a paleta inteira', () {
    expect(clubToneIndex('sil', 16), clubToneIndex('sil', 16));
    final tones = {for (var i = 0; i < 400; i++) clubToneIndex('uid-$i', 16)};
    expect(tones, hasLength(16));
  });
}
