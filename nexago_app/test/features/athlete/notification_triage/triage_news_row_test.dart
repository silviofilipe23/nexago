import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';

import 'notification_triage_test_support.dart';
import 'triage_news_test_support.dart';

const _unread = 'Você subiu no ranking';
const _read = 'Reserva confirmada';

FontWeight? _weightOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.fontWeight;

void main() {
  setUpAll(loadTriageFonts);

  group('cabeçalho', () {
    testWidgets('conta as não lidas entre as novidades', (tester) async {
      await pumpNews(tester, mixedNews());

      expect(find.text('Novidades'), findsOneWidget);
      expect(find.text('1 não lida'), findsOneWidget);
    });

    testWidgets('sem não lidas não mostra a contagem', (tester) async {
      await pumpNews(tester, [triageNotification('a', read: true)]);

      expect(find.text('Novidades'), findsOneWidget);
      expect(find.textContaining('não lida'), findsNothing);
    });

    testWidgets('não repete a contagem que a pilha já mostra', (tester) async {
      await pumpNews(tester, tournamentPile());

      expect(find.textContaining('não lida'), findsOneWidget);
    });

    testWidgets('some quando não há novidade à vista', (tester) async {
      await pumpNews(tester, const []);

      expect(find.text('Novidades'), findsNothing);
    });
  });

  group('linha', () {
    testWidgets('não lida pesa mais e tem o ponto; lida não', (tester) async {
      await pumpNews(tester, mixedNews());

      expect(_weightOf(tester, _unread), FontWeight.w700);
      expect(_weightOf(tester, _read), FontWeight.w500);
      expect(find.byKey(const Key('triage-news-dot-ranking')), findsOneWidget);
      expect(find.byKey(const Key('triage-news-dot-reserva')), findsNothing);
    });

    testWidgets('mostra o desfecho do convite respondido', (tester) async {
      await pumpNews(tester, mixedNews(), size: const Size(390, 1200));

      expect(find.text('Você aceitou o convite'), findsOneWidget);
      expect(find.text('Você recusou o convite'), findsOneWidget);
    });

    testWidgets('tocar abre o destino', (tester) async {
      final host = await pumpNews(tester, mixedNews());

      await tester.tap(find.text(_read));
      await tester.pumpAndSettle();

      expect(host.calls, ['open:reserva']);
    });

    testWidgets('sem destino, tocar não faz nada', (tester) async {
      final host = await pumpNews(tester, [
        partnerInvite('recusado', response: 'declined', read: true),
      ]);

      await tester.tap(find.text('Convite de dupla'));
      await tester.pumpAndSettle();

      expect(host.calls, isEmpty);
    });

    testWidgets('o botão da ação chama só a ação', (tester) async {
      final host = await pumpNews(tester, mixedNews());

      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(host.calls, ['action:horario']);
    });

    testWidgets('ação de só ver não vira botão', (tester) async {
      await pumpNews(tester, [
        triageNotification(
          'recado',
          type: 'tournament_communication',
          data: const {'tournamentId': 'copa'},
        ),
      ]);

      expect(find.byKey(const Key('triage-news-action-recado')), findsNothing);
      expect(find.textContaining('Ver '), findsNothing);
    });

    testWidgets('botão da ação tem alvo de 44', (tester) async {
      await pumpNews(tester, mixedNews());

      final target = find.byKey(const Key('triage-news-action-horario'));

      expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(target).width, greaterThanOrEqualTo(44));
    });
  });

  group('segurar', () {
    Future<NewsHostState> openMenu(WidgetTester tester, String title) async {
      final host = await pumpNews(tester, mixedNews());
      await tester.longPress(find.text(title));
      await tester.pumpAndSettle();
      return host;
    }

    testWidgets('abre o menu com as três opções', (tester) async {
      final host = await openMenu(tester, _unread);

      expect(find.text('Abrir'), findsOneWidget);
      expect(find.text('Marcar como lida'), findsOneWidget);
      expect(find.text('Dispensar'), findsOneWidget);
      expect(host.calls, isEmpty);
    });

    testWidgets('lida não oferece marcar como lida', (tester) async {
      await openMenu(tester, _read);

      expect(find.text('Abrir'), findsOneWidget);
      expect(find.text('Marcar como lida'), findsNothing);
    });

    for (final (option, call) in [
      ('Abrir', 'open:ranking'),
      ('Marcar como lida', 'read:ranking'),
      ('Dispensar', 'dismiss:ranking'),
    ]) {
      testWidgets('"$option" chama $call', (tester) async {
        final host = await openMenu(tester, _unread);

        await tester.tap(find.text(option));
        await tester.pumpAndSettle();

        expect(host.calls, [call]);
      });
    }

    testWidgets('fechar o menu não chama nada', (tester) async {
      final host = await openMenu(tester, _unread);

      await tester.tapAt(const Offset(20, 60));
      await tester.pumpAndSettle();

      expect(find.text('Marcar como lida'), findsNothing);
      expect(host.calls, isEmpty);
    });
  });

  group('deslizar', () {
    testWidgets('para a direita marca lida e a linha volta', (tester) async {
      final host = await pumpNews(tester, mixedNews());
      final before = tester.getTopLeft(find.text(_unread));

      await tester.drag(find.text(_unread), const Offset(130, 0));
      await tester.pumpAndSettle();

      expect(host.calls, ['read:ranking']);
      expect(tester.getTopLeft(find.text(_unread)), before);
    });

    testWidgets('para a direita não marca a que já foi lida', (tester) async {
      final host = await pumpNews(tester, mixedNews());

      await tester.drag(find.text(_read), const Offset(200, 0));
      await tester.pumpAndSettle();

      expect(host.calls, isEmpty);
    });

    testWidgets('curto à esquerda revela Dispensar', (tester) async {
      final host = await pumpNews(tester, mixedNews());

      await tester.drag(find.text(_unread), const Offset(-110, 0));
      await tester.pumpAndSettle();

      expect(host.calls, isEmpty);
      expect(find.text('Dispensar'), findsOneWidget);

      await tester.tap(find.text('Dispensar'));
      await tester.pumpAndSettle();

      expect(host.calls, ['dismiss:ranking']);
      expect(find.text(_unread), findsNothing);
    });

    testWidgets('com Dispensar à mostra, tocar a linha só fecha', (
      tester,
    ) async {
      final host = await pumpNews(tester, mixedNews());
      await tester.drag(find.text(_unread), const Offset(-110, 0));
      await tester.pumpAndSettle();

      await tester.tap(find.text(_unread), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(host.calls, isEmpty);
      expect(find.text('Dispensar'), findsNothing);
    });

    testWidgets('revelar outra linha fecha a primeira', (tester) async {
      await pumpNews(tester, mixedNews());

      await tester.drag(find.text(_unread), const Offset(-110, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.text(_read), const Offset(-110, 0));
      await tester.pumpAndSettle();

      expect(find.text('Dispensar'), findsOneWidget);
    });

    testWidgets('rolar a tela esconde o Dispensar revelado', (tester) async {
      await pumpNews(tester, mixedNews(), size: smallPhoneSize);
      await tester.drag(find.text(_unread), const Offset(-110, 0));
      await tester.pumpAndSettle();

      await tester.drag(find.text(_read), const Offset(0, -40));
      await tester.pumpAndSettle();

      expect(find.text('Dispensar'), findsNothing);
    });

    testWidgets('até o fim dispensa e a linha sai animada', (tester) async {
      final host = await pumpNews(tester, mixedNews());

      await tester.drag(find.text(_unread), const Offset(-280, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(host.calls, ['dismiss:ranking']);
      expect(find.text(_unread), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text(_unread), findsNothing);
    });

    testWidgets('desfeita no meio da saída, a linha volta ao lugar', (
      tester,
    ) async {
      final host = await pumpNews(tester, mixedNews());
      final before = tester.getTopLeft(find.text(_unread));
      await tester.drag(find.text(_unread), const Offset(-280, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      host.apply((s) => s.undoDismissal());
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.text(_unread)), before);
    });

    testWidgets('com menos movimento a linha some na hora', (tester) async {
      await pumpNews(tester, mixedNews(), reduceMotion: true);

      await tester.drag(find.text(_unread), const Offset(-280, 0));
      await tester.pump();

      expect(find.text(_unread), findsNothing);
    });
  });

  testWidgets('leitor de tela marca lida e dispensa sem gesto', (tester) async {
    final handle = tester.ensureSemantics();
    final host = await pumpNews(tester, mixedNews());
    final row = find.bySemanticsLabel(RegExp('^Não lida. $_unread'));

    void run(String label) {
      final node = tester.getSemantics(row);
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: label),
        ),
      );
    }

    run('Marcar como lida');
    run('Dispensar');

    expect(host.calls, ['read:ranking', 'dismiss:ranking']);
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('filtro ligado tira as lidas da lista', (tester) async {
    final host = await pumpNews(tester, mixedNews());

    host.apply((s) => s.copyWith(unreadOnly: true));
    await tester.pumpAndSettle();

    expect(find.text(_unread), findsOneWidget);
    expect(find.text(_read), findsNothing);
  });

  testWidgets('a margem extra do tablet empurra as linhas', (tester) async {
    await pumpNews(
      tester,
      mixedNews(),
      size: const Size(820, 1180),
      horizontalInset: 100,
    );

    expect(tester.getTopLeft(find.text('Novidades')).dx, 120);
  });

  for (final (size, scale) in [
    (smallPhoneSize, 1.0),
    (smallPhoneSize, 1.3),
    (phoneSize, 1.3),
  ]) {
    testWidgets('sem estouro em ${size.width} com fonte $scale', (
      tester,
    ) async {
      await pumpNews(
        tester,
        [...mixedNews(), ...tournamentPile()],
        session: const NotificationTriageSession(openPiles: {'copa'}),
        size: Size(size.width, 3000),
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Limpar pilha'), findsOneWidget);
    });
  }
}
