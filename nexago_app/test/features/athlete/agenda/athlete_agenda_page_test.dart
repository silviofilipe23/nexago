import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda/agenda_month_picker_sheet.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_carousel.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_strip.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_sheet.dart';

import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';
import 'athlete_agenda_page_test_support.dart';

/// A tela da Agenda inteira: o passe do próximo compromisso, a pilha do que
/// precisa do atleta, a ação do polegar e a folha com a agenda toda.
void main() {
  setUpAll(setUpAgendaPassTests);

  /// Texto no baralho (a tira do topo repete o tempo que falta).
  Finder onPass(String text) => find.descendant(
    of: find.byType(AgendaPassCarousel),
    matching: find.text(text),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('falha ao carregar mostra frase amigável, nunca o erro cru', (
    tester,
  ) async {
    await pumpAgendaPage(
      tester,
      bookings: Stream.error(const SocketException('Failed host lookup')),
    );

    expect(find.textContaining('Sem conexão'), findsOneWidget);
    expect(find.textContaining('SocketException'), findsNothing);
    expect(find.textContaining('Failed host lookup'), findsNothing);
  });

  group('o passe da frente', () {
    testWidgets('abre no próximo compromisso, com o tempo que falta e a ação '
        'da hora', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());

      // A aula das 07:00 já foi: a tela abre na reserva das 19:00.
      expect(find.text('COMEÇA EM'), findsOneWidget);
      expect(onPass('1h40'), findsOneWidget);
      expect(find.text('Como chegar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem nada hoje, mostra o próximo dia sem o atleta procurar', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        items: [agendaPassRental('daqui-3-dias', DateTime(2027, 1, 15, 19))],
      );

      expect(find.text('FALTAM'), findsOneWidget);
      expect(onPass('3'), findsOneWidget);
      expect(find.text('Pôr no calendário'), findsOneWidget);
      expect(find.text('Sem jogos marcados.'), findsNothing);
    });

    testWidgets('arrastar para o lado passa ao compromisso seguinte', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());

      await tester.drag(find.byType(AgendaPassCarousel), const Offset(-320, 0));
      await settle(tester);

      // Clubinho de amanhã, com o Pix em aberto: a ação vira pagar.
      expect(find.text('Como chegar'), findsNothing);
      expect(find.widgetWithText(InkWell, 'Pagar Pix'), findsWidgets);
    });

    testWidgets('a contagem anda com o relógio, sem o atleta tocar em nada', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      var now = agendaPassTestNow;
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        clock: () => now,
      );
      expect(onPass('1h40'), findsOneWidget);

      now = now.add(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 21));

      expect(onPass('1h30'), findsOneWidget);
    });

    testWidgets('sair da aba e voltar devolve o próximo compromisso à frente', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      final container = await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
      );
      final tab = container.read(athleteShellTabIndexProvider.notifier);
      tab.state = athleteShellAgendaTabIndex;
      await tester.pump();
      await tester.drag(find.byType(AgendaPassCarousel), const Offset(-320, 0));
      await settle(tester);
      expect(find.text('Como chegar'), findsNothing);

      tab.state = 0;
      await settle(tester);

      expect(find.text('Como chegar'), findsOneWidget);
    });
  });

  group('agenda vazia', () {
    testWidgets('mostra os passes em branco e convida a reservar', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      final container = await pumpAgendaPage(tester);

      expect(find.text('Sem jogos marcados.'), findsOneWidget);
      expect(find.text('Precisa de você'), findsNothing);

      await tester.tap(find.text('Reservar quadra').hitTestable());
      await tester.pump();

      // Leva à aba Jogar, já no mapa de quadras.
      expect(
        container.read(athleteShellTabIndexProvider),
        athleteShellJogarTabIndex,
      );
      expect(container.read(jogarTabViewProvider), JogarTabView.courts);
    });
  });

  group('Precisa de você', () {
    testWidgets('junta cobranças e convites numa pilha, com o total', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        pendencies: agendaThreePendencies,
      );

      expect(find.text('Precisa de você'), findsOneWidget);
      expect(find.textContaining('205,00'), findsOneWidget);

      await tester.tap(find.text('Precisa de você'));
      await settle(tester);

      expect(find.text('Mensalidade de janeiro'), findsOneWidget);
      expect(find.text('Convite de dupla'), findsOneWidget);
    });

    testWidgets('não aparece quando nada espera o atleta', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());

      expect(find.text('Precisa de você'), findsNothing);
    });
  });

  group('a agenda inteira (folha)', () {
    testWidgets('fechada, espia o compromisso seguinte ao da frente', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());

      expect(find.text('Depois'), findsOneWidget);
      expect(find.text('Todos os 7'), findsOneWidget);
      expect(find.byType(AgendaPassStrip).hitTestable(), findsNothing);
    });

    testWidgets('aberta, tem Próximos e Histórico e o passe vira uma tira', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());

      await openAgendaSheet(tester);

      expect(find.text('Próximos'), findsOneWidget);
      expect(find.text('Histórico'), findsOneWidget);
      expect(find.byType(AgendaPassStrip).hitTestable(), findsOneWidget);
      // O que ficou por baixo não recebe toque.
      expect(find.text('Como chegar').hitTestable(), findsNothing);

      await tester.tap(find.text('Histórico'));
      await settle(tester);

      expect(find.textContaining('Janeiro de 2027'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tocar num compromisso de Próximos fecha a folha e traz o '
        'passe dele para a frente', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());
      await openAgendaSheet(tester);

      await tester.tap(find.text('Jogo com Marina Prado').hitTestable());
      await settle(tester);

      expect(find.byType(AgendaPassStrip).hitTestable(), findsNothing);
      expect(find.text('Ver jogo').hitTestable(), findsOneWidget);
    });

    testWidgets('a tira do topo fecha a folha', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());
      await openAgendaSheet(tester);

      await tester.tap(find.byType(AgendaPassStrip));
      await settle(tester);

      expect(find.text('Como chegar').hitTestable(), findsOneWidget);
    });

    testWidgets('"ir para uma data" abre o mês', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());
      await openAgendaSheet(tester);

      await tester.tap(find.byTooltip('Ir para uma data'));
      await settle(tester);

      expect(find.text('Assinar no calendário do celular'), findsWidgets);
      expect(
        find.byKey(const Key('agenda-subscribe-calendar')),
        findsOneWidget,
      );
    });
  });

  group('a agenda muda com a tela aberta', () {
    AgendaPassCarousel carousel(WidgetTester tester) =>
        tester.widget<AgendaPassCarousel>(find.byType(AgendaPassCarousel));
    String frontId(WidgetTester tester) {
      final deck = carousel(tester);
      return deck.items[deck.controller.page!.round()].id;
    }

    bool sheetAttached(WidgetTester tester) => tester
        .widget<AgendaSheet>(find.byType(AgendaSheet))
        .controller
        .isAttached;

    testWidgets('de vazia para cheia, e de volta, a folha continua valendo', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      final container = await pumpAgendaPage(tester);
      final items = container.read(agendaTestItems.notifier);

      items.state = agendaPassFixtureItems();
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(sheetAttached(tester), isTrue);
      await openAgendaSheet(tester);
      expect(find.byType(AgendaPassStrip).hitTestable(), findsOneWidget);

      items.state = const [];
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(sheetAttached(tester), isTrue);
      expect(find.text('Sem jogos marcados.'), findsOneWidget);
    });

    testWidgets('dados chegando em etapas: a frente acompanha o próximo, sem '
        'ficar presa num pulo que o atleta não fez', (tester) async {
      setAgendaPassSurface(tester);
      final all = agendaPassFixtureItems();
      AthleteAgendaItem pick(String id) => all.firstWhere((i) => i.id == id);
      final container = await pumpAgendaPage(
        tester,
        items: [pick('reserva-19')],
      );
      final items = container.read(agendaTestItems.notifier);

      items.state = [pick('reserva-19'), pick('aula-12'), pick('aula-14')];
      await settle(tester);
      items.state = [...items.state!, pick('reserva-12')];
      await settle(tester);

      // A reserva de hoje às 19:00 chegou por último e é o próximo.
      expect(frontId(tester), 'reserva-12');
    });

    testWidgets('tocar num indicador vira o baralho animando, e o passe '
        'escolhido fica na frente', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());
      final start = carousel(tester).controller.page!;

      await tester.tap(find.byKey(const ValueKey('agenda-pass-indicator-3')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 60));

      final midway = carousel(tester).controller.page!;
      expect(midway, greaterThan(start));
      expect(midway, lessThan(3));

      await settle(tester);
      expect(carousel(tester).controller.page, 3);
      // Passou por outros no caminho e não ficou em nenhum deles.
      await tester.pump(const Duration(seconds: 21));
      expect(carousel(tester).controller.page, 3);
    });

    testWidgets('erro com a folha aberta: depois de tentar de novo a tela '
        'volta inteira, com o passe e as ações', (tester) async {
      setAgendaPassSurface(tester);
      final container = await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
      );
      await openAgendaSheet(tester);

      container.read(agendaTestBookingsFail.notifier).state = true;
      await settle(tester);
      expect(find.textContaining('Sem conexão'), findsOneWidget);

      container.read(agendaTestBookingsFail.notifier).state = false;
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Como chegar').hitTestable(), findsOneWidget);
      expect(find.byType(AgendaPassStrip).hitTestable(), findsNothing);
    });
  });

  testWidgets(
    'celular deitado: a busca continua aberta quando o teclado sobe',
    (tester) async {
      setAgendaPassSurface(tester, size: const Size(844, 390));
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        inShell: true,
      );
      await openAgendaSheet(tester);
      await tester.tap(find.byTooltip('Buscar na agenda'));
      await settle(tester);
      expect(find.byType(TextField), findsOneWidget);

      for (final keyboard in [60.0, 120.0, 180.0, 210.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.takeException(), isNull, reason: 'teclado em $keyboard');
      }
      await settle(tester);

      expect(find.byType(TextField), findsOneWidget);
      // Sem espaço para as duas coisas, a tira cede o lugar aos resultados.
      expect(find.byType(AgendaPassStrip).hitTestable(), findsNothing);
    },
  );

  group('Histórico', () {
    testWidgets('jogo antigo abre o passe usado, com o placar e o story', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());
      await openAgendaSheet(tester);
      await tester.tap(find.text('Histórico'));
      await settle(tester);

      // Reserva de dezembro: fora da janela do botão na linha.
      await tester.tap(find.textContaining('Quadra 3 · 19:00').first);
      await settle(tester);

      expect(find.text('Lançar placar').hitTestable(), findsWidgets);
      expect(find.byTooltip('Postar no story'), findsWidgets);
      expect(find.text('Ver detalhes'), findsOneWidget);
    });
  });

  testWidgets('a tira do topo tem ação de toque para o leitor de tela', (
    tester,
  ) async {
    setAgendaPassSurface(tester);
    final handle = tester.ensureSemantics();
    await pumpAgendaPage(tester, items: agendaPassFixtureItems());
    await openAgendaSheet(tester);

    expect(
      tester
          .getSemantics(find.byType(AgendaPassStrip))
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    handle.dispose();
  });

  group('topo', () {
    testWidgets('o sino abre as notificações', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems(), unread: 2);

      await tester.tap(find.byTooltip('Notificações · 2 não lidas'));
      await settle(tester);

      expect(find.text('destino athleteNotifications'), findsOneWidget);
    });
  });

  testWidgets('atalho do seletor fecha a folha e abre a assinatura', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    var subscribed = 0;
    DateTime? picked = DateTime(2000);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                picked = await showAgendaMonthPicker(
                  context,
                  items: const [],
                  now: DateTime.now(),
                  onSubscribeCalendar: () => subscribed++,
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-subscribe-calendar')));
    await tester.pumpAndSettle();

    expect(subscribed, 1);
    expect(picked, isNull);
    expect(find.text('Ir para uma data'), findsNothing);
  });
}
