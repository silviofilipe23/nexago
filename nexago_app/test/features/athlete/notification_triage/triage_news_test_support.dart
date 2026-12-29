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
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_news_sliver.dart';

import '../../squad/squad_test_support.dart' show loadSquadFonts;
import 'notification_triage_test_support.dart';

/// `TRIAGE_SHOTS=/pasta flutter test <arquivo>` grava as fotos.
final triageShotsDir = Platform.environment['TRIAGE_SHOTS'];

const phoneSize = Size(390, 844);
const smallPhoneSize = Size(320, 640);

/// Fontes de verdade: a de teste é mais larga e acusa estouro que não existe.
Future<void> loadTriageFonts() async {
  await loadSquadFonts();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final roboto = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final file = File(
      '$root/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
    );
    if (!file.existsSync()) return;
    roboto.addFont(file.readAsBytes().then(ByteData.sublistView));
  }
  await roboto.load();
}

/// Monta [child] com o tema do app na tela pedida.
Future<void> pumpTriageWidget(
  WidgetTester tester,
  Widget child, {
  Size size = phoneSize,
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: AppTextScale(child: app ?? const SizedBox()),
      ),
      home: Scaffold(body: SafeArea(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

/// A página mínima em volta das Novidades: aplica cada gesto à sessão, como o
/// controlador, e anota o que foi chamado em [calls].
class NewsHost extends StatefulWidget {
  const NewsHost({
    super.key,
    required this.items,
    this.session = const NotificationTriageSession(),
    this.horizontalInset = 0,
    this.overlay,
  });

  final List<AthleteInboxNotification> items;
  final NotificationTriageSession session;
  final double horizontalInset;

  /// Por cima da lista, no pé (controle flutuante, aviso).
  final Widget Function(NotificationTriage triage)? overlay;

  @override
  State<NewsHost> createState() => NewsHostState();
}

class NewsHostState extends State<NewsHost> {
  late NotificationTriageSession _session = widget.session;
  late Set<String> _read = {
    for (final n in widget.items)
      if (!n.isUnread) n.id,
  };
  final List<String> calls = [];

  void apply(NotificationTriageSession Function(NotificationTriageSession) f) =>
      setState(() => _session = f(_session));

  void _markRead(Iterable<String> ids) =>
      setState(() => _read = {..._read, ...ids});

  NotificationTriage get triage => buildNotificationTriage(
    items: [
      for (final n in widget.items)
        AthleteInboxNotification(
          id: n.id,
          title: n.title,
          body: n.body,
          type: n.type,
          data: n.data,
          read: _read.contains(n.id),
          dismissed: n.dismissed,
          createdAt: n.createdAt,
        ),
    ],
    now: triageNow,
    session: _session,
    tournamentName: (_) => 'Copa Verão',
  );

  TriageNewsPile _pile(String tournamentId) => triage.news
      .whereType<TriageNewsPile>()
      .firstWhere((pile) => pile.tournamentId == tournamentId);

  @override
  Widget build(BuildContext context) {
    final current = triage;
    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            TriageNewsSliver(
              triage: current,
              horizontalInset: widget.horizontalInset,
              onOpen: (item) => calls.add('open:${item.id}'),
              onAction: (item) => calls.add('action:${item.id}'),
              onMarkRead: (id) {
                calls.add('read:$id');
                _markRead([id]);
              },
              onDismiss: (id) {
                calls.add('dismiss:$id');
                apply((s) => s.dismiss({id}, TriageDismissalKind.single));
              },
              onTogglePile: (id) {
                calls.add('toggle:$id');
                apply((s) => s.togglePile(id));
              },
              onMarkPileRead: (id) {
                calls.add('readPile:$id');
                _markRead(_pile(id).items.map((item) => item.id));
              },
              onDismissPile: (id) {
                calls.add('dismissPile:$id');
                final ids = {for (final item in _pile(id).items) item.id};
                apply((s) => s.dismiss(ids, TriageDismissalKind.pile));
              },
            ),
          ],
        ),
        if (widget.overlay case final overlay?)
          Positioned(left: 0, right: 0, bottom: 24, child: overlay(current)),
      ],
    );
  }
}

Future<NewsHostState> pumpNews(
  WidgetTester tester,
  List<AthleteInboxNotification> items, {
  NotificationTriageSession session = const NotificationTriageSession(),
  double horizontalInset = 0,
  Widget Function(NotificationTriage triage)? overlay,
  Size size = phoneSize,
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
}) async {
  await pumpTriageWidget(
    tester,
    NewsHost(
      items: items,
      session: session,
      horizontalInset: horizontalInset,
      overlay: overlay,
    ),
    size: size,
    textScale: textScale,
    brightness: brightness,
    reduceMotion: reduceMotion,
  );
  return tester.state<NewsHostState>(find.byType(NewsHost));
}

NotificationTriage triageOf(
  List<AthleteInboxNotification> items, {
  bool unreadOnly = false,
}) => buildNotificationTriage(
  items: items,
  now: triageNow,
  session: NotificationTriageSession(unreadOnly: unreadOnly),
);

/// As novidades da cena "cheio" do protótipo.
List<AthleteInboxNotification> mixedNews() => [
  triageNotification(
    'ranking',
    type: 'ranking_up',
    title: 'Você subiu no ranking',
    body: 'Agora você é o 12º no vôlei de praia em Goiânia. Subiu 3 posições.',
    ago: const Duration(hours: 4),
  ),
  triageNotification(
    'mensalidade',
    type: 'tournament_payment_reminder',
    title: 'Pagamento pendente',
    body: 'Sua inscrição no Open de Beach Tennis vence amanhã. R\$ 90,00.',
    data: const {'tournamentId': 'open', 'registrationId': 'r1'},
    ago: const Duration(hours: 5),
    read: true,
  ),
  triageNotification(
    'recado',
    type: 'tournament_communication',
    title: 'Recado do organizador',
    body: 'Circuito Cerrado: check-in abre às 07:30 no sábado. Leve documento.',
    data: const {'tournamentId': 'cerrado'},
    ago: const Duration(days: 1),
    read: true,
  ),
  triageNotification(
    'reserva',
    type: 'arena_booking_created',
    title: 'Reserva confirmada',
    body: 'Arena Balada, Quadra 2, sábado às 19:00.',
    ago: const Duration(days: 1),
    read: true,
  ),
  triageNotification(
    'conquista',
    type: 'achievement',
    title: 'Conquista desbloqueada',
    body: '10 jogos no mês. +150 XP.',
    ago: const Duration(days: 2),
    read: true,
  ),
  triageNotification(
    'horario',
    type: 'slot_vacancy_available',
    title: 'Abriu horário',
    body: 'Arena Balada, sexta às 20:00, Quadra 1.',
    data: const {'arenaId': 'balada'},
    ago: const Duration(days: 2),
    read: true,
  ),
  partnerInvite(
    'aceito',
    response: 'accepted',
    ago: const Duration(days: 3),
    read: true,
  ),
  partnerInvite(
    'recusado',
    response: 'declined',
    ago: const Duration(days: 3),
    read: true,
  ),
];

/// As da Copa Verão na cena "torneio": quatro não lidas e quatro lidas.
List<AthleteInboxNotification> tournamentPile() {
  AthleteInboxNotification news(
    String id,
    String title,
    String body,
    Duration ago, {
    bool read = false,
  }) => triageNotification(
    id,
    type: 'tournament_communication',
    title: title,
    body: body,
    data: const {'tournamentId': 'copa'},
    ago: ago,
    read: read,
  );
  return [
    news(
      'p1',
      'Recado do organizador',
      'Copa Verão: Quadra 2 parada por 15 min. Jogos seguem nas quadras 1 e 3.',
      const Duration(minutes: 18),
    ),
    news(
      'p2',
      'Chave atualizada',
      'Vocês avançaram para as quartas, Masculino B.',
      const Duration(minutes: 50),
    ),
    news(
      'p3',
      'Resultado lançado',
      'Vocês venceram Igor/Samuca por 2 a 0 (21-17, 21-19).',
      const Duration(minutes: 52),
    ),
    news(
      'p4',
      'Sorteio de brindes começou',
      'Copa Verão: acompanhe ao vivo.',
      const Duration(hours: 1),
    ),
    news(
      'p5',
      'Check-in feito',
      'Caio e Rafa, Masculino B.',
      const Duration(hours: 3),
      read: true,
    ),
    news(
      'p6',
      'Tabela publicada',
      'Copa Verão, Grupo C: vocês estreiam às 09:00 na Quadra 2.',
      const Duration(days: 1),
      read: true,
    ),
  ];
}

/// Grava a tela em `$TRIAGE_SHOTS/<name>.png`.
Future<void> saveTriageShot(WidgetTester tester, String name) async {
  final dir = triageShotsDir;
  if (dir == null) return;
  final layer = tester.binding.rootElement?.renderObject?.debugLayer;
  final view = tester.binding.renderViews.first;
  if (layer is! OffsetLayer) return;
  await tester.runAsync(() async {
    // A camada raiz já vem na escala física.
    final image = await layer.toImage(
      Offset.zero & view.size * view.flutterView.devicePixelRatio,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(dir).create(recursive: true);
    if (bytes != null) {
      await File('$dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    }
    image.dispose();
  });
}
