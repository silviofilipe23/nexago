import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/athlete/data/athlete_notifications_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';

import 'notification_triage_test_support.dart';

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// A tela aberta: assiste a triagem e fala com o controlador.
class _Screen {
  _Screen(List<AthleteInboxNotification> items, {Stream<User?>? auth})
    : inbox = FakeInbox(items) {
    container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(
          (ref) => auth ?? Stream.value(MockUser(uid: 'caio')),
        ),
        athleteNotificationsRepositoryProvider.overrideWithValue(inbox),
        tournamentPartnerInviteServiceProvider.overrideWithValue(service),
        tournamentDetailProvider.overrideWith((ref, id) {
          detailReads.add(id);
          return Stream.value(null);
        }),
        notificationTriageClockProvider.overrideWithValue(time.clock),
        notificationTriageTimerProvider.overrideWithValue(time.timer),
      ],
    );
    addTearDown(container.dispose);
    open();
  }

  final FakeInbox inbox;
  final service = FakeInviteService();
  final time = FakeTime();
  final detailReads = <String>[];
  late final ProviderContainer container;
  late ProviderSubscription<AsyncValue<NotificationTriage>> _subscription;

  void open() => _subscription = container.listen(
    notificationTriageProvider,
    (_, _) {},
    fireImmediately: true,
  );

  Future<void> close() async {
    _subscription.close();
    await _settle();
  }

  NotificationTriage get triage =>
      container.read(notificationTriageProvider).requireValue;

  NotificationTriageController get controller =>
      container.read(notificationTriageControllerProvider.notifier);
}

Future<_Screen> _open(
  List<AthleteInboxNotification> items, {
  Stream<User?>? auth,
}) async {
  final screen = _Screen(items, auth: auth);
  await _settle();
  return screen;
}

List<AthleteInboxNotification> _items() => [
  bookingReminder('jogo'),
  partnerInvite('convite'),
  paymentReminder('conta'),
  triageNotification('ranking', ago: const Duration(hours: 4)),
  tournamentNews('c1', ago: const Duration(hours: 5)),
  tournamentNews('c2', ago: const Duration(hours: 6)),
  tournamentNews('c3', ago: const Duration(hours: 7), read: true),
];

void main() {
  group('triagem', () {
    test('sem sessão resolvida fica carregando, não "tudo em dia"', () async {
      final screen = await _open(_items(), auth: const Stream.empty());

      expect(
        screen.container.read(notificationTriageProvider).isLoading,
        isTrue,
      );
      expect(
        screen.container.read(notificationTriageProvider).hasValue,
        isFalse,
      );
    });

    test('monta baralho e novidades do inbox ao vivo', () async {
      final screen = await _open(_items());

      expect(deckIds(screen.triage), ['jogo', 'convite', 'conta']);
      expect(newsIds(screen.triage), ['ranking', 'copa[c1,c2,c3]']);

      screen.inbox.emit([partnerInvite('novo')]);
      await _settle();
      expect(deckIds(screen.triage), ['novo']);
    });

    test('lê o torneio só quando ele tem pilha', () async {
      final screen = await _open(_items());
      expect(screen.detailReads, ['copa']);

      final noPile = await _open([paymentReminder('conta')]);
      expect(noPile.detailReads, isEmpty);
    });

    test(
      'a contagem anda com o minuto e o cartão sai na hora do jogo',
      () async {
        final screen = await _open([bookingReminder('jogo')]);
        expect(screen.triage.deck.single.countdownLabel, '50 min');

        screen.time.elapse(const Duration(minutes: 1));
        expect(screen.triage.deck.single.countdownLabel, '49 min');

        screen.time.elapse(const Duration(minutes: 49));
        expect(screen.triage.deck, isEmpty);
        expect(newsIds(screen.triage), ['jogo']);
      },
    );
  });

  test(
    'inbox que falha antes de chegar vira erro, não "tudo em dia"',
    () async {
      final screen = _Screen(_items());
      screen.inbox.openFailure = StateError('sem rede');
      await _settle();

      final triage = screen.container.read(notificationTriageProvider);
      expect(triage.hasError, isTrue);
      expect(triage.hasValue, isFalse);
    },
  );

  test('erro ou recarga depois do primeiro valor não apaga a tela', () async {
    final auth = StreamController<User?>();
    addTearDown(auth.close);
    final screen = await _open(_items(), auth: auth.stream);
    auth.add(MockUser(uid: 'caio'));
    await _settle();
    final seen = <AsyncValue<NotificationTriage>>[];
    screen.container.listen(
      notificationTriageProvider,
      (_, next) => seen.add(next),
    );

    // O login reemite o mesmo atleta (token novo) e o inbox recarrega.
    auth.add(MockUser(uid: 'caio'));
    await _settle();
    screen.inbox.emitError(StateError('sem rede'));
    await _settle();

    expect(seen.where((value) => !value.hasValue), isEmpty);
    expect(deckIds(screen.triage), ['jogo', 'convite', 'conta']);
  });

  group('baralho', () {
    test('adia, traz para a frente e lembra a ordem ao reabrir', () async {
      final screen = await _open(_items());

      screen.controller.defer('jogo');
      expect(deckIds(screen.triage), ['convite', 'conta', 'jogo']);
      screen.controller.bringToFront('conta');
      expect(deckIds(screen.triage), ['conta', 'convite', 'jogo']);

      await screen.close();
      screen.open();
      await _settle();
      expect(deckIds(screen.triage), ['conta', 'convite', 'jogo']);
      expect(screen.inbox.writes, isEmpty);
    });
  });

  group('lidas', () {
    test('marcar lida tira o cartão do baralho e grava uma vez', () async {
      final screen = await _open(_items());

      await screen.controller.markRead('conta');
      await screen.controller.markRead('conta');
      await _settle();

      expect(screen.inbox.writes, ['read:conta']);
      expect(deckIds(screen.triage), ['jogo', 'convite']);
      expect(newsIds(screen.triage), contains('conta'));
    });

    test('marca as não lidas da pilha', () async {
      final screen = await _open(_items());

      await screen.controller.markPileRead('copa');
      await screen.controller.markPileRead('nao-existe');

      expect(screen.inbox.writes, ['readAll:c1,c2']);
    });

    test('ler tudo poupa o que espera resposta e desliga o filtro', () async {
      final screen = await _open(_items());
      screen.controller.toggleUnreadOnly();
      expect(screen.triage.unreadOnly, isTrue);

      final error = await screen.controller.readAll();
      await _settle();

      expect(error, isNull);
      expect(screen.inbox.writes, ['readAll:jogo,ranking,c1,c2']);
      expect(deckIds(screen.triage), ['convite', 'conta']);
      expect(screen.triage.unreadOnly, isFalse);
      expect(screen.triage.unreadCount, 2);
    });

    test('ler tudo que falha devolve mensagem amigável', () async {
      final screen = await _open(_items());
      screen.inbox.failure = TimeoutException('x');

      expect(
        await screen.controller.readAll(),
        'Não foi possível marcar tudo como lido. '
        'Sem conexão. Confira sua internet e tente de novo.',
      );
    });

    test('marcar lida que falha não estoura na tela', () async {
      final screen = await _open(_items());
      screen.inbox.failure = StateError('boom');

      await expectLater(screen.controller.markRead('conta'), completes);
    });
  });

  group('pilha', () {
    test('abre e recolhe', () async {
      final screen = await _open(_items());
      TriageNewsPile pile() => screen.triage.news.last as TriageNewsPile;

      screen.controller.togglePile('copa');
      expect(pile().isOpen, isTrue);
      screen.controller.togglePile('copa');
      expect(pile().isOpen, isFalse);
    });
  });

  group('dispensar com desfazer', () {
    test('some na hora e só grava depois de 5 s', () async {
      final screen = await _open(_items());

      screen.controller.dismiss('ranking');
      expect(newsIds(screen.triage), ['copa[c1,c2,c3]']);
      expect(screen.triage.undo?.label, 'Dispensada');

      screen.time.elapse(const Duration(milliseconds: 4999));
      expect(screen.inbox.writes, isEmpty);

      screen.time.elapse(const Duration(milliseconds: 1));
      await _settle();
      expect(screen.inbox.writes, ['dismiss:ranking']);
      expect(screen.triage.undo, isNull);
      expect(newsIds(screen.triage), ['copa[c1,c2,c3]']);
    });

    test('desfazer devolve ao lugar e nunca grava', () async {
      final screen = await _open(_items());

      screen.controller.dismiss('convite');
      expect(deckIds(screen.triage), ['jogo', 'conta']);
      screen.controller.undoDismissal();
      expect(deckIds(screen.triage), ['jogo', 'convite', 'conta']);

      screen.time.elapse(const Duration(seconds: 10));
      await screen.close();
      expect(screen.inbox.writes, isEmpty);
    });

    test('limpar pilha dispensa todas dela', () async {
      final screen = await _open(_items());

      screen.controller.dismissPile('copa');
      expect(newsIds(screen.triage), ['ranking']);
      screen.time.elapse(kTriageUndoWindow);
      await _settle();

      expect(screen.inbox.writes, ['dismiss:c1', 'dismiss:c2', 'dismiss:c3']);
    });

    test('limpar novidades não toca no baralho', () async {
      final screen = await _open(_items());

      screen.controller.clearNews();
      expect(screen.triage.news, isEmpty);
      expect(screen.triage.undo?.label, 'Novidades limpas');
      expect(deckIds(screen.triage), ['jogo', 'convite', 'conta']);
      screen.time.elapse(kTriageUndoWindow);
      await _settle();

      expect(screen.inbox.writes, hasLength(4));
    });

    test('com o filtro ligado, limpa só as que estão à vista', () async {
      final screen = await _open(_items());
      screen.controller.toggleUnreadOnly();

      screen.controller.clearNews();

      expect(screen.triage.undo?.ids, {'ranking', 'c1', 'c2'});
    });

    test('dispensar outra grava a anterior e abre um novo prazo', () async {
      final screen = await _open(_items());

      screen.controller.dismiss('ranking');
      screen.time.elapse(const Duration(seconds: 3));
      screen.controller.dismiss('conta');
      await _settle();
      expect(screen.inbox.writes, ['dismiss:ranking']);

      screen.time.elapse(const Duration(seconds: 3));
      expect(screen.triage.undo?.ids, {'conta'});

      screen.controller.undoDismissal();
      expect(deckIds(screen.triage), contains('conta'));
      expect(newsIds(screen.triage), isNot(contains('ranking')));
    });

    test('fechar a tela antes do prazo grava na hora, uma vez só', () async {
      final screen = await _open(_items());

      screen.controller.dismiss('ranking');
      await screen.close();
      screen.time.elapse(const Duration(seconds: 10));
      await _settle();

      expect(screen.inbox.writes, ['dismiss:ranking']);
      expect(screen.time.pendingTimers, 0);
    });

    test(
      'a página pode gravar antes do prazo (app em segundo plano)',
      () async {
        final screen = await _open(_items());

        screen.controller.dismiss('ranking');
        screen.controller.commitDismissal();
        await _settle();

        expect(screen.inbox.writes, ['dismiss:ranking']);
        expect(screen.triage.undo, isNull);
      },
    );

    test('gravação que falha traz a linha de volta', () async {
      final screen = await _open(_items());
      screen.inbox.failure = StateError('sem permissão');

      screen.controller.dismiss('ranking');
      screen.time.elapse(kTriageUndoWindow);
      await _settle();

      expect(newsIds(screen.triage), contains('ranking'));
    });

    test('pilha ou novidades vazias não abrem aviso', () async {
      final screen = await _open([partnerInvite('convite')]);

      screen.controller.dismissPile('copa');
      screen.controller.clearNews();
      screen.controller.dismiss('nao-existe');

      expect(screen.triage.undo, isNull);
    });
  });

  group('recusar convite de dupla', () {
    test('mostra o desfecho no cartão e depois ele desce', () async {
      final screen = await _open(_items());
      TriageCard card() =>
          screen.triage.deck.firstWhere((c) => c.id == 'convite');
      screen.service.gate = Completer();

      final pending = screen.controller.declineInvite('convite');
      expect(card().isDeclining, isTrue);

      screen.service.gate!.complete();
      expect(await pending, isNull);
      expect(card().isDeclining, isFalse);
      expect(card().outcome, 'Você recusou o convite');
      expect(screen.service.declined, ['invite-convite:true']);
      expect(screen.inbox.writes, ['declined:invite-convite']);

      screen.time.elapse(kTriageOutcomeHold);
      expect(deckIds(screen.triage), ['jogo', 'conta']);
      expect(newsIds(screen.triage), contains('convite'));
    });

    test('toque repetido não chama o servidor de novo', () async {
      final screen = await _open(_items());

      await Future.wait([
        screen.controller.declineInvite('convite'),
        screen.controller.declineInvite('convite'),
      ]);

      expect(screen.service.declined, hasLength(1));
    });

    test(
      'erro devolve a mensagem e o cartão volta a oferecer as ações',
      () async {
        final screen = await _open(_items());
        screen.service.failure = TournamentPartnerInviteException(
          'Este convite já expirou.',
        );

        final error = await screen.controller.declineInvite('convite');

        expect(
          error,
          'Não foi possível recusar o convite. Este convite já expirou.',
        );
        final card = screen.triage.deck.firstWhere((c) => c.id == 'convite');
        expect(card.isDeclining, isFalse);
        expect(card.item.actions, hasLength(2));
        expect(screen.inbox.writes, isEmpty);
      },
    );

    test(
      'recusado no servidor vale mesmo se o registro no inbox falhar',
      () async {
        final screen = await _open(_items());
        screen.inbox.failure = StateError('boom');

        expect(await screen.controller.declineInvite('convite'), isNull);
        await _settle();

        final card = screen.triage.deck.firstWhere((c) => c.id == 'convite');
        expect(card.outcome, 'Você recusou o convite');
      },
    );

    test('fechar a tela no meio não quebra e ainda registra', () async {
      final screen = await _open(_items());
      screen.service.gate = Completer();

      final pending = screen.controller.declineInvite('convite');
      await screen.close();
      screen.service.gate!.complete();

      expect(await pending, isNull);
      expect(screen.inbox.writes, ['declined:invite-convite']);
      expect(screen.time.pendingTimers, 0);
    });

    test(
      'o que não é convite de dupla em aberto não chama o servidor',
      () async {
        final screen = await _open(_items());

        expect(
          await screen.controller.declineInvite('conta'),
          'Não foi possível recusar o convite.',
        );
        expect(screen.service.declined, isEmpty);
      },
    );
  });

  test(
    'trocar de conta grava o pendente da anterior e zera a sessão',
    () async {
      final auth = StreamController<User?>();
      addTearDown(auth.close);
      final screen = await _open(_items(), auth: auth.stream);
      auth.add(MockUser(uid: 'caio'));
      await _settle();
      screen.controller
        ..toggleUnreadOnly()
        ..defer('jogo')
        ..dismiss('ranking');

      auth.add(MockUser(uid: 'duda'));
      await _settle();

      expect(screen.inbox.writes, ['dismiss:ranking']);
      expect(screen.inbox.dismissedBy, ['caio']);
      expect(screen.triage.unreadOnly, isFalse);
      expect(deckIds(screen.triage).first, 'jogo');
    },
  );

  test('sem overrides, relógio e temporizador são os do sistema', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(notificationTriageClockProvider), DateTime.now);
    final timer = container.read(notificationTriageTimerProvider)(
      const Duration(days: 1),
      () {},
    );
    expect(timer.isActive, isTrue);
    timer.cancel();
  });
}
