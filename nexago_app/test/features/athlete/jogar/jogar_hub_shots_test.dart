import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/layout/nexa_shell_scaffold.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_widget_snapshot.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_hub_badges_provider.dart';

import 'jogar_hub_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `JOGAR_HUB_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['JOGAR_HUB_SHOTS'];

  setUpAll(setUpJogarHubTests);

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pump(const Duration(milliseconds: 400));
    final layer = tester.binding.rootElement!.renderObject!.debugLayer;
    final view = tester.binding.renderViews.first;
    await tester.runAsync(() async {
      final image = await (layer! as OffsetLayer).toImage(
        Offset.zero & view.size,
        pixelRatio: 1.5,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(outDir!).create(recursive: true);
      await File('$outDir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  void shot(
    String name, {
    bool firstTime = false,
    bool friendlyMatchEnabled = true,
    String sport = 'Beach Tennis',
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    double scroll = 0,
    double pull = 0,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      const insets = FakeViewPadding(top: 50, bottom: 34);
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final container = await pumpJogarHub(
        tester,
        brightness: brightness,
        friendlyMatchEnabled: friendlyMatchEnabled,
        profile: _athlete(sport),
        nextGame: firstTime ? null : _nextGame,
        favorites: firstTime ? const [] : _favorites,
        badges: JogarHubBadges(
          courts: '12 arenas',
          tournaments: '2 inscrições abertas',
          clubinho: '3 abertos',
          boraJogar: firstTime ? null : '1 pendente',
        ),
        // A casca e a escala de texto do app, para conferir folga e tamanho.
        wrap: _shell,
        builder: (_, child) => AppTextScale(child: child!),
      );
      await tester.pump();
      if (scroll != 0) {
        final controller = container
            .read(athleteShellScrollRegistryProvider)
            .controllerFor(athleteShellJogarTabIndex);
        controller.jumpTo(
          scroll > controller.position.maxScrollExtent
              ? controller.position.maxScrollExtent
              : scroll,
        );
        await tester.pump();
      }
      if (pull != 0) {
        final gesture = await tester.startGesture(size.center(Offset.zero));
        await gesture.moveBy(const Offset(0, 20));
        await gesture.moveBy(Offset(0, pull));
        await tester.pump();
      }
      await save(tester, name);
      debugDisableShadows = true;
    });
  }

  shot('escuro-topo');
  shot('escuro-meio-da-transicao', scroll: 24);
  shot('escuro-capsula-sobre-foto', scroll: 200);
  shot('escuro-rolada', scroll: 5000);
  shot('escuro-primeira-vez', firstTime: true);
  shot('escuro-primeira-vez-rolada', firstTime: true, scroll: 5000);
  shot('escuro-puxando', pull: 260);
  shot('claro-puxando', brightness: Brightness.light, pull: 260);
  shot('escuro-sem-bora-jogar', friendlyMatchEnabled: false, scroll: 180);
  shot('claro-topo', brightness: Brightness.light);
  shot('claro-capsula-sobre-foto', brightness: Brightness.light, scroll: 200);
  shot('claro-superficie-passando', brightness: Brightness.light, scroll: 440);
  shot('claro-rolada', brightness: Brightness.light, scroll: 5000);
  shot('tablet', size: const Size(834, 1194));
  shot('tablet-deitado-rolada', size: const Size(1194, 834), scroll: 5000);
  shot(
    'tablet-claro',
    size: const Size(834, 1194),
    brightness: Brightness.light,
  );
  shot('tablet-deitado', size: const Size(1194, 834));
  shot('celular-deitado', size: const Size(844, 390));
  shot('fonte-130', textScale: 1.3);
  shot('fonte-130-meio', textScale: 1.3, scroll: 330);
  shot('fonte-130-rolada', textScale: 1.3, scroll: 5000);
  shot('tela-320', size: const Size(320, 568));
  shot('tela-320-fonte-130', size: const Size(320, 568), textScale: 1.3);
  shot('tela-320-fonte-200', size: const Size(320, 568), textScale: 2);
  shot(
    'tela-320-fonte-200-rolada',
    size: const Size(320, 568),
    textScale: 2,
    scroll: 620,
  );
  shot('esporte-volei-de-praia', sport: 'Vôlei de praia');
  shot('esporte-padel', sport: 'Padel', firstTime: true);
}

Widget _shell(Widget hub) => NexaShellScaffold(
      extendBody: true,
      body: hub,
      bottomNavigationBar: NexaBottomNavBar(
        currentIndex: athleteShellJogarTabIndex,
        onTap: (_) {},
        items: const [
          NexaBottomNavItem(
            label: 'Início',
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
          ),
          NexaBottomNavItem(
            label: 'Agenda',
            icon: Icons.calendar_today_outlined,
            selectedIcon: Icons.calendar_today,
          ),
          NexaBottomNavItem(
            label: 'Jogar',
            icon: Icons.stadium_outlined,
            selectedIcon: Icons.stadium,
          ),
          NexaBottomNavItem(
            label: 'Hub',
            icon: Icons.emoji_events_outlined,
            selectedIcon: Icons.emoji_events,
          ),
          NexaBottomNavItem(
            label: 'Comunidade',
            icon: Icons.diversity_2_outlined,
            selectedIcon: Icons.diversity_2_rounded,
          ),
        ],
      ),
    );

AthleteProfile _athlete(String sport) => AthleteProfile(
      id: 'me',
      name: 'Atleta',
      sport: sport,
      level: '',
      city: 'Brasília',
    );

final _nextGame = AgendaWidgetEntry(
  id: 'b1',
  label: 'Reserva',
  title: 'Arena Beira Lago',
  detail: 'Quadra 2',
  startsAt: DateTime(2026, 12, 26, 19),
  endsAt: DateTime(2026, 12, 26, 20),
  allDay: false,
  color: Colors.blue,
);

const _favorites = [
  ArenaListItem(
    id: 'beira-lago',
    name: 'Arena Beira Lago',
    locationLabel: 'Brasília',
    pricePerHourReais: 80,
    courtTypes: ['VOLEI_PRAIA'],
  ),
  ArenaListItem(
    id: 'areia-norte',
    name: 'Areia Norte',
    locationLabel: 'Brasília',
    pricePerHourReais: 90,
    courtTypes: ['FUTEVOLEI'],
  ),
];
