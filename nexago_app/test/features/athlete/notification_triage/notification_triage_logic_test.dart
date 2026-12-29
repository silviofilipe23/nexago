import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_logic.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';

import 'notification_triage_test_support.dart';

NotificationTriage _triage(
  List<AthleteInboxNotification> items, {
  NotificationTriageSession session = const NotificationTriageSession(),
  DateTime? now,
  String? Function(String)? tournamentName,
}) => buildNotificationTriage(
  items: items,
  now: now ?? triageNow,
  session: session,
  tournamentName: tournamentName,
);

/// A cena "cheio" do brief: 12 notificações, 5 não lidas.
List<AthleteInboxNotification> _fullScene() => [
  bookingReminder('1'),
  partnerInvite('2'),
  paymentReminder('3'),
  triageNotification('4', type: 'ranking_up', ago: const Duration(hours: 4)),
  triageNotification(
    '5',
    type: 'booking_invite',
    data: const {'inviteId': 'i5'},
    ago: const Duration(hours: 5),
    read: true,
  ),
  triageNotification(
    '6',
    type: 'pelada_score_suggested',
    data: const {'bookingId': 'b6'},
    ago: const Duration(hours: 26),
  ),
  triageNotification(
    '7',
    type: 'achievement',
    ago: const Duration(days: 2),
    read: true,
  ),
  partnerInvite(
    '12',
    response: 'accepted',
    ago: const Duration(days: 3),
    read: true,
  ),
];

void main() {
  group('baralho', () {
    test('relógio na frente, depois resposta da mais nova para a mais antiga; '
        'o resto é novidade', () {
      final triage = _triage(_fullScene());

      expect(deckIds(triage), ['1', '2', '3', '6']);
      expect(newsIds(triage), ['4', '5', '7', '12']);
      expect(
        [for (final card in triage.deck) card.kind],
        [
          TriageCardKind.clock,
          TriageCardKind.invite,
          TriageCardKind.payment,
          TriageCardKind.score,
        ],
      );
      expect([for (final card in triage.deck) card.position], [1, 2, 3, 4]);
    });

    test('a ordem não depende da ordem em que o inbox chega', () {
      final triage = _triage(_fullScene().reversed.toList());

      expect(deckIds(triage), ['1', '2', '3', '6']);
      expect(newsIds(triage), ['4', '5', '7', '12']);
    });

    test('contrato e pedido viram cartão genérico', () {
      final triage = _triage([
        triageNotification(
          'a',
          type: 'arena_professor_request',
          data: const {'arenaId': 'a1', 'linkId': 'l1'},
        ),
      ]);

      expect(triage.deck.single.kind, TriageCardKind.generic);
    });

    test('entre os do relógio, o mais próximo primeiro', () {
      final triage = _triage([
        bookingReminder('tarde', startTime: '19:05', bookingId: 'b1'),
        bookingReminder('cedo', startTime: '18:20', bookingId: 'b2'),
        // Avisada há 40 min, 1 h antes: faltam uns 20.
        triageNotification(
          'partida',
          type: 'match_reminder',
          ago: const Duration(minutes: 40),
        ),
      ]);

      expect(deckIds(triage), ['cedo', 'partida', 'tarde']);
    });

    test('lembretes de 1 h e de 15 min da mesma reserva são um cartão só', () {
      final hour = bookingReminder(
        'hora',
        bookingId: 'b1',
        startTime: '18:20',
        ago: const Duration(minutes: 50),
      );
      AthleteInboxNotification quarter({bool read = false}) => bookingReminder(
        'quarto',
        type: 'arena_booking_15m_reminder',
        bookingId: 'b1',
        startTime: '18:20',
        ago: const Duration(minutes: 5),
        read: read,
      );

      final both = _triage([hour, quarter()]);
      expect(deckIds(both), ['quarto']);
      expect(newsIds(both), ['hora']);

      // Resolver o mais novo não traz o antigo de volta.
      expect(deckIds(_triage([hour, quarter(read: true)])), isEmpty);
    });

    test('cartão do relógio conta os minutos até o horário', () {
      final card = _triage([bookingReminder('a')]).deck.single;

      expect(card.startsAt, DateTime.utc(2027, 1, 16, 22));
      expect(card.minutesUntilStart, 50);
      expect(card.countdownLabel, '50 min');
      expect(card.item.timeLabel, '10 min');
    });

    test(
      'minuto quebrado arredonda para cima: nunca "0 min" antes da hora',
      () {
        final card = _triage([
          bookingReminder('a'),
        ], now: DateTime.utc(2027, 1, 16, 21, 59, 30)).deck.single;

        expect(card.countdownLabel, '1 min');
      },
    );

    test('sem horário no dado, sem contagem', () {
      final cards = _triage([
        triageNotification('partida', type: 'match_reminder'),
        bookingReminder('reserva', startTime: 'xx'),
        partnerInvite('convite'),
      ]).deck;

      for (final card in cards) {
        expect(card.minutesUntilStart, isNull, reason: card.id);
        expect(card.countdownLabel, isNull, reason: card.id);
      }
    });

    test('adiadas vão para o fim na ordem em que foram adiadas', () {
      final session = const NotificationTriageSession().defer('2').defer('1');
      final triage = _triage(_fullScene(), session: session);

      expect(deckIds(triage), ['3', '6', '2', '1']);
      // O "3 de 4" segue a ordem natural, não a da pilha.
      expect(triage.deck.first.position, 3);
    });

    test('trazer para a frente ganha do relógio e desfaz o adiar', () {
      final session = const NotificationTriageSession()
          .defer('6')
          .bringToFront('6');

      expect(deckIds(_triage(_fullScene(), session: session)), [
        '6',
        '1',
        '2',
        '3',
      ]);
    });

    test('só adia quando há outro cartão', () {
      expect(_triage(_fullScene()).canDefer, isTrue);
      expect(_triage([partnerInvite('a')]).canDefer, isFalse);
    });
  });

  group('convite recusado no lugar', () {
    NotificationTriageSession declining(TriageDeclineStage stage) =>
        const NotificationTriageSession().withDecline('2', stage);

    test('enviando: o cartão fica, com as ações e marcado como ocupado', () {
      final card = _triage(
        _fullScene(),
        session: declining(TriageDeclineStage.sending),
      ).deck[1];

      expect(card.id, '2');
      expect(card.isDeclining, isTrue);
      expect(card.outcome, isNull);
      expect(card.item.actions, hasLength(2));
    });

    test(
      'recusado: mostra o desfecho no cartão, mesmo já lido no servidor',
      () {
        for (final read in [false, true]) {
          final triage = _triage([
            partnerInvite('2', read: read, response: read ? 'declined' : ''),
            paymentReminder('3'),
          ], session: declining(TriageDeclineStage.declined));

          final card = triage.deck.first;
          expect(card.id, '2');
          expect(card.kind, TriageCardKind.invite);
          expect(card.outcome, 'Você recusou o convite');
          expect(card.item.actions, isEmpty);
          expect(triage.canDefer, isFalse);
          expect(triage.unreadCount, 1);
        }
      },
    );

    test('assentado: mora em Novidades, já com o desfecho', () {
      final triage = _triage([
        partnerInvite('2'),
      ], session: declining(TriageDeclineStage.settled));

      expect(triage.deck, isEmpty);
      final row = triage.news.single as TriageNewsRow;
      expect(row.item.isUnread, isFalse);
      expect(row.item.statusLine, 'Você recusou o convite');
      expect(row.item.primaryAction, isNull);
    });
  });

  group('novidades', () {
    test('3 ou mais do mesmo torneio viram pilha na posição da mais nova', () {
      final triage = _triage([
        triageNotification('nova', ago: const Duration(minutes: 1)),
        tournamentNews('c1', ago: const Duration(minutes: 18)),
        triageNotification('meio', ago: const Duration(minutes: 30)),
        tournamentNews('c2', ago: const Duration(minutes: 50)),
        tournamentNews('c3', ago: const Duration(hours: 3), read: true),
        triageNotification('velha', ago: const Duration(days: 2)),
      ]);

      expect(newsIds(triage), ['nova', 'copa[c1,c2,c3]', 'meio', 'velha']);
      final pile = triage.news[1] as TriageNewsPile;
      expect(pile.total, 3);
      expect(pile.unreadCount, 2);
      expect([for (final i in pile.preview) i.id], ['c1', 'c2']);
      expect([for (final i in pile.rest) i.id], ['c3']);
      expect(pile.isOpen, isFalse);
    });

    test('duas do mesmo torneio continuam linhas', () {
      final triage = _triage([tournamentNews('a'), tournamentNews('b')]);

      expect(triage.news, everyElement(isA<TriageNewsRow>()));
    });

    test('a que está no baralho não conta para a pilha', () {
      final triage = _triage([
        triageNotification(
          'partida',
          type: 'match_reminder',
          data: const {'tournamentId': 'copa', 'matchId': 'm1'},
        ),
        tournamentNews('a'),
        tournamentNews('b'),
      ]);

      expect(deckIds(triage), ['partida']);
      expect(newsIds(triage), ['a', 'b']);
    });

    test('título é o nome do torneio, ou "Seu torneio" sem nome', () {
      final items = [
        tournamentNews('a'),
        tournamentNews('b'),
        tournamentNews('c'),
      ];
      String titleWith(String? Function(String)? name) =>
          (_triage(items, tournamentName: name).news.single as TriageNewsPile)
              .title;

      expect(
        titleWith((id) => id == 'copa' ? 'Copa Verão' : null),
        'Copa Verão',
      );
      expect(titleWith((_) => '  '), 'Seu torneio');
      expect(titleWith(null), 'Seu torneio');
    });

    test('o nome só é pedido para torneio que virou pilha', () {
      final asked = <String>[];
      _triage(
        [
          tournamentNews('a'),
          tournamentNews('b'),
          tournamentNews('c'),
          tournamentNews('solta', tournamentId: 'outro'),
        ],
        tournamentName: (id) {
          asked.add(id);
          return null;
        },
      );

      expect(asked, ['copa']);
    });

    test('pilha aberta na sessão vem aberta', () {
      final triage = _triage([
        tournamentNews('a'),
        tournamentNews('b'),
        tournamentNews('c'),
      ], session: const NotificationTriageSession().togglePile('copa'));

      expect((triage.news.single as TriageNewsPile).isOpen, isTrue);
    });

    test('dispensada no servidor ou na sessão some de tudo', () {
      final triage = _triage(
        [
          triageNotification('servidor', dismissed: true),
          triageNotification('sessao'),
          partnerInvite('cartao'),
          triageNotification('fica'),
        ],
        session: const NotificationTriageSession().dismiss(const {
          'sessao',
          'cartao',
        }, TriageDismissalKind.single),
      );

      expect(triage.deck, isEmpty);
      expect(newsIds(triage), ['fica']);
      expect(triage.unreadCount, 1);
    });
  });

  group('linha', () {
    test('entrega o que a página precisa para abrir e agir', () {
      final triage = _triage([paymentReminder('a', read: true)]);
      final item = (triage.news.single as TriageNewsRow).item;

      expect(item.primaryAction?.label, 'Pagar agora');
      expect(item.secondaryAction, isNull);
      expect(item.hasDestination, isTrue);
      expect(
        item.presentation.routePath,
        startsWith('/torneios/open/inscricao'),
      );
      expect(item.timeLabel, '2h');
      expect(item.isUnread, isFalse);
    });

    test('só convite de dupla em aberto se recusa no lugar', () {
      TriageItem itemOf(AthleteInboxNotification n) =>
          _triage([n]).deck.firstOrNull?.item ??
          (_triage([n]).news.single as TriageNewsRow).item;

      expect(itemOf(partnerInvite('a')).declinesInPlace, isTrue);
      expect(itemOf(partnerInvite('a', read: true)).declinesInPlace, isTrue);
      expect(
        itemOf(partnerInvite('a', response: 'declined')).declinesInPlace,
        isFalse,
      );
      expect(itemOf(partnerInvite('a', inviteId: '')).declinesInPlace, isFalse);
      final play = itemOf(
        triageNotification(
          'b',
          type: 'booking_invite',
          data: const {'inviteId': 'i'},
        ),
      );
      expect(play.secondaryAction?.label, 'Recusar');
      expect(play.declinesInPlace, isFalse);
    });

    test('notificação sem destino não abre nada', () {
      final item =
          (_triage([triageNotification('a')]).news.single as TriageNewsRow)
              .item;

      expect(item.hasDestination, isFalse);
    });
  });

  group('contagens e estados', () {
    test(
      '"Ler tudo" atinge novidades e relógio, não o que espera resposta',
      () {
        final triage = _triage(_fullScene());

        expect(triage.unreadCount, 5);
        expect([for (final n in triage.readAllTargets) n.id], ['1', '4']);
        expect(triage.readAllCount, 2);
      },
    );

    test('só não lidas filtra as linhas, não as contagens', () {
      final triage = _triage(
        _fullScene(),
        session: const NotificationTriageSession(unreadOnly: true),
      );

      expect(deckIds(triage), ['1', '2', '3', '6']);
      expect(newsIds(triage), ['4']);
      expect(triage.unreadCount, 5);
      expect(triage.readAllCount, 2);
      expect(triage.unreadOnly, isTrue);
    });

    test('baralho vazio: tudo em dia, com as novidades abaixo', () {
      final triage = _triage([triageNotification('a')]);

      expect(triage.showsAllClear, isTrue);
      expect(triage.isInboxEmpty, isFalse);
      expect(triage.showsClearNews, isFalse);
    });

    test('tudo lido e baralho vazio: oferece limpar novidades', () {
      final triage = _triage([triageNotification('a', read: true)]);

      expect(triage.showsClearNews, isTrue);
      expect(triage.readAllCount, 0);
    });

    test('caixa vazia', () {
      final triage = _triage([triageNotification('a', dismissed: true)]);

      expect(triage.isInboxEmpty, isTrue);
      expect(triage.showsAllClear, isTrue);
      expect(triage.showsClearNews, isFalse);
    });

    test('filtro sem nenhuma não lida não é "tudo em dia" nem caixa vazia', () {
      final triage = _triage([
        triageNotification('a', read: true),
      ], session: const NotificationTriageSession(unreadOnly: true));

      expect(triage.isFilterEmpty, isTrue);
      expect(triage.showsAllClear, isFalse);
      expect(triage.isInboxEmpty, isFalse);
      expect(triage.showsClearNews, isFalse);
    });

    test('a dispensa em aberto vai junto para o aviso de desfazer', () {
      final session = const NotificationTriageSession().dismiss(const {
        'a',
      }, TriageDismissalKind.pile);
      final undo = _triage(const [], session: session).undo;

      expect(undo?.ids, {'a'});
      expect(undo?.label, 'Pilha limpa');
    });
  });
}
