import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_logic.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_deck_section.dart';

import 'notification_triage_test_support.dart';

/// Apoio dos testes do baralho: fontes reais, um dono da sessão de mentira e
/// capturas (`TRIAGE_SHOTS=/pasta flutter test --no-pub <arquivo>`).

final triageShotsDir = Platform.environment['TRIAGE_SHOTS'];

Future<void> setUpTriageDeckTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Medium', 'Bold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  await Future.wait([
    sora.load(),
    icons.load(),
    mono.load(),
    _loadSystemFont(),
  ]);
}

/// A fonte do sistema no Android: o Roboto que vem com o SDK.
Future<void> _loadSystemFont() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final file = File(
      '$root/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
    );
    if (!file.existsSync()) return;
    loader.addFont(
      file.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  }
  await loader.load();
}

void setTriageSurface(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

// ── Cartões da cena "cheio" do protótipo ──────────────────────────────────

AthleteInboxNotification deckClock() => triageNotification(
  'clock',
  type: 'arena_booking_1h_reminder',
  title: 'Seu jogo está chegando! Confirme sua presença',
  body: 'Seu jogo começa em 1 hora\nArena Balada · Quadra 2\n19:00 - 20:00',
  ago: const Duration(minutes: 10),
  data: const {'date': '2027-01-16', 'startTime': '19:00'},
);

AthleteInboxNotification deckMatch() => triageNotification(
  'match',
  type: 'match_reminder',
  title: 'Sua partida é a próxima',
  body: 'Quadra 3, contra Bruno/Tito. Previsão 11:35.',
);

AthleteInboxNotification deckInvite() => triageNotification(
  'invite',
  type: 'tournament_partner_invite',
  title: 'Rafa Lima quer jogar com você',
  body:
      'Aceite o convite para competir na categoria Masculino B da Copa Verão '
      'de Vôlei de Praia.',
  ago: const Duration(minutes: 25),
  data: const {'inviteId': 'invite-1'},
);

AthleteInboxNotification deckPayment() => triageNotification(
  'payment',
  type: 'tournament_payment_reminder',
  title: 'Pagamento pendente',
  body: 'Sua inscrição no Open de Beach Tennis vence amanhã. R\$ 90,00.',
  ago: const Duration(hours: 2),
  data: const {'tournamentId': 'open', 'registrationId': 'r1'},
);

AthleteInboxNotification deckScore() => triageNotification(
  'score',
  type: 'pelada_score_suggested',
  title: 'Confere o placar?',
  body: 'Duda lançou 21 a 18 no jogo de quinta na Arena Balada.',
  ago: const Duration(hours: 30),
  data: const {'bookingId': 'b1', 'url': '/my-bookings'},
);

AthleteInboxNotification deckReview() => triageNotification(
  'review',
  type: 'tournament_spot_pass_granted',
  title: 'Sua vaga está liberada',
  body: 'O organizador da Copa Verão guardou uma vaga para você.',
  ago: const Duration(hours: 40),
  data: const {'tournamentId': 'copa', 'categoryId': 'c1'},
);

List<AthleteInboxNotification> deckOfFour() => [
  deckClock(),
  deckInvite(),
  deckPayment(),
  deckScore(),
];

/// Quem usa a seção de verdade é a página. Aqui a sessão fica num `setState`
/// e cada pedido vai para [log].
class TriageDeckHost extends StatefulWidget {
  const TriageDeckHost({
    super.key,
    required this.items,
    this.session = const NotificationTriageSession(),
  });

  final List<AthleteInboxNotification> items;
  final NotificationTriageSession session;

  @override
  State<TriageDeckHost> createState() => TriageDeckHostState();
}

class TriageDeckHostState extends State<TriageDeckHost> {
  late List<AthleteInboxNotification> items = widget.items;
  late NotificationTriageSession session = widget.session;
  final List<String> log = [];

  NotificationTriage get triage =>
      buildNotificationTriage(items: items, now: triageNow, session: session);

  void replaceItems(List<AthleteInboxNotification> next) =>
      setState(() => items = next);

  void update(
    NotificationTriageSession Function(NotificationTriageSession) change,
  ) => setState(() => session = change(session));

  @override
  Widget build(BuildContext context) => TriageDeckSection(
    triage: triage,
    onPrimary: (item) => log.add('primary ${item.id}'),
    onSecondary: (item) => log.add('secondary ${item.id}'),
    onDefer: (id) {
      log.add('defer $id');
      update((s) => s.defer(id));
    },
    onBringToFront: (id) {
      log.add('front $id');
      update((s) => s.bringToFront(id));
    },
    onOpen: (item) => log.add('open ${item.id}'),
    onMarkRead: (id) => log.add('read $id'),
    onDismiss: (id) => log.add('dismiss $id'),
  );
}

/// A seção no alto de uma página que rola, com Novidades de mentira embaixo.
Future<TriageDeckHostState> pumpTriageDeck(
  WidgetTester tester, {
  required List<AthleteInboxNotification> items,
  NotificationTriageSession session = const NotificationTriageSession(),
  bool still = false,
  Brightness brightness = Brightness.dark,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: AppTextScale(child: app!),
      ),
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.only(top: 107),
          children: [
            TriageDeckHost(items: items, session: session),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 26, 20, 0),
              child: Text('Novidades', key: Key('fake-news')),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
  return tester.state<TriageDeckHostState>(find.byType(TriageDeckHost));
}

Finder deckCardFinder(String id) => find.byKey(ValueKey('triage-card-$id'));

/// Onde o cartão está desenhado agora (com subida, escala e deslocamento).
Rect deckRectOf(WidgetTester tester, String id) => tester.getRect(
  find
      .descendant(of: deckCardFinder(id), matching: find.byType(ClipRRect))
      .first,
);

Future<void> saveTriageShot(WidgetTester tester, String name) async {
  final dir = triageShotsDir;
  if (dir == null) return;
  final layer = tester.binding.rootElement?.renderObject?.debugLayer;
  final view = tester.binding.renderViews.first;
  if (layer is! OffsetLayer) return;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(dir).create(recursive: true);
    if (bytes != null) {
      await File('$dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    }
    image.dispose();
  });
}
