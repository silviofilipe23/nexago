import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';

import 'public_profile_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `PUBLIC_PROFILE_SHOTS=/saida PUBLIC_PROFILE_PHOTOS=/fotos flutter test <este arquivo>`
///
/// Em `PUBLIC_PROFILE_PHOTOS`, `avatar.jpg`, `capa.webp` e `destaque1..4.webp`.
/// Sem a pasta, saem a arte do esporte e as iniciais.
void main() {
  final outDir = Platform.environment['PUBLIC_PROFILE_SHOTS'];
  final photosDir = Platform.environment['PUBLIC_PROFILE_PHOTOS'];

  setUpAll(setUpPublicProfileTests);

  String url(String file) => 'https://fotos.test/$file';

  /// Põe a foto do disco no cache de imagens, no lugar da que viria da rede.
  Future<void> seed(WidgetTester tester, String file) async {
    final bytes = await File('$photosDir/$file').readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    PaintingBinding.instance.imageCache.putIfAbsent(
      CachedNetworkImageProvider(url(file)),
      () => OneFrameImageStreamCompleter(
        Future.value(ImageInfo(image: image)),
      ),
    );
  }

  AthleteProfile withPhotos() => photosDir == null
      ? testProfile()
      : testProfile(
          avatarUrl: url('avatar.jpg'),
          coverPhotoUrl: url('capa.webp'),
          highlights: [
            for (var i = 1; i <= 4; i++) url('destaque$i.webp'),
          ],
        );

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto a arte do esporte sai em branco: no teste ela não decodifica só.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = (element.widget as Image).image;
        if (image is AssetImage || image is ResizeImage) {
          await precacheImage(image, element);
        }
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
    AthleteProfile Function()? profile,
    String? viewerId = 'visitante',
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool isFollowing = false,
    bool professorView = false,
    bool expanded = false,
    String? tab,
    double scroll = 0,
    double? progress,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      usePublicProfileScreen(tester, size: size, textScale: textScale);
      if (photosDir != null) {
        await tester.runAsync(() async {
          for (final file in [
            'avatar.jpg',
            'capa.webp',
            for (var i = 1; i <= 4; i++) 'destaque$i.webp',
          ]) {
            await seed(tester, file);
          }
        });
      }
      final page = PublicProfileHarness(tester);
      await page.open(
        profile: (profile ?? withPhotos)(),
        viewerId: viewerId,
        brightness: brightness,
        isFollowing: isFollowing,
        professorView: professorView,
      );
      if (tab != null) await page.tapTab(tab);
      if (expanded || tab != null) {
        if (!page.sheet.isExpanded) await page.toggleSheet();
      }
      if (scroll > 0) {
        final position = page.sheet.scroll.position;
        position.jumpTo(
          (page.sheet.range + scroll).clamp(0, position.maxScrollExtent),
        );
        await page.settle();
      }
      if (progress != null) {
        // O dedo segue na tela: é o meio do gesto.
        final gesture = await tester.startGesture(
          Offset(size.width / 2, size.height * 0.85),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(Offset(0, -page.sheet.range * progress));
        await tester.pump();
      }
      await save(tester, name);
    });
  }

  shot('escuro-repouso');
  shot('escuro-seguindo', isFollowing: true);
  shot('escuro-meio-do-gesto', progress: 0.35);
  shot('escuro-geral', expanded: true);
  shot('escuro-geral-rolado', expanded: true, scroll: 330);
  shot('escuro-geral-fim', expanded: true, scroll: 3000);
  shot('escuro-partidas', tab: 'matches');
  shot('escuro-partidas-rolado', tab: 'matches', scroll: 260);
  shot('escuro-peladas', tab: 'peladas');
  shot('escuro-conquistas', tab: 'achievements');
  shot('escuro-conquistas-fim', tab: 'achievements', scroll: 3000);
  shot('escuro-seguindo-aberto', isFollowing: true, expanded: true);
  for (final (name, tab) in [
    ('geral', null),
    ('partidas', 'matches'),
    ('peladas', 'peladas'),
    ('conquistas', 'achievements'),
  ]) {
    shot(
      'claro-$name',
      brightness: Brightness.light,
      expanded: true,
      tab: tab,
    );
  }
  shot('claro-repouso', brightness: Brightness.light);
  shot(
    'claro-geral-fim',
    brightness: Brightness.light,
    expanded: true,
    scroll: 3000,
  );
  shot('dono-repouso', viewerId: testAthleteId);
  shot('professor-repouso', professorView: true);
  shot('professor-geral', professorView: true, expanded: true);
  shot('professor-torneios', professorView: true, tab: 'tournaments');
  shot('sem-fotos', profile: testProfile);
  shot(
    'nome-longo',
    profile: () => testProfile(
      name: 'Maria Fernanda de Albuquerque Cavalcanti',
      nickname: null,
    ),
  );
  shot(
    'nome-longo-aberto',
    profile: () => testProfile(
      name: 'Maria Fernanda de Albuquerque Cavalcanti',
      nickname: null,
    ),
    isFollowing: true,
    expanded: true,
  );
  shot('fonte-grande', textScale: 1.6);
  shot('fonte-grande-partidas', textScale: 1.6, tab: 'matches');
  shot('tela-320', size: const Size(320, 568));
  shot('tela-320-geral', size: const Size(320, 568), expanded: true);
  shot('tablet', size: const Size(1024, 1180));
  shot('tablet-aberto', size: const Size(1024, 1180), expanded: true);
}
