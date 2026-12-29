import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';

import 'triage_deck_test_support.dart';

/// Capturas do baralho, para comparar com o protótipo aprovado:
/// `TRIAGE_SHOTS=/pasta flutter test --no-pub <este arquivo>`.

/// O teste troca sombra por contorno; na captura ela precisa aparecer.
void _shot(
  String description,
  Future<void> Function(WidgetTester tester) body,
) => testWidgets(description, skip: triageShotsDir == null, (tester) async {
  debugDisableShadows = false;
  try {
    await body(tester);
  } finally {
    debugDisableShadows = true;
  }
});

Future<void> _run(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

typedef _Scene = ({
  List<AthleteInboxNotification> items,
  NotificationTriageSession session,
});

_Scene _scene(
  List<AthleteInboxNotification> items, {
  NotificationTriageSession session = const NotificationTriageSession(),
}) => (items: items, session: session);

void main() {
  setUpAll(setUpTriageDeckTests);

  const fresh = NotificationTriageSession();
  final scenes = <String, _Scene>{
    '1-relogio': _scene(deckOfFour()),
    '2-convite': _scene(deckOfFour(), session: fresh.defer('clock')),
    '3-pagamento': _scene(deckOfFour(), session: fresh.bringToFront('payment')),
    '4-placar': _scene(deckOfFour(), session: fresh.bringToFront('score')),
    '5-partida': _scene([deckMatch(), deckReview(), deckInvite()]),
    '6-um-so': _scene([deckReview()]),
    '7-recusando': _scene([
      deckInvite(),
      deckPayment(),
    ], session: fresh.withDecline('invite', TriageDeclineStage.sending)),
    '8-recusou': _scene([
      deckInvite(),
      deckPayment(),
    ], session: fresh.withDecline('invite', TriageDeclineStage.declined)),
    '9-em-dia': _scene(const []),
    '9-filtro-vazio': _scene(
      const [],
      session: const NotificationTriageSession(unreadOnly: true),
    ),
  };

  for (final brightness in Brightness.values) {
    final theme = brightness == Brightness.dark ? 'escuro' : 'claro';

    _shot('cenas ($theme)', (tester) async {
      setTriageSurface(tester, size: const Size(390, 520));
      for (final MapEntry(key: name, value: scene) in scenes.entries) {
        await tester.pumpWidget(const SizedBox());
        await pumpTriageDeck(
          tester,
          items: scene.items,
          session: scene.session,
          brightness: brightness,
        );
        await _run(tester, 70);
        await saveTriageShot(tester, '$name-$theme');
      }
    });

    _shot('movimento ($theme)', (tester) async {
      setTriageSurface(tester, size: const Size(390, 520));
      final host = await pumpTriageDeck(
        tester,
        items: deckOfFour(),
        brightness: brightness,
      );
      final gesture = await tester.startGesture(
        deckRectOf(tester, 'clock').center,
      );
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(130, 0));
      await _run(tester, 20);
      await saveTriageShot(tester, 'm1-puxa-$theme');
      await gesture.up();
      await _run(tester, 12);
      await saveTriageShot(tester, 'm2-soltou-$theme');
      await tester.pumpAndSettle();

      host.update((s) => s.bringToFront('score'));
      await _run(tester, 8);
      await saveTriageShot(tester, 'm3-traz-$theme');
      await tester.pumpAndSettle();

      host.update((s) => s.dismiss({'score'}, TriageDismissalKind.single));
      await _run(tester, 7);
      await saveTriageShot(tester, 'm4-resolvido-$theme');
      await tester.pumpAndSettle();
    });

    _shot('menu ($theme)', (tester) async {
      setTriageSurface(tester);
      await pumpTriageDeck(tester, items: deckOfFour(), brightness: brightness);
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      await saveTriageShot(tester, 'menu-$theme');
    });

    _shot('letra 1,3× em 320 ($theme)', (tester) async {
      setTriageSurface(tester, size: const Size(320, 640), textScale: 1.3);
      await pumpTriageDeck(
        tester,
        items: deckOfFour(),
        session: fresh.defer('clock'),
        brightness: brightness,
      );
      await saveTriageShot(tester, 'letra-$theme');
    });
  }
}
