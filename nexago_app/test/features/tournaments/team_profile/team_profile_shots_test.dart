import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_public_profile_models.dart';

import 'team_profile_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `TEAM_PROFILE_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['TEAM_PROFILE_SHOTS'];

  setUpAll(setUpTeamProfileTests);

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto a foto da capa sai em branco: no teste ela não decodifica só.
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
        pixelRatio: 2,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(outDir!).create(recursive: true);
      await File('$outDir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  void shot(
    String name, {
    TeamPublicProfile Function()? profile,
    TeamMatchHistoryBundle Function() history = duoHistory,
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool isFollowing = false,
    bool expanded = false,
    String? tab,
    double scroll = 0,
    double drag = 0,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      useTeamProfileScreen(tester, size: size, textScale: textScale);
      final page = TeamProfileHarness(tester);
      await page.open(
        profile: (profile ?? duoProfile)(),
        history: history(),
        brightness: brightness,
        isFollowing: isFollowing,
      );
      if (tab != null) await page.tapTab(tab);
      if (expanded) await page.expand();
      if (scroll > 0) {
        page.sheet.scroll.jumpTo(
          (page.sheet.range + scroll).clamp(
            0,
            page.sheet.scroll.position.maxScrollExtent,
          ),
        );
        await page.settle();
      }
      if (drag != 0) {
        final gesture = await tester.startGesture(
          Offset(size.width / 2, size.height * 0.75),
        );
        await gesture.moveBy(Offset(0, drag.sign * 20));
        await gesture.moveBy(Offset(0, drag));
        await tester.pump();
      }
      await save(tester, name);
    });
  }

  shot('escuro-repouso');
  shot('escuro-geral', expanded: true);
  shot('escuro-geral-fim', expanded: true, scroll: 2000);
  shot('escuro-historico', tab: 'Histórico');
  shot('escuro-historico-fim', tab: 'Histórico', scroll: 2000);
  shot('escuro-confrontos', tab: 'Confrontos');
  shot('escuro-seguindo', isFollowing: true);
  shot('escuro-meio-do-gesto', drag: -170);
  shot('escuro-puxando', drag: 150);
  shot('claro-repouso', brightness: Brightness.light);
  shot('claro-geral', brightness: Brightness.light, expanded: true);
  shot('claro-historico', brightness: Brightness.light, tab: 'Histórico');
  shot('claro-confrontos', brightness: Brightness.light, tab: 'Confrontos');
  shot('dono-repouso', profile: squadProfile, history: squadHistory);
  shot(
    'dono-geral',
    profile: squadProfile,
    history: squadHistory,
    expanded: true,
  );
  shot(
    'dono-confrontos',
    profile: squadProfile,
    history: squadHistory,
    tab: 'Confrontos',
  );
  shot('tela-320-repouso', size: const Size(320, 693));
  shot('tela-320-geral', size: const Size(320, 693), expanded: true);
  shot(
    'nome-longo-repouso',
    profile: () => duoProfile(name: 'Maria Fernanda/Ana Carolina'),
  );
  shot(
    'nome-longo-expandido',
    profile: () => duoProfile(name: 'Maria Fernanda/Ana Carolina'),
    expanded: true,
  );
  shot(
    'sem-ranking-sem-jogos',
    profile: () => duoProfile(rank: null),
    history: TeamMatchHistoryBundle.new,
  );
  shot('fonte-grande', textScale: 1.6);
  shot('tablet', size: const Size(1024, 1180));
  shot(
    'tablet-claro',
    size: const Size(1024, 1180),
    brightness: Brightness.light,
  );
  shot(
    'arte-sem-recorte',
    profile: () => testTeam(
      name: 'Nina/Tati',
      rank: 1,
      points: 2310,
      athletes: [
        testAthlete('nina', 'Nina Rocha', sportCode: 'BEACH_TENNIS'),
        testAthlete('tati', 'Tati Melo', sportCode: 'BEACH_TENNIS'),
      ],
    ),
  );
  shot(
    'arte-pintada',
    profile: () => testTeam(
      name: 'Nina/Tati',
      rank: 1,
      athletes: [
        testAthlete('nina', 'Nina Rocha', sportCode: null),
        testAthlete('tati', 'Tati Melo', sportCode: null),
      ],
    ),
  );
}
