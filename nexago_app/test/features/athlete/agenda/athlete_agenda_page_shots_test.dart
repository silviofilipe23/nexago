import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agenda_pass_card_test_support.dart';
import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';
import 'athlete_agenda_page_test_support.dart';

/// Só gera imagem da tela inteira, para comparar com o desenho a olho:
///
/// `AGENDA_PASS_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  setUpAll(setUpAgendaPassTests);

  void shot(
    String name, {
    bool empty = false,
    bool liveTournament = false,
    DateTime? now,
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    FakeViewPadding? insets,
    Future<void> Function(WidgetTester tester)? then,
  }) {
    testWidgets(name, skip: agendaPassShotsDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      setAgendaPassSurface(tester, size: size, textScale: textScale);
      if (insets != null) {
        tester.view.padding = insets;
        tester.view.viewPadding = insets;
      }
      final clock = now ?? agendaPassTestNow;
      await pumpAgendaPage(
        tester,
        inShell: true,
        brightness: brightness,
        now: clock,
        unread: empty ? 0 : 2,
        freeArenas: 3,
        pendencies: empty ? const [] : agendaThreePendencies,
        review: empty ? null : agendaPendingReview,
        nextMatch: liveTournament
            ? agendaPassNextMatch(at: clock.add(const Duration(minutes: 15)))
            : null,
        items: empty
            ? const []
            : liveTournament
            ? [
                agendaPassTournament(
                  'open-verao',
                  clock,
                  clock.add(const Duration(days: 1)),
                  isLive: true,
                ),
                agendaPassRental(
                  'reserva-19',
                  DateTime(2027, 1, 19, 19),
                  now: clock,
                ),
              ]
            : agendaPassFixtureItems(now: clock),
      );
      await then?.call(tester);
      await saveAgendaPassShot(tester, name);
      debugDisableShadows = true;
    });
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  shot('abrir');
  shot('abrir-claro', brightness: Brightness.light);
  shot('folha', then: openAgendaSheet);
  shot('folha-claro', brightness: Brightness.light, then: openAgendaSheet);
  shot(
    'historico',
    then: (tester) async {
      await openAgendaSheet(tester);
      await tapText(tester, 'Histórico');
    },
  );
  shot(
    'passe-usado',
    then: (tester) async {
      await openAgendaSheet(tester);
      await tapText(tester, 'Histórico');
      await tester.tap(find.textContaining('Quadra 3 · 19:00').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    },
  );
  shot(
    'busca-teclado',
    then: (tester) async {
      await openAgendaSheet(tester);
      await tester.tap(find.byTooltip('Buscar na agenda'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(find.byType(TextField), 'aula');
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    },
  );
  shot('pilha', then: (tester) => tapText(tester, 'Precisa de você'));
  shot('vazia', empty: true);
  shot('vazia-claro', empty: true, brightness: Brightness.light);
  shot('torneio-ao-vivo', liveTournament: true);
  shot('jogo-em-andamento', now: DateTime(2027, 1, 12, 19, 20));
  shot('jogo-encerrado', now: DateTime(2027, 1, 12, 20, 30));
  shot('tela-320', size: const Size(320, 568));
  shot('tela-320-folha', size: const Size(320, 568), then: openAgendaSheet);
  shot('fonte-130', textScale: 1.3);
  shot('fonte-130-folha', textScale: 1.3, then: openAgendaSheet);
  // iPhone SE: tela curta, sem entalhe e sem barra de gestos.
  shot(
    'iphone-se',
    size: const Size(375, 667),
    insets: const FakeViewPadding(top: 20),
  );
  shot(
    'iphone-se-pequeno',
    size: const Size(320, 568),
    insets: const FakeViewPadding(top: 20),
  );
  shot('android-pequeno', size: const Size(360, 640));
  shot('android-pequeno-fonte-130', size: const Size(360, 640), textScale: 1.3);
  shot('android-pequeno-fonte-200', size: const Size(360, 640), textScale: 2);
  shot('tablet', size: const Size(834, 1194));
  shot('tablet-deitado', size: const Size(1194, 834));
  shot('celular-deitado', size: const Size(844, 390));
}
