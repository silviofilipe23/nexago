import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_control.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_undo_bar.dart';

import 'notification_triage_test_support.dart';
import 'triage_news_test_support.dart';

/// Fotos das Novidades, do controle e do aviso, para comparar a olho com o
/// protótipo: `TRIAGE_SHOTS=/pasta flutter test <este arquivo>`.
void main() {
  final skip = triageShotsDir == null;
  setUpAll(loadTriageFonts);

  const screens = {
    '390': (size: phoneSize, text: 1.0),
    '320': (size: smallPhoneSize, text: 1.0),
    '320x130': (size: smallPhoneSize, text: 1.3),
    'tablet': (size: Size(820, 1180), text: 1.0),
  };

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: label, value: screen) in screens.entries) {
      Future<NewsHostState> pump(
        WidgetTester tester,
        List<AthleteInboxNotification> items, {
        NotificationTriageSession session = const NotificationTriageSession(),
        bool showBackToTop = false,
      }) => pumpNews(
        tester,
        items,
        session: session,
        horizontalInset: screen.size.width > 600 ? 100 : 0,
        overlay: (triage) => _floating(triage, showBackToTop: showBackToTop),
        size: screen.size,
        textScale: screen.text,
        brightness: brightness,
      );

      testWidgets('fotos ${brightness.name} $label', (tester) async {
        debugDisableShadows = false;
        Future<void> shoot(String name) async {
          await saveTriageShot(tester, '${name}_${brightness.name}_$label');
          // Desmonta: a próxima cena começa do zero.
          await tester.pumpWidget(const SizedBox());
        }

        await pump(tester, mixedNews());
        await shoot('lista');

        await pump(tester, tournamentPile());
        await shoot('pilha_recolhida');

        await pump(tester, [
          ...tournamentPile(),
          paymentReminder('conta', read: true),
        ], session: const NotificationTriageSession(openPiles: {'copa'}));
        await shoot('pilha_aberta');

        await pump(tester, mixedNews());
        await tester.drag(
          find.text('Você subiu no ranking'),
          const Offset(-110, 0),
        );
        await tester.pumpAndSettle();
        await shoot('dispensar_revelado');

        await pump(tester, mixedNews());
        await tester.longPress(find.text('Você subiu no ranking'));
        await tester.pumpAndSettle();
        await shoot('menu');

        await pump(
          tester,
          mixedNews(),
          session: const NotificationTriageSession(unreadOnly: true),
        );
        await shoot('controle_filtro');

        await pump(tester, [
          partnerInvite('convite'),
          ...mixedNews(),
        ], showBackToTop: true);
        await shoot('controle_voltar');

        await pump(tester, [partnerInvite('convite'), ...mixedNews().skip(1)]);
        await shoot('controle_ler_tudo_travado');

        await pump(
          tester,
          [
            partnerInvite('convite'),
            for (var i = 0; i < 24; i++) triageNotification('n$i'),
          ],
          session: const NotificationTriageSession(unreadOnly: true),
          showBackToTop: true,
        );
        await shoot('controle_cheio');

        await pump(tester, mixedNews().skip(1).toList());
        await shoot('controle_limpar');

        final host = await pump(tester, mixedNews());
        host.apply((s) => s.dismiss({'ranking'}, TriageDismissalKind.single));
        await tester.pumpAndSettle();
        await shoot('desfazer');
        debugDisableShadows = true;
      }, skip: skip);

      testWidgets('gestos ${brightness.name} $label', (tester) async {
        debugDisableShadows = false;
        await pump(tester, mixedNews());
        final row = find.text('Você subiu no ranking');
        for (final (name, dx) in [
          ('gesto_lida', 100.0),
          ('gesto_fora', -240.0),
        ]) {
          final gesture = await tester.startGesture(tester.getCenter(row));
          await gesture.moveBy(Offset(dx.sign * 20, 0));
          await gesture.moveBy(Offset(dx, 0));
          await tester.pump();
          await saveTriageShot(tester, '${name}_${brightness.name}_$label');
          await gesture.cancel();
          await tester.pumpAndSettle();
        }
        debugDisableShadows = true;
      }, skip: skip || label != '390');
    }
  }
}

Widget _floating(NotificationTriage triage, {required bool showBackToTop}) =>
    Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        TriageUndoBar(undo: triage.undo, onUndo: () {}),
        TriageFloatingControl(
          triage: triage,
          showBackToTop: showBackToTop,
          onToggleUnread: () {},
          onReadAll: () {},
          onClearNews: () {},
          onBackToTop: () {},
        ),
      ],
    );
