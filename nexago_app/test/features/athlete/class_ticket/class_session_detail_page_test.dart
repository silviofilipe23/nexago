import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/presentation/class_session_detail_page.dart';
import 'package:nexago_app/features/athlete/presentation/class_story_page.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';

import '../agenda/agenda_pendency_test_support.dart' show captureAgendaLinks;
import 'class_ticket_fixtures.dart';
import 'class_ticket_test_support.dart';

const _going = Key('class-ticket-going');
const _notGoing = Key('class-ticket-not-going');
const _checkIn = Key('class-ticket-check-in');
const _makeup = Key('class-ticket-makeup');
const _openPlan = Key('class-ticket-open-plan');
const _directions = Key('class-ticket-directions');
const _calendar = Key('class-ticket-calendar');
const _story = Key('class-detail-story');
const _star4 = Key('class-ticket-star-4');
const _sheet = Key('training-not-going-sheet');

const _actions = [
  _going,
  _notGoing,
  _checkIn,
  _makeup,
  _directions,
  _calendar,
  _story,
  _star4,
];

/// Só [shown], de tudo o que a tela sabe oferecer.
void _expectOnly(List<Key> shown) {
  for (final key in _actions) {
    expect(
      find.byKey(key),
      shown.contains(key) ? findsOneWidget : findsNothing,
      reason: '$key',
    );
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settleTicket(tester);
}

final _done = ticketEntry(
  rsvp: 'going',
  checkedIn: true,
  mark: 'present',
  status: 'completed',
);

void main() {
  setUpAll(setUpClassTicketTests);

  group('o que cada momento oferece', () {
    testWidgets('sem resposta: Vou, Não vou e os atalhos', (tester) async {
      await pumpClassTicket(tester, entry: ticketEntry(), now: ticketBefore);
      _expectOnly([_going, _notGoing, _directions, _calendar]);
      expect(find.text('AGENDADA'), findsOneWidget);
    });

    testWidgets('presença confirmada: só dá para desistir', (tester) async {
      await pumpClassTicket(
        tester,
        entry: ticketEntry(rsvp: 'going'),
        now: ticketBefore,
      );
      _expectOnly([_notGoing, _directions, _calendar]);
      expect(find.text('Presença confirmada'), findsOneWidget);
    });

    testWidgets('check-in aberto: check-in e Não vou', (tester) async {
      await pumpClassTicket(
        tester,
        entry: ticketEntry(rsvp: 'going'),
        now: ticketCheckIn,
      );
      _expectOnly([_checkIn, _notGoing, _directions, _calendar]);
      expect(find.text('Aula começa em 36 min'), findsOneWidget);
    });

    testWidgets('presente: números, story, estrelas e carimbo', (tester) async {
      await pumpClassTicket(tester, entry: _done, now: ticketAfter);
      _expectOnly([_star4, _story]);
      expect(find.text('PRESENTE'), findsOneWidget);
      expect(find.text('Presença confirmada na chamada'), findsOneWidget);
      expect(find.text('Treino do mês'), findsOneWidget);
    });

    testWidgets('já avaliada: sem as estrelas', (tester) async {
      await pumpClassTicket(
        tester,
        entry: _done,
        now: ticketAfter,
        reviews: [ticketReview],
      );
      _expectOnly([_story]);
    });

    testWidgets('falta: nada a fazer', (tester) async {
      await pumpClassTicket(
        tester,
        entry: ticketEntry(mark: 'absent', status: 'completed'),
        now: ticketAfter,
      );
      _expectOnly([]);
      expect(find.text('PRESENTE'), findsNothing);
    });

    testWidgets('cancelada: sem ações e sem verso, mesmo com plano', (
      tester,
    ) async {
      await pumpClassTicket(
        tester,
        entry: ticketEntry(status: 'canceled'),
        now: ticketBefore,
        plan: ticketPlan(),
      );
      _expectOnly([]);
      expect(find.text('CANCELADA'), findsOneWidget);
      expect(find.text('Aula cancelada pela arena'), findsOneWidget);
      expect(find.text('VER PLANO'), findsNothing);
    });

    testWidgets('professor: não quebra nem oferece presença', (tester) async {
      await pumpClassTicket(
        tester,
        entry: ticketEntry(role: 'teacher'),
        now: ticketCheckIn,
      );
      for (final key in [_going, _notGoing, _checkIn, _makeup]) {
        expect(find.byKey(key), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('presença', () {
    testWidgets('"Vou" grava e o bilhete muda na hora', (tester) async {
      final server = FakeClassTicketServer(ticketEntry());
      await pumpClassTicket(
        tester,
        entry: ticketEntry(),
        now: ticketBefore,
        server: server,
      );
      await _tap(tester, find.byKey(_going));

      expect(server.calls, ['s-2812 going']);
      expect(find.byKey(_going), findsNothing);
      expect(find.text('Presença confirmada'), findsOneWidget);
    });

    testWidgets('"Vou" recusado mostra a mensagem e continua respondendo', (
      tester,
    ) async {
      final server = FakeClassTicketServer(ticketEntry())
        ..failure = const ClassPresenceException('Sem conexão agora.');
      await pumpClassTicket(
        tester,
        entry: ticketEntry(),
        now: ticketBefore,
        server: server,
      );
      await _tap(tester, find.byKey(_going));

      expect(find.text('Sem conexão agora.'), findsOneWidget);
      await _tap(tester, find.byKey(_going));
      expect(server.calls, hasLength(2));
    });

    testWidgets('"Não vou" usa a folha de sempre e mostra o crédito', (
      tester,
    ) async {
      final server = FakeClassTicketServer(ticketEntry());
      await pumpClassTicket(
        tester,
        entry: ticketEntry(),
        now: ticketBefore,
        server: server,
      );
      await _tap(tester, find.byKey(_notGoing));
      expect(find.byKey(_sheet), findsOneWidget);
      expect(server.calls, isEmpty);

      await _tap(tester, find.byKey(const Key('training-not-going-notify')));
      expect(server.calls, ['s-2812 not_going']);
      // O resultado fica na folha até o atleta fechar.
      expect(find.byKey(_sheet), findsOneWidget);
      await _tap(tester, find.byKey(const Key('training-not-going-done')));
      expect(find.byKey(_sheet), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Você avisou que não vai'), findsOneWidget);
      expect(find.text('+1 crédito de reposição'), findsOneWidget);

      await _tap(tester, find.byKey(_makeup));
      expect(find.text('reposição cr1'), findsOneWidget);
    });

    testWidgets('check-in aberto ganha de "Não vou" e abre o check-in', (
      tester,
    ) async {
      await pumpClassTicket(
        tester,
        entry: ticketEntry(rsvp: 'not_going', mark: 'excused'),
        now: ticketCheckIn,
      );
      expect(find.text('CHECK-IN ABERTO'), findsOneWidget);
      await _tap(tester, find.byKey(_checkIn));
      expect(find.text('check-in s-2812'), findsOneWidget);
    });

    testWidgets('usa a aula da agenda, não a foto com que abriu', (
      tester,
    ) async {
      await pumpClassTicket(
        tester,
        entry: ticketEntry(),
        now: ticketBefore,
        server: FakeClassTicketServer(ticketEntry(rsvp: 'going')),
      );
      expect(find.text('Presença confirmada'), findsOneWidget);
    });

    testWidgets('fora da agenda, fica com a aula recebida', (tester) async {
      final server = FakeClassTicketServer(ticketEntry())..entry = null;
      await pumpClassTicket(
        tester,
        entry: ticketEntry(),
        now: ticketBefore,
        server: server,
      );
      _expectOnly([_going, _notGoing, _directions, _calendar]);
    });
  });

  group('verso', () {
    Future<void> open(WidgetTester tester, {bool still = true}) =>
        pumpClassTicket(
          tester,
          entry: ticketEntry(),
          now: ticketBefore,
          plan: ticketPlan(),
          still: still,
        );

    // O verso fica montado e escondido: só conta o que responde ao toque.
    Finder shown(Key key) => find.byKey(key).hitTestable();

    testWidgets('o canto dobrado vira e leva ao plano', (tester) async {
      await open(tester);
      expect(shown(_openPlan), findsNothing);
      await _tap(tester, find.bySemanticsLabel('Ver plano no verso'));

      expect(shown(_openPlan), findsOneWidget);
      expect(shown(_going), findsNothing);
      expect(find.text('Saque e recepção').hitTestable(), findsOneWidget);
      await _tap(tester, find.byKey(_openPlan));
      expect(find.text('plano plano-1'), findsOneWidget);
    });

    testWidgets('a linha do foco vira e dá para voltar', (tester) async {
      await open(tester);
      await _tap(tester, find.text(ticketFocus).hitTestable());
      expect(shown(_openPlan), findsOneWidget);

      await _tap(tester, find.bySemanticsLabel('Virar o ingresso'));
      expect(shown(_openPlan), findsNothing);
      expect(shown(_going), findsOneWidget);
    });

    for (final (side, dx) in [('direita', 200.0), ('esquerda', -200.0)]) {
      testWidgets('arrastar para a $side vira, com animação', (tester) async {
        await open(tester, still: false);
        await tester.drag(find.text('19:00').first, Offset(dx, 0));
        await settleTicket(tester);
        expect(shown(_openPlan), findsOneWidget);
      });
    }

    testWidgets('arrasto curto volta para a frente', (tester) async {
      await open(tester, still: false);
      await tester.timedDrag(
        find.text('19:00').first,
        const Offset(60, 0),
        const Duration(milliseconds: 600),
      );
      await settleTicket(tester);
      expect(shown(_openPlan), findsNothing);
      expect(shown(_going), findsOneWidget);
    });

    for (final (name, plan) in [
      ('sem plano', null),
      ('com o plano oculto', ticketPlan(visible: false)),
    ]) {
      testWidgets('$name não há canto nem foco, e não vira', (tester) async {
        await pumpClassTicket(
          tester,
          entry: ticketEntry(),
          now: ticketBefore,
          plan: plan,
        );
        expect(find.text('VER PLANO'), findsNothing);
        expect(find.text('SEU FOCO'), findsNothing);
        await tester.drag(find.text('19:00'), const Offset(200, 0));
        await settleTicket(tester);
        expect(shown(_going), findsOneWidget);
      });
    }

    testWidgets('depois da aula, mostra o feedback e a tarefa', (tester) async {
      await pumpClassTicket(
        tester,
        entry: _done,
        now: ticketAfter,
        plan: ticketPlan(feedback: true),
      );
      await _tap(tester, find.bySemanticsLabel('Ver feedback no verso'));
      expect(
        find.textContaining('Boa evolução no saque').hitTestable(),
        findsOneWidget,
      );
      expect(find.text(ticketHomework.name).hitTestable(), findsOneWidget);
    });
  });

  group('abaixo do bilhete', () {
    testWidgets('a estrela tocada vai para a avaliação', (tester) async {
      await pumpClassTicket(tester, entry: _done, now: ticketAfter);
      await _tap(tester, find.byKey(_star4));
      expect(find.text('avaliar a_s-2812 4'), findsOneWidget);
    });

    testWidgets('o story abre o editor', (tester) async {
      await pumpClassTicket(tester, entry: _done, now: ticketAfter);
      await _tap(tester, find.byKey(_story));
      expect(find.byType(ClassStoryPage), findsOneWidget);
    });

    testWidgets('os atalhos abrem o mapa e o calendário', (tester) async {
      final links = captureAgendaLinks(tester);
      await pumpClassTicket(tester, entry: ticketEntry(), now: ticketBefore);
      await _tap(tester, find.byKey(_directions));
      await _tap(tester, find.byKey(_calendar));

      expect(links, hasLength(2));
      expect(Uri.decodeFull(links.first), contains('Arena'));
      expect(links.last, contains('calendar'));
    });
  });

  group('cabe', () {
    for (final (name, size, scale) in [
      ('320x568', const Size(320, 568), 1.0),
      ('375x667', const Size(375, 667), 1.0),
      ('390x844 com fonte 2', const Size(390, 844), 2.0),
      ('320x568 com fonte 1,6', const Size(320, 568), 1.6),
      ('tablet deitado', const Size(1366, 1024), 1.0),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('$name, ${brightness.name}', (tester) async {
          for (final (entry, now, plan) in [
            (ticketEntry(), ticketBefore, ticketPlan()),
            (ticketEntry(rsvp: 'going'), ticketCheckIn, ticketPlan()),
            (_done, ticketAfter, ticketPlan(feedback: true)),
            (ticketEntry(status: 'canceled'), ticketBefore, null),
          ]) {
            await tester.pumpWidget(const SizedBox());
            await pumpClassTicket(
              tester,
              entry: entry,
              now: now,
              plan: plan,
              size: size,
              textScale: scale,
              brightness: brightness,
              safeArea: const EdgeInsets.only(top: 20),
            );
            expect(tester.takeException(), isNull);
            expect(find.byType(ClassSessionDetailPage), findsOneWidget);
          }
        });
      }
    }
  });
}
