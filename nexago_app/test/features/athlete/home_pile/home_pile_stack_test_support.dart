import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_stack.dart';

import 'home_pile_test_support.dart';

/// Apoio dos testes da mecânica da pilha: fontes reais, um dono da lista de
/// mentira e capturas.

/// Pasta das capturas: `HOME_PILE_SHOTS=/caminho flutter test <arquivo>`.
/// Sem a variável, os testes de captura são pulados.
final homePileShotsDir = Platform.environment['HOME_PILE_SHOTS'];

Future<void> setUpHomePileStackTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), icons.load()]);
}

void setHomePileSurface(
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

/// A pilha do desenho aprovado, da frente para o fundo.
List<HomePileCard> pileSixCards() => [
  pileBookingCard(),
  pileTrainingCard(),
  HomePilePendingCard(
    pilePending(
      HomePendingKind.overdueCharges,
      id: 'charge',
      source: [pileCharge()],
    ),
  ),
  HomePilePendingCard(
    pilePending(
      HomePendingKind.partnerInviteReceived,
      id: 'invite',
      source: pilePartnerInvite(),
    ),
  ),
  HomePilePendingCard(
    pilePending(
      HomePendingKind.tournamentReview,
      id: 'review',
      title: 'Avalie o Circuito Verão',
    ),
  ),
  HomePileRegistrationCard(pileRegistration()),
];

/// Quem usa a pilha de verdade é a página, com o estado da sessão. Aqui a
/// lista fica num `setState`, com as mesmas regras.
class PileHost extends StatefulWidget {
  const PileHost({
    super.key,
    required this.cards,
    this.obeys = true,
    this.canDefer = true,
    this.controller,
    this.bodyBuilder,
  });

  final List<HomePileCard> cards;

  /// Falso: anota o que foi pedido e não mexe na lista.
  final bool obeys;
  final bool canDefer;
  final HomePileStackController? controller;
  final Widget Function(BuildContext, HomePileCard)? bodyBuilder;

  @override
  State<PileHost> createState() => PileHostState();
}

class PileHostState extends State<PileHost> {
  late List<HomePileCard> cards = widget.cards;
  final List<String> log = [];

  void replace(List<HomePileCard> next) => setState(() => cards = next);

  void remove(String id) => replace([
    for (final card in cards)
      if (card.id != id) card,
  ]);

  void _handle(String what, HomePileCard card, List<HomePileCard> next) {
    log.add('$what ${card.id}');
    if (widget.obeys) replace(next);
  }

  List<HomePileCard> _without(HomePileCard card) => [
    for (final other in cards)
      if (other.id != card.id) other,
  ];

  @override
  Widget build(BuildContext context) => HomePileStack(
    cards: cards,
    controller: widget.controller,
    swipeAcknowledges: (card) => card.isCommitment,
    onDefer: widget.canDefer && cards.length > 1
        ? (card) => _handle('defer', card, [..._without(card), card])
        : null,
    onAcknowledge: (card) => _handle('ack', card, _without(card)),
    onBringToFront: (card) => _handle('front', card, [card, ..._without(card)]),
    bodyBuilder: widget.bodyBuilder ?? (_, card) => PileFakeBody(card: card),
  );
}

/// Um miolo qualquer com um botão, para o arrasto disputar com o toque.
class PileFakeBody extends StatelessWidget {
  const PileFakeBody({super.key, required this.card, this.onPressed});

  final HomePileCard card;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(14),
    child: Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton(
          onPressed: onPressed ?? () {},
          child: Text('Ação ${card.label}'),
        ),
      ),
    ),
  );
}

/// Tudo que cerca a pilha na página: o topo e a prateleira por cima.
Future<PileHostState> pumpPile(
  WidgetTester tester, {
  required List<HomePileCard> cards,
  bool obeys = true,
  bool canDefer = true,
  bool still = false,
  Brightness brightness = Brightness.dark,
  HomePileStackController? controller,
  Widget Function(BuildContext, HomePileCard)? bodyBuilder,
}) async {
  await pumpPileArea(
    tester,
    PileHost(
      cards: cards,
      obeys: obeys,
      canDefer: canDefer,
      controller: controller,
      bodyBuilder: bodyBuilder,
    ),
    still: still,
    brightness: brightness,
  );
  return tester.state<PileHostState>(find.byType(PileHost));
}

/// [child] na área que a pilha tem na tela: 106 pontos do topo até 15 antes da
/// prateleira, que ocupa 246 embaixo.
Future<void> pumpPileArea(
  WidgetTester tester,
  Widget child, {
  bool still = false,
  Brightness brightness = Brightness.dark,
}) async {
  final small = tester.view.physicalSize.height < 700;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: AppTextScale(child: app!),
      ),
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              top: small ? 78 : 106,
              left: 16,
              right: 16,
              bottom: 246 + 15,
              child: child,
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 246,
              child: _FakeShelf(),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
}

class _FakeShelf extends StatelessWidget {
  const _FakeShelf();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const Key('fake-shelf'),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 24)],
    ),
  );
}

Finder pileCardFinder(String id) => find.byKey(ValueKey('home-pile-card-$id'));

/// Onde o cartão está desenhado agora (com subida, escala e deslocamento).
Rect pileRectOf(WidgetTester tester, String id) => tester.getRect(
  find.descendant(of: pileCardFinder(id), matching: find.byType(ClipRRect)),
);

Future<void> savePileShot(WidgetTester tester, String name) async {
  final dir = homePileShotsDir;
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
