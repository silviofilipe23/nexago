import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pass_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_sheet.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_sheet_footer.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_sheet_labels.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_sheet_peek.dart';

import 'agenda_pass_test_support.dart';

const _peekHeight = 190.0;

/// O que a folha avisou para a página.
class _Calls {
  final picked = <String>[];
  final opened = <String>[];
  final actions = <(String, AgendaPassActionKind)>[];
  int subscribed = 0;
}

void main() {
  setUpAll(setUpAgendaPassTests);

  late DraggableScrollableController controller;
  late _Calls calls;

  Future<void> pumpSheet(
    WidgetTester tester, {
    List<AthleteAgendaItem>? items,
    bool open = true,
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    List<Widget> footer = const [],
    bool withPeek = true,
    ValueNotifier<double>? peekHeight,
  }) async {
    setAgendaPassSurface(tester, size: size, textScale: textScale);
    controller = DraggableScrollableController();
    addTearDown(controller.dispose);
    calls = _Calls();
    final all = items ?? agendaPassFixtureItems();
    final deck = buildAgendaPassDeck(all, now: agendaPassTestNow);
    final peek = peekHeight ?? ValueNotifier(_peekHeight);
    await pumpAgendaPassHost(
      tester,
      ValueListenableBuilder(
        valueListenable: peek,
        builder: (_, height, _) => Stack(
          children: [
            AgendaSheet(
              controller: controller,
              peekHeight: height,
              maxHeight: size.height - 124,
              bottomInset: 110,
              allItems: all,
              now: agendaPassTestNow,
              peekItem: withPeek
                  ? agendaPassPeekItem(deck, deck.initialIndex)
                  : null,
              onPickUpcoming: (item) => calls.picked.add(item.id),
              onOpenItem: (item) => calls.opened.add(item.id),
              onRowAction: (item, kind) => calls.actions.add((item.id, kind)),
              onSubscribeCalendar: () => calls.subscribed++,
              upcomingFooter: footer,
            ),
          ],
        ),
      ),
      brightness: brightness,
    );
    if (!open) return;
    controller.jumpTo(1);
    await tester.pump();
  }

  Finder row(String id) => find.byKey(ValueKey('agenda-sheet-row-$id'));
  Finder inRow(String id, String text) =>
      find.descendant(of: row(id), matching: find.text(text));

  Future<void> openHistory(WidgetTester tester) async {
    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
  }

  Future<void> chooseFilter(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip('Filtrar por tipo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  group('fechada', () {
    testWidgets('espia o compromisso seguinte e o total de Próximos', (
      tester,
    ) async {
      await pumpSheet(tester, open: false);

      final peek = find.byType(AgendaSheetPeek);
      Finder inPeek(String text) =>
          find.descendant(of: peek, matching: find.text(text));
      expect(inPeek('Depois'), findsOneWidget);
      expect(inPeek('Todos os 7'), findsOneWidget);
      expect(inPeek('Clubinho das Quartas'), findsOneWidget);
      expect(inPeek('Amanhã · qua 13/01 · 18:30'), findsOneWidget);
      expect(inPeek('Pagar Pix'), findsOneWidget);
    });

    testWidgets('no último passe avisa que não há nada depois', (tester) async {
      await pumpSheet(tester, open: false, withPeek: false);

      expect(find.text('Nada depois deste'), findsOneWidget);
    });

    testWidgets('conta nova convida a marcar', (tester) async {
      await pumpSheet(tester, open: false, items: const []);

      expect(find.text('Agenda inteira'), findsOneWidget);
      expect(
        find.text('O que você marcar entra aqui, por dia'),
        findsOneWidget,
      );
    });

    testWidgets('tocar nela abre, sem trazer passe nenhum', (tester) async {
      await pumpSheet(tester, open: false);

      await tester.tap(find.text('Depois'));
      await tester.pumpAndSettle();

      expect(controller.pixels, moreOrLessEquals(720, epsilon: 0.5));
      expect(calls.picked, isEmpty);
    });

    testWidgets('arrastar para cima abre e o cabeçalho para baixo fecha', (
      tester,
    ) async {
      await pumpSheet(tester, open: false);

      await tester.drag(find.text('Depois'), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(controller.pixels, moreOrLessEquals(720, epsilon: 0.5));

      await tester.drag(find.text('Próximos'), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(controller.pixels, moreOrLessEquals(_peekHeight, epsilon: 0.5));
    });

    testWidgets('leitor de tela só enxerga a espiada', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpSheet(tester, open: false);

      expect(
        find.bySemanticsLabel(
          'Abrir a agenda inteira. Depois: Clubinho, Clubinho das Quartas, '
          'amanhã 18:30, Pagar Pix',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Próximos, 7 compromissos'), findsNothing);
      semantics.dispose();
    });
  });

  group('aberta', () {
    testWidgets('as abas contam 7 e 8, e o cancelado só está no Histórico', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpSheet(tester);

      expect(find.bySemanticsLabel('Próximos, 7 compromissos'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Histórico, 8 compromissos'),
        findsOneWidget,
      );
      expect(row('reserva-10-12'), findsNothing);

      await openHistory(tester);
      expect(inRow('reserva-10-12', 'Cancelada'), findsOneWidget);
      expect(row('reserva-12'), findsNothing);
      semantics.dispose();
    });

    testWidgets('segue a ordem do relógio, com os blocos do desenho', (
      tester,
    ) async {
      await pumpSheet(tester);

      const order = [
        'aula-12',
        'reserva-12',
        'clubinho-13',
        'aula-14',
        'bora-14',
        'open-verao',
        'reserva-19',
      ];
      // A posição sai do layout: a lista é montada inteira.
      final tops = [
        for (final id in order)
          (tester.renderObject(row(id)) as RenderBox)
              .localToGlobal(Offset.zero)
              .dy,
      ];
      expect(tops, [...tops]..sort());
      for (final title in [
        'Hoje  ter 12/01',
        'Amanhã  qua 13/01',
        'Quinta  14/01',
        'Sábado e domingo  16 e 17/01',
        'Terça  19/01',
      ]) {
        expect(find.text(title, findRichText: true), findsOneWidget);
      }
    });

    testWidgets('a linha diz o estado de cada compromisso', (tester) async {
      await pumpSheet(tester);

      expect(inRow('aula-12', 'Presente'), findsOneWidget);
      expect(inRow('reserva-12', 'em 1h40 min'), findsOneWidget);
      expect(inRow('open-verao', 'Inscrito'), findsOneWidget);
      expect(inRow('reserva-19', 'em 7 dias'), findsOneWidget);
    });

    testWidgets('a leitura da linha traz tipo, lugar, hora e estado', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpSheet(tester);

      expect(
        find.bySemanticsLabel(
          'Reserva, Arena Pé na Areia, hoje 19:00, em 1h40 min',
        ),
        findsOneWidget,
      );
      // O botão da linha continua sendo um alvo à parte.
      expect(
        find.bySemanticsLabel('Pagar Pix, Clubinho das Quartas'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('tocar em Próximos traz o passe; no Histórico, abre', (
      tester,
    ) async {
      await pumpSheet(tester);

      await tester.tap(row('reserva-12'));
      expect(calls.picked, ['reserva-12']);
      expect(calls.opened, isEmpty);

      await openHistory(tester);
      await tester.tap(row('aula-07'));
      expect(calls.opened, ['aula-07']);
      expect(calls.picked, ['reserva-12']);
    });

    testWidgets('Pagar e Lançar placar avisam a ação, sem abrir a linha', (
      tester,
    ) async {
      await pumpSheet(tester);

      await tester.tap(inRow('clubinho-13', 'Pagar Pix'));
      await openHistory(tester);
      await tester.tap(inRow('reserva-09', 'Lançar placar'));

      expect(calls.actions, [
        ('clubinho-13', AgendaPassActionKind.pay),
        ('reserva-09', AgendaPassActionKind.launchScore),
      ]);
      expect(calls.picked, isEmpty);
      expect(calls.opened, isEmpty);
      expect(inRow('reserva-10-12', 'Lançar placar'), findsNothing);
    });

    testWidgets('o fim de Próximos tem o rodapé extra e a assinatura', (
      tester,
    ) async {
      var plan = 0;
      await pumpSheet(
        tester,
        footer: [
          const Text('cartão solto'),
          AgendaSheetLinkRow(
            icon: Icons.event_repeat_rounded,
            title: 'Meu plano de horário',
            subtitle: 'Toda terça',
            onTap: () => plan++,
          ),
        ],
      );

      expect(find.text('cartão solto'), findsOneWidget);
      await scrollTo(tester, find.text('Meu plano de horário'));
      await tester.tap(find.text('Meu plano de horário'));
      await tester.tap(find.text('Assinar no calendário do celular'));
      expect(plan, 1);
      expect(calls.subscribed, 1);

      await openHistory(tester);
      expect(find.text('Assinar no calendário do celular'), findsNothing);
    });

    testWidgets('conta nova: as duas abas explicam o vazio', (tester) async {
      await pumpSheet(tester, items: const []);

      // Uma na espiada (invisível), outra na lista.
      expect(find.text('Nada marcado ainda'), findsNWidgets(2));
      await openHistory(tester);
      expect(find.text('Nada por aqui ainda.'), findsOneWidget);
    });
  });

  group('filtro', () {
    testWidgets('Reservas inclui o Clubinho, e a etiqueta desfaz', (
      tester,
    ) async {
      await pumpSheet(tester);
      await chooseFilter(tester, 'Reservas');

      expect(row('reserva-12'), findsOneWidget);
      expect(row('clubinho-13'), findsOneWidget);
      expect(row('aula-12'), findsNothing);

      await tester.tap(find.text('Reservas'));
      await tester.pumpAndSettle();
      expect(row('aula-12'), findsOneWidget);
    });

    testWidgets('Desafios só existe na aba que tem Bora Jogar', (tester) async {
      await pumpSheet(tester);

      await tester.tap(find.byTooltip('Filtrar por tipo'));
      await tester.pumpAndSettle();
      expect(find.text('Desafios'), findsOneWidget);
      await tester.tap(find.text('Tudo'));
      await tester.pumpAndSettle();

      await openHistory(tester);
      await tester.tap(find.byTooltip('Filtrar por tipo'));
      await tester.pumpAndSettle();
      expect(find.text('Torneios'), findsOneWidget);
      expect(find.text('Desafios'), findsNothing);
    });

    testWidgets('sem resultado oferece limpar', (tester) async {
      await pumpSheet(tester);
      await chooseFilter(tester, 'Desafios');
      await openHistory(tester);

      expect(find.text('Nada com esse filtro'), findsOneWidget);
      await tester.tap(find.text('Limpar filtro'));
      await tester.pumpAndSettle();
      expect(row('reserva-09'), findsOneWidget);
    });
  });

  group('busca', () {
    Future<void> search(WidgetTester tester, String text) async {
      await tester.tap(find.byTooltip('Buscar na agenda'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
    }

    testWidgets('filtra pelo texto e fechar limpa', (tester) async {
      await pumpSheet(tester);
      await search(tester, 'marina');

      expect(row('bora-14'), findsOneWidget);
      expect(row('reserva-12'), findsNothing);

      await tester.tap(find.byTooltip('Fechar busca'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(row('reserva-12'), findsOneWidget);
    });

    testWidgets('fechar a folha fecha a busca e o teclado', (tester) async {
      await pumpSheet(tester);
      await search(tester, 'marina');
      expect(tester.testTextInput.isVisible, isTrue);

      controller.jumpTo(0);
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(row('reserva-12'), findsOneWidget);
    });
  });

  group('ir para data', () {
    Future<void> pickDay(WidgetTester tester, String day) async {
      await tester.tap(find.byTooltip('Ir para uma data'));
      await tester.pumpAndSettle();
      expect(find.text('Ir para uma data'), findsOneWidget);
      await tester.tap(find.text(day).last);
      await tester.pumpAndSettle();
    }

    testWidgets('limpa o filtro e rola até o bloco do dia', (tester) async {
      await pumpSheet(tester, size: const Size(390, 640));
      await chooseFilter(tester, 'Treinos');
      await pickDay(tester, '14');

      expect(row('bora-14'), findsOneWidget);
      // O título do bloco fica logo abaixo do cabeçalho (folha em y=124).
      final top = tester
          .getTopLeft(find.text('Quinta  14/01', findRichText: true))
          .dy;
      expect(top, inInclusiveRange(124 + 72, 124 + 72 + 24));
    });

    testWidgets('dia que passou troca para o Histórico', (tester) async {
      await pumpSheet(tester);
      await pickDay(tester, '7');

      expect(row('aula-07'), findsOneWidget);
      expect(row('reserva-12'), findsNothing);
      expect(find.textContaining('Nada marcado em'), findsNothing);
    });

    testWidgets('dia vazio mostra o mais perto e avisa', (tester) async {
      await pumpSheet(tester);
      await pickDay(tester, '15');
      expect(
        find.text('Nada marcado em 15/01. Mostrando a data mais perto.'),
        findsOneWidget,
      );
    });

    testWidgets('sem nada dali em diante, só avisa', (tester) async {
      await pumpSheet(tester);
      await pickDay(tester, '25');
      expect(find.text('Nada marcado a partir de 25/01.'), findsOneWidget);
    });
  });

  testWidgets('medida nova mantém a folha aberta ou fechada', (tester) async {
    final height = ValueNotifier(_peekHeight);
    addTearDown(height.dispose);
    await pumpSheet(tester, peekHeight: height);

    controller.jumpTo(0);
    await tester.pumpAndSettle();
    height.value = 150;
    await tester.pumpAndSettle();
    expect(controller.pixels, moreOrLessEquals(150, epsilon: 0.5));

    controller.jumpTo(1);
    await tester.pump();
    height.value = 210;
    await tester.pumpAndSettle();
    expect(controller.pixels, moreOrLessEquals(720, epsilon: 0.5));
  });

  group('cabe', () {
    for (final (name, size, scale) in [
      ('320x568', const Size(320, 568), 1.0),
      ('390x844 com fonte 1,3', const Size(390, 844), 1.3),
      ('320x568 com fonte 1,3', const Size(320, 568), 1.3),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('$name, ${brightness.name}', (tester) async {
          await pumpSheet(
            tester,
            open: false,
            size: size,
            textScale: scale,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);
          final context = tester.element(find.byType(AgendaSheetPeek));
          expect(
            tester.getSize(find.byType(AgendaSheetPeek)).height,
            lessThanOrEqualTo(
              agendaSheetPeekContentHeight(MediaQuery.textScalerOf(context)) +
                  1,
            ),
          );

          controller.jumpTo(1);
          await tester.pump();
          await openHistory(tester);
          await chooseFilter(tester, 'Reservas');
          await tester.tap(find.byTooltip('Buscar na agenda'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('os alvos de toque têm pelo menos 44', (tester) async {
      await pumpSheet(tester, size: const Size(320, 568));

      for (final tooltip in [
        'Buscar na agenda',
        'Filtrar por tipo',
        'Ir para uma data',
      ]) {
        final size = tester.getSize(find.byTooltip(tooltip));
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
      final pay = find.ancestor(
        of: inRow('clubinho-13', 'Pagar Pix'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(pay.first).height, greaterThanOrEqualTo(44));
    });
  });

  group('textos', () {
    final now = agendaPassTestNow;
    const upcoming = AthleteAgendaTimeTab.upcoming;
    const past = AthleteAgendaTimeTab.past;

    test('reserva de amanhã não repete o bloco nem usa a conta em horas', () {
      final item = agendaPassRental('r', DateTime(2027, 1, 13, 19));
      expect(agendaSheetStatus(item, now: now), isNull);
    });

    test('reserva a pagar vira botão', () {
      final item = agendaPassRental(
        'r',
        DateTime(2027, 1, 15, 19),
        rawStatus: 'pending_payment',
        needsPayment: true,
        amountReais: 80,
      );
      expect(agendaSheetRowAction(item, tab: upcoming, now: now), (
        kind: AgendaPassActionKind.pay,
        label: 'Pagar',
      ));
    });

    test('torneio ao vivo e estado que já venceu', () {
      final live = agendaPassTournament(
        't',
        DateTime(2027, 1, 12),
        DateTime(2027, 1, 13),
        isLive: true,
      );
      expect(agendaSheetStatus(live, now: now)?.label, 'Ao vivo');
      expect(agendaSheetTimeColumn(live, tab: past), (
        top: '12',
        bottom: 'e 13',
      ));
      final club = agendaPassClub('c', DateTime(2027, 1, 5, 18));
      expect(agendaSheetStatus(club, now: now)?.label, 'Finalizado');
      expect(agendaSheetRowAction(club, tab: past, now: now), isNull);
    });

    test('o subtítulo não repete o tipo, em qualquer ordem', () {
      AthleteAgendaItem club(String subtitle) => AthleteAgendaItem(
        id: 'c',
        kind: AthleteAgendaItemKind.clubSession,
        startsAt: DateTime(2027, 1, 13, 18, 30),
        title: 'Clubinho',
        subtitle: subtitle,
        statusLabel: 'NA LISTA',
        accentColor: Colors.orange,
      );
      for (final raw in ['Arena Litoral · Clubinho', 'Arena Litoral']) {
        expect(
          agendaSheetSubtitle(club(raw), tab: upcoming),
          'Clubinho · Arena Litoral',
        );
      }
      expect(
        agendaSheetSubtitle(club('Arena Litoral'), tab: past),
        'Clubinho · Arena Litoral · 18:30',
      );
    });
  });
}
