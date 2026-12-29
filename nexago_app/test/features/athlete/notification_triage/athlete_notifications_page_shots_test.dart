import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';

import 'athlete_notifications_page_test_support.dart';
import 'triage_deck_test_support.dart';

/// Fotos da página inteira, para comparar com o protótipo aprovado:
/// `TRIAGE_SHOTS=/pasta flutter test --no-pub <este arquivo>`.
void main() {
  setUpAll(setUpTriageDeckTests);

  void shot(
    String name,
    List<AthleteInboxNotification> Function() items, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Future<void> Function(WidgetTester tester, String name)? then,
    void Function(NotificationsPageHarness page)? before,
  }) {
    for (final brightness in Brightness.values) {
      final theme = brightness == Brightness.dark ? 'escuro' : 'claro';
      testWidgets('$name-$theme', skip: triageShotsDir == null, (tester) async {
        // O teste troca sombra por contorno; na foto ela precisa aparecer.
        debugDisableShadows = false;
        try {
          await pumpNotificationsPage(
            tester,
            items(),
            size: size,
            textScale: textScale,
            brightness: brightness,
            before: before,
          );
          await (then ?? saveTriageShot)(tester, '$name-$theme');
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }

  Future<void> Function(WidgetTester, String) after(
    Future<void> Function(WidgetTester tester) act,
  ) => (tester, name) async {
    await act(tester);
    await settlePage(tester);
    await saveTriageShot(tester, name);
  };

  Future<void> scroll(WidgetTester tester) =>
      tester.drag(find.byType(CustomScrollView), const Offset(0, -900));

  shot('cheio', busyScene);
  shot('torneio', tournamentScene);
  shot('emdia', allClearScene);
  shot('vazia', () => const []);
  shot('cheio-320', busyScene, size: const Size(320, 568));
  shot('cheio-320-130', busyScene, size: const Size(320, 568), textScale: 1.3);
  shot('cheio-tablet', busyScene, size: const Size(834, 1194));
  shot('cheio-fim', busyScene, then: after(scroll));
  shot(
    'torneio-pilha',
    tournamentScene,
    then: after((tester) => tester.tap(find.textContaining('Copa Verão 8'))),
  );
  shot(
    'cheio-desfazer',
    busyScene,
    then: after(
      (tester) => tester.drag(
        find.text('Você subiu no ranking'),
        const Offset(-300, 0),
      ),
    ),
  );
  shot(
    'cheio-filtro',
    busyScene,
    then: after(
      (tester) => tester.tap(find.byKey(const Key('triage-control-unread'))),
    ),
  );
  shot(
    'cheio-menu',
    busyScene,
    then: after((tester) => tester.tap(find.byTooltip('Mais opções'))),
  );
  shot(
    'erro',
    busyScene,
    before: (page) => page.inbox.openFailure = StateError('x'),
  );

  // O cartão resolvido descendo por cima do próximo e das novidades.
  shot(
    'cheio-saindo',
    busyScene,
    then: (tester, name) async {
      await tester.tap(find.byKey(const Key('triage-control-read-all')));
      await tester.pump();
      for (var frame = 1; frame <= 12; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (frame.isEven) {
          await saveTriageShot(tester, '$name-${'$frame'.padLeft(2, '0')}');
        }
      }
      await settlePage(tester);
    },
  );

  testWidgets('carregando', skip: triageShotsDir == null, (tester) async {
    for (final brightness in Brightness.values) {
      setTriageSurface(tester);
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      final page = NotificationsPageHarness(busyScene());
      addTearDown(page.router.dispose);
      await tester.pumpWidget(page.app(brightness: brightness, still: false));
      await saveTriageShot(tester, 'carregando-${brightness.name}');
      await settlePage(tester);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
