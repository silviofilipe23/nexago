import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pass_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_sheet.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_sheet_footer.dart';

import 'agenda_pass_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `AGENDA_PASS_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  setUpAll(setUpAgendaPassTests);

  void shot(
    String name, {
    List<AthleteAgendaItem>? items,
    bool open = true,
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    double? maxHeight,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: agendaPassShotsDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      setAgendaPassSurface(tester, size: size, textScale: textScale);
      final controller = DraggableScrollableController();
      addTearDown(controller.dispose);
      final all = items ?? agendaPassFixtureItems();
      final deck = buildAgendaPassDeck(all, now: agendaPassTestNow);
      await pumpAgendaPassHost(
        tester,
        Builder(
          builder: (context) => ColoredBox(
            color: context.themeColors.canvas,
            child: Stack(
              children: [
                AgendaSheet(
                  controller: controller,
                  peekHeight: 190,
                  maxHeight: maxHeight ?? size.height - 124,
                  bottomInset: 110,
                  allItems: all,
                  now: agendaPassTestNow,
                  peekItem: agendaPassPeekItem(deck, deck.initialIndex),
                  onPickUpcoming: (_) {},
                  onOpenItem: (_) {},
                  onRowAction: (_, _) {},
                  onSubscribeCalendar: () {},
                  onReserveCourt: () {},
                  upcomingFooter: [
                    if (all.isNotEmpty)
                      AgendaSheetLinkRow(
                        icon: Icons.event_repeat_rounded,
                        title: 'Meu plano de horário',
                        subtitle: 'Toda terça, 19:00 às 20:00 · Quadra 3',
                        onTap: () {},
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        brightness: brightness,
      );
      if (open) {
        controller.jumpTo(1);
        await tester.pump();
      }
      await act?.call(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await saveAgendaPassShot(tester, name);
      debugDisableShadows = true;
    });
  }

  Future<void> history(WidgetTester tester) =>
      tester.tap(find.text('Histórico'));

  Future<void> scrollToEnd(WidgetTester tester) async {
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
  }

  Future<void> openFilter(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Filtrar por tipo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> filterRentals(WidgetTester tester) async {
    await openFilter(tester);
    await tester.tap(find.text('Reservas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> search(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Buscar na agenda'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'litoral');
  }

  const light = Brightness.light;
  const small = Size(320, 568);

  shot('fechada', open: false);
  shot('fechada-claro', open: false, brightness: light);
  shot('fechada-escala13', open: false, textScale: 1.3);
  shot('fechada-320', open: false, size: small);
  shot('proximos');
  shot('proximos-fim', act: scrollToEnd);
  shot('historico', act: history);
  shot('filtro-menu', act: openFilter);
  shot('filtro-menu-claro', act: openFilter, brightness: light);
  shot('filtro-reservas', act: filterRentals);
  shot('filtro-reservas-claro', act: filterRentals, brightness: light);
  shot('busca', act: search);
  shot('busca-claro', act: search, brightness: light);
  shot('vazia-fechada', open: false, items: const []);
  shot('vazia', items: const []);
  shot('vazia-historico', items: const [], act: history);
  shot('proximos-claro', brightness: light);
  shot('proximos-fim-claro', brightness: light, act: scrollToEnd);
  shot('historico-claro', brightness: light, act: history);
  shot('proximos-320', size: small);
  shot('historico-320', size: small, act: history);
  shot('filtro-menu-320', size: small, act: openFilter);
  shot('proximos-escala13', textScale: 1.3);
  shot('historico-escala13', textScale: 1.3, act: history);
  shot('proximos-320-escala13', size: small, textScale: 1.3);
  shot('proximos-tablet', size: const Size(834, 1194));
}
