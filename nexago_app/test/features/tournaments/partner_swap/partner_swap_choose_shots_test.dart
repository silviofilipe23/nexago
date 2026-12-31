import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import '../partner_invite_seat/partner_invite_test_support.dart'
    show inviteTournament;
import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;
import 'partner_swap_choose_test_support.dart';
import 'partner_swap_follow_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `SWAP_SHOTS=/caminho flutter test <este arquivo>`
///
/// `SWAP_COVERS=/pasta` põe `torneio.webp` de capa e `atleta.webp` em Bia;
/// sem ela, ficam a arte do esporte e as iniciais.
void main() {
  final outDir = Platform.environment['SWAP_SHOTS'];
  final photos = Platform.environment['SWAP_COVERS'];
  const coverUrl = 'https://fotos.test/torneio.webp';
  const photoUrl = 'https://fotos.test/atleta.webp';

  setUpAll(loadSpotFonts);

  /// Põe a imagem no cache, no lugar da que viria da rede.
  Future<void> seed(WidgetTester tester, String url, int width) =>
      tester.runAsync(() async {
        final file = File('$photos/${url.split('/').last}');
        final codec = await ui.instantiateImageCodec(await file.readAsBytes());
        final image = (await codec.getNextFrame()).image;
        final key = await ResizeImage(
          CachedNetworkImageProvider(url),
          width: width,
        ).obtainKey(ImageConfiguration.empty);
        PaintingBinding.instance.imageCache.putIfAbsent(
          key,
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image)),
          ),
        );
      });

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto a arte sai em branco: no teste ela não decodifica sozinha.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = (element.widget as Image).image;
        if (image is AssetImage || image is ExactAssetImage) {
          await precacheImage(image, element);
        }
      }
    });
    await tester.pump(const Duration(milliseconds: 1));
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
    MyTournamentRegistration? registration,
    List<String> recents = const ['carol', 'dani', 'lia'],
    FakeSwapSearch? search,
    FakeSwapServer? server,
    Size size = const Size(390, 844),
    EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    bool isStill = true,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        await seed(tester, coverUrl, SpotCoverThumb.cacheWidth);
        await seed(tester, photoUrl, SpotPortrait.cacheWidth);
      }
      await pumpSwapChoose(
        tester,
        registration: registration,
        recents: recents,
        search: search,
        server: server,
        tournament: inviteTournament(
          coverUrl: photos == null ? null : coverUrl,
        ),
        photos: photos == null ? const {} : {'bia': photoUrl},
        size: size,
        safeArea: safeArea,
        textScale: textScale,
        brightness: brightness,
        isStill: isStill,
      );
      await act?.call(tester);
      final error = tester.takeException();
      await save(tester, name);
      debugDisableShadows = true;
      expect(error, isNull);
    });
  }

  Future<void> choose(WidgetTester tester) => tapSwapKey(tester, 'tray-carol');
  Future<void> send(WidgetTester tester) async {
    await choose(tester);
    await tapSwapKey(tester, 'partner-swap-send');
  }

  Future<void> reason(WidgetTester tester) async {
    await choose(tester);
    await tapSwapKey(tester, 'partner-swap-reason');
    await tapSwapKey(tester, 'reason-lesao');
  }

  Future<void> bottom(WidgetTester tester) async {
    await choose(tester);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -600),
    );
    await settleSpot(tester);
  }

  FakeSwapSearch people() => FakeSwapSearch([
    for (final uid in ['carol', 'dani', 'lia', 'nina']) swapProfile(uid),
  ]);
  const team3 = ['bia', 'mari', 'ju'];
  const small = Size(360, 640);
  const none = EdgeInsets.only(top: 24);

  shot('abrir');
  shot('escolhida', act: choose);
  shot('escolhida-fim', act: bottom);
  shot('motivo', act: reason);
  shot(
    'enviando',
    server: FakeSwapServer(pending: Completer<void>()),
    act: send,
  );
  shot(
    'erro',
    server: FakeSwapServer(error: StateError('sem rede')),
    act: send,
  );
  shot('eu-saio', act: (t) => tapSwapKey(t, 'partner-swap-other-leaves'));
  shot('foco', act: (t) => tapSwapKey(t, 'partner-seat-search'));
  shot('busca', search: people(), act: (t) => searchSwap(t, 'ana'));
  shot('nada', act: (t) => searchSwap(t, 'zzz'));
  shot('sem-recente', recents: const []);
  shot('nao-paga', registration: swapRegistration(isPaid: false), act: choose);
  shot('equipe-3', registration: swapTeam(team3));
  shot('equipe-4', registration: swapTeam(const [...team3, 'lu']));
  shot(
    'equipe-6',
    registration: swapTeam(const [...team3, 'lu', 'nina', 'dani']),
  );
  shot(
    'equipe-escolhida',
    registration: swapTeam(const [...team3, 'lu']),
    act: (t) async {
      await tapSwapKey(t, 'piece-mari');
      await choose(t);
    },
  );
  shot('bloqueada', registration: swapPublished());
  shot('abrir-claro', brightness: Brightness.light);
  shot('escolhida-claro', brightness: Brightness.light, act: choose);
  shot('motivo-claro', brightness: Brightness.light, act: reason);
  shot('abrir-pequeno', size: small, safeArea: none);
  shot('escolhida-pequeno', size: small, safeArea: none, act: choose);
  shot('motivo-pequeno', size: small, safeArea: none, act: reason);
  shot('abrir-fonte', textScale: 1.3);
  shot('escolhida-fonte', textScale: 1.3, act: bottom);
  shot('escolhida-tablet', size: const Size(820, 1180), act: choose);
  shot(
    'voo',
    isStill: false,
    act: (t) async {
      await t.tap(find.byKey(const ValueKey('tray-carol')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 220));
    },
  );
}
