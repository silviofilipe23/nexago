import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';

import 'athlete_notifications_page_test_support.dart';
import 'notification_triage_test_support.dart';
import 'triage_deck_test_support.dart';

const _primary = Key('triage-deck-primary');
const _secondary = Key('triage-deck-secondary');
const _defer = Key('triage-deck-defer');
const _unreadOnly = Key('triage-control-unread');
const _readAll = Key('triage-control-read-all');
const _clearNews = Key('triage-control-clear');
const _backToTop = Key('triage-control-top');
const _undo = Key('triage-undo-button');

/// O botão do cartão da frente; o da aba logo atrás já está montado também.
Finder _onCard(String id, Key button) =>
    find.descendant(of: deckCardFinder(id), matching: find.byKey(button));

/// A transparência do cartão inteiro: o primeiro [Opacity] dentro dele.
double _opacityOf(WidgetTester tester, Finder card) => tester
    .widgetList<Opacity>(
      find.descendant(of: card, matching: find.byType(Opacity)),
    )
    .first
    .opacity;

/// Quanto do conteúdo do cartão já foi coberto pela cor dele.
double _blankOf(WidgetTester tester, Finder card) {
  final blank = find.descendant(
    of: card,
    matching: find.descendant(
      of: find.byKey(const ValueKey('blank')),
      matching: find.byType(ColoredBox),
    ),
  );
  return blank.evaluate().isEmpty
      ? 0
      : tester.widget<ColoredBox>(blank).color.a;
}

Finder _destination(String location) => find.text('destino $location');

void main() {
  setUpAll(setUpTriageDeckTests);

  group('cenas', () {
    final scenes = {
      'cheio': (busyScene, 'Pede você'),
      'torneio': (tournamentScene, 'Copa Verão 8'),
      'em dia': (allClearScene, 'Tudo em dia'),
      'vazia': (() => <AthleteInboxNotification>[], 'Tudo em dia'),
    };
    const screens = [
      (Size(390, 844), 1.0),
      (Size(320, 568), 1.3),
      (Size(834, 1194), 1.0),
    ];
    for (final MapEntry(key: name, value: (items, landmark))
        in scenes.entries) {
      for (final (size, scale) in screens) {
        for (final brightness in Brightness.values) {
          testWidgets(
            '$name em ${size.width.toInt()}, letra $scale×, ${brightness.name}',
            (tester) async {
              await pumpNotificationsPage(
                tester,
                items(),
                size: size,
                textScale: scale,
                brightness: brightness,
              );
              expect(find.textContaining(landmark), findsWidgets);

              // Até o fim da lista, para montar todas as linhas.
              await tester.drag(
                find.byType(CustomScrollView),
                const Offset(0, -3000),
                warnIfMissed: false,
              );
              await settlePage(tester);

              expect(tester.takeException(), isNull);
              expect(find.text('Notificações'), findsOneWidget);
            },
          );
        }
      }
    }

    testWidgets('no tablet baralho e novidades dividem a mesma coluna', (
      tester,
    ) async {
      await pumpNotificationsPage(
        tester,
        busyScene(),
        size: const Size(834, 1194),
      );

      final card = deckRectOf(tester, 'clock');

      expect(card.left, tester.getTopLeft(find.text('Novidades')).dx);
      expect(card.width, 720 - 40);
      expect(card.center.dx, 834 / 2);
    });

    testWidgets('a faixa que apaga a lista passa do controle para cima', (
      tester,
    ) async {
      await pumpNotificationsPage(tester, busyScene());

      final fades = find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient is LinearGradient,
      );
      final bottom = fades
          .evaluate()
          .map((e) => tester.getRect(find.byWidget(e.widget)))
          .firstWhere((rect) => rect.bottom == 844);
      final control = tester.getRect(find.byKey(_unreadOnly));

      expect(bottom.top, lessThan(control.top - 24));
      // Quem recorta a faixa seria uma pilha mais baixa do que ela.
      expect(
        tester
            .getRect(
              find.ancestor(of: fades.last, matching: find.byType(Stack)).first,
            )
            .top,
        lessThanOrEqualTo(bottom.top),
      );
    });

    testWidgets('a última linha para acima do controle', (tester) async {
      await pumpNotificationsPage(tester, busyScene());

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await settlePage(tester);

      expect(
        tester.getBottomLeft(find.text('Você aceitou o convite')).dy,
        lessThan(tester.getTopLeft(find.byKey(_unreadOnly)).dy),
      );
    });
  });

  group('topo', () {
    testWidgets('ajustes abre as preferências de notificação', (tester) async {
      await pumpNotificationsPage(tester, busyScene());

      await tester.tap(find.byTooltip('Preferências de notificação'));
      await settlePage(tester);

      expect(_destination('/athlete/settings/notifications'), findsOneWidget);
    });
  });

  group('baralho', () {
    testWidgets('a ação principal marca lida e abre o destino', (tester) async {
      final page = await pumpNotificationsPage(tester, [
        deckInvite(),
        deckPayment(),
      ]);

      await tester.tap(_onCard('invite', _primary));
      await settlePage(tester);

      expect(page.inbox.writes, ['read:invite']);
      expect(_destination('/torneios-convite/invite-1'), findsOneWidget);
    });

    testWidgets('abre o destino mesmo sem a gravação confirmar', (
      tester,
    ) async {
      final page = await pumpNotificationsPage(tester, [deckInvite()]);
      page.inbox.failure = StateError('sem rede');

      await tester.tap(_onCard('invite', _primary));
      await settlePage(tester);

      expect(_destination('/torneios-convite/invite-1'), findsOneWidget);
    });

    testWidgets('lembrete de reserva abre a aba Agenda', (tester) async {
      await pumpNotificationsPage(tester, [deckClock()]);

      await tester.tap(_onCard('clock', _primary));
      await settlePage(tester);

      expect(_destination('/discover?tab=agenda'), findsOneWidget);
    });

    testWidgets('Recusar o convite de dupla mostra o desfecho no cartão', (
      tester,
    ) async {
      final page = await pumpNotificationsPage(tester, [
        deckInvite(),
        deckPayment(),
      ]);

      await tester.tap(_onCard('invite', _secondary));
      await settlePage(tester);

      expect(page.service.declined, ['invite-1:true']);
      expect(
        find.descendant(
          of: deckCardFinder('invite'),
          matching: find.text('Você recusou o convite'),
        ),
        findsOneWidget,
      );

      page.time.elapse(const Duration(seconds: 3));
      await settlePage(tester);

      expect(deckCardFinder('invite'), findsNothing);
      expect(find.text('Você recusou o convite'), findsOneWidget);
    });

    testWidgets('falha ao recusar avisa e devolve os botões', (tester) async {
      final page = await pumpNotificationsPage(tester, [deckInvite()]);
      page.service.failure = Exception('Este convite já expirou.');

      await tester.tap(_onCard('invite', _secondary));
      await settlePage(tester);

      expect(
        find.textContaining('Não foi possível recusar o convite. Este convite'),
        findsOneWidget,
      );
      expect(find.text('Recusar'), findsOneWidget);
    });

    testWidgets('Recusar o convite para jogar abre o convite com o aviso', (
      tester,
    ) async {
      final page = await pumpNotificationsPage(tester, [
        triageNotification(
          'jogar',
          type: 'booking_invite',
          data: const {'inviteId': 'i9'},
        ),
      ]);

      await tester.tap(_onCard('jogar', _secondary));
      await settlePage(tester);

      expect(page.service.declined, isEmpty);
      expect(_destination('/convite/i9'), findsOneWidget);
      expect(
        find.text('Abra o convite para recusar na tela de detalhes.'),
        findsOneWidget,
      );
    });

    testWidgets('Depois traz o cartão seguinte', (tester) async {
      await pumpNotificationsPage(tester, busyScene());
      expect(find.text('1 de 4'), findsOneWidget);

      await tester.tap(find.byKey(_defer));
      await settlePage(tester);

      expect(find.text('2 de 4'), findsOneWidget);
      expect(_onCard('invite', _primary).hitTestable(), findsOneWidget);
    });

    testWidgets('marcar o último como lido mostra "Tudo em dia"', (
      tester,
    ) async {
      await pumpNotificationsPage(tester, [deckPayment()]);

      await tester.tap(find.byTooltip('Mais opções'));
      await settlePage(tester);
      await tester.tap(find.text('Marcar como lida'));
      await settlePage(tester);

      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(find.text('Pede você'), findsNothing);
      expect(find.text('Novidades'), findsOneWidget);
    });
  });

  group('cartão saindo', () {
    testWidgets('o texto já se apagou quando a chapa fica transparente', (
      tester,
    ) async {
      await pumpNotificationsPage(tester, busyScene());
      await tester.tap(find.byKey(_readAll));
      await tester.pump();

      var translucentFrames = 0;
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final card = deckCardFinder('clock');
        if (card.evaluate().isEmpty) break;
        final opacity = _opacityOf(tester, card);
        if (opacity > 0.98) continue;
        translucentFrames++;
        expect(_blankOf(tester, card), greaterThan(0.95), reason: '$frame');
      }

      expect(translucentFrames, greaterThan(2));
    });
  });

  group('novidades', () {
    testWidgets('tocar a linha marca lida e abre', (tester) async {
      final page = await pumpNotificationsPage(tester, busyScene());

      await tester.tap(find.text('Você subiu no ranking'));
      await settlePage(tester);

      expect(page.inbox.writes, ['read:ranking']);
      expect(_destination('/competir/ranking'), findsOneWidget);
    });

    testWidgets('a pilha do torneio abre e recolhe', (tester) async {
      await pumpNotificationsPage(tester, tournamentScene());
      expect(find.text('Mais 6'), findsOneWidget);

      await tester.tap(find.textContaining('Copa Verão 8'));
      await settlePage(tester);
      expect(find.text('Mais 6'), findsNothing);
      expect(find.text('Tabela publicada'), findsOneWidget);

      await tester.tap(find.textContaining('Copa Verão 8'));
      await settlePage(tester);
      expect(find.text('Mais 6'), findsOneWidget);
      expect(find.text('Tabela publicada'), findsNothing);
    });

    testWidgets('dispensar oferece Desfazer, e desfazer devolve', (
      tester,
    ) async {
      final page = await pumpNotificationsPage(tester, busyScene());

      await tester.drag(
        find.text('Você subiu no ranking'),
        const Offset(-300, 0),
      );
      await settlePage(tester);
      expect(find.text('Você subiu no ranking'), findsNothing);

      await tester.tap(find.byKey(_undo));
      await settlePage(tester);

      expect(find.text('Você subiu no ranking'), findsOneWidget);
      expect(find.byKey(_undo), findsNothing);
      expect(page.inbox.writes, isEmpty);
    });

    testWidgets('ir para segundo plano grava a dispensa em aberto', (
      tester,
    ) async {
      final page = await pumpNotificationsPage(tester, busyScene());
      await tester.drag(
        find.text('Você subiu no ranking'),
        const Offset(-300, 0),
      );
      await settlePage(tester);
      expect(page.inbox.writes, isEmpty);

      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }

      expect(page.inbox.writes, ['dismiss:ranking']);
      for (final state in const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await settlePage(tester);
      expect(find.byKey(_undo), findsNothing);
    });
  });

  group('controle', () {
    testWidgets('Ler tudo não tira do baralho o que espera resposta', (
      tester,
    ) async {
      final page = await pumpNotificationsPage(tester, busyScene());

      await tester.tap(find.byKey(_readAll));
      await settlePage(tester);

      expect(page.inbox.writes, ['readAll:clock,ranking']);
      expect(deckCardFinder('clock'), findsNothing);
      expect(find.text('1 de 3'), findsOneWidget);
      expect(_onCard('invite', _primary).hitTestable(), findsOneWidget);
    });

    testWidgets('falha ao ler tudo avisa', (tester) async {
      final page = await pumpNotificationsPage(tester, busyScene());
      page.inbox.failure = Exception('x');

      await tester.tap(find.byKey(_readAll));
      await settlePage(tester);

      expect(
        find.textContaining('Não foi possível marcar tudo como lido.'),
        findsOneWidget,
      );
    });

    testWidgets('Só não lidas esconde as lidas e volta', (tester) async {
      await pumpNotificationsPage(tester, busyScene());

      await tester.tap(find.byKey(_unreadOnly));
      await settlePage(tester);
      expect(find.text('Você subiu no ranking'), findsOneWidget);
      expect(find.text('Inscrição confirmada'), findsNothing);

      await tester.tap(find.byKey(_unreadOnly));
      await settlePage(tester);
      expect(find.text('Inscrição confirmada'), findsOneWidget);
    });

    testWidgets('Limpar novidades esvazia a lista e dá para desfazer', (
      tester,
    ) async {
      await pumpNotificationsPage(tester, allClearScene());

      await tester.tap(find.byKey(_clearNews));
      await settlePage(tester);
      expect(find.text('Novidades'), findsNothing);
      expect(find.text('Você não tem notificações.'), findsOneWidget);

      await tester.tap(find.byKey(_undo));
      await settlePage(tester);
      expect(find.text('Novidades'), findsOneWidget);
    });

    testWidgets('↑ aparece quando o baralho sai da vista e volta ao topo', (
      tester,
    ) async {
      await pumpNotificationsPage(
        tester,
        busyScene(),
        size: const Size(390, 700),
      );
      expect(find.byKey(_backToTop), findsNothing);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
      await settlePage(tester);
      expect(find.byKey(_backToTop), findsOneWidget);

      await tester.tap(find.byKey(_backToTop));
      await settlePage(tester);
      expect(find.byKey(_backToTop), findsNothing);
      expect(find.text('Pede você').hitTestable(), findsOneWidget);
    });
  });

  group('sem conteúdo', () {
    testWidgets('caixa vazia: tudo em dia e nada para limpar', (tester) async {
      await pumpNotificationsPage(tester, const []);

      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(find.text('Você não tem notificações.'), findsOneWidget);
      expect(find.byKey(_unreadOnly), findsNothing);
      expect(find.byKey(_clearNews), findsNothing);
    });

    testWidgets('carregando mostra o esqueleto, não "Tudo em dia"', (
      tester,
    ) async {
      final page = NotificationsPageHarness(busyScene());
      addTearDown(page.router.dispose);
      setTriageSurface(tester, size: const Size(320, 568));
      await tester.pumpWidget(
        page.app(brightness: Brightness.dark, still: false),
      );

      expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
      expect(find.text('Tudo em dia'), findsNothing);
      expect(tester.takeException(), isNull);
      await settlePage(tester);
    });

    testWidgets('erro ao abrir explica e deixa tentar de novo', (tester) async {
      final page = await pumpNotificationsPage(
        tester,
        busyScene(),
        size: const Size(320, 568),
        textScale: 1.3,
        before: (page) => page.inbox.openFailure = StateError('firestore x'),
      );
      expect(
        find.text('Não foi possível carregar as notificações'),
        findsOneWidget,
      );
      expect(find.textContaining('firestore'), findsNothing);

      page.inbox.openFailure = null;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pump();
      expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
      await settlePage(tester);

      expect(find.text('Pede você'), findsOneWidget);
    });
  });

  testWidgets('o fundo acompanha o tema claro', (tester) async {
    await pumpNotificationsPage(
      tester,
      busyScene(),
      brightness: Brightness.light,
    );

    final context = tester.element(find.text('Notificações'));
    final page = tester.widget<Scaffold>(find.byType(Scaffold));

    expect(page.backgroundColor, context.themeColors.canvas);
  });
}
