import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import 'registration_terms_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `CONDITIONS_SHOTS=/caminho flutter test <este arquivo>`
///
/// `CONDITIONS_COVERS=/pasta` põe `torneio.webp` de capa e `atleta.webp` de
/// foto de perfil; sem ela, fica a arte do esporte.
void main() {
  final outDir = Platform.environment['CONDITIONS_SHOTS'];
  final photos = Platform.environment['CONDITIONS_COVERS'];

  setUpAll(loadSpotFonts);

  /// Põe a foto no cache, no lugar da que viria da rede.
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
    await settleSpot(tester);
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
    TournamentDetail Function(String? coverUrl)? tournament,
    AthleteProfile? Function()? athlete,
    TournamentPartnerInvite? invite,
    FakeSpotServer Function()? server,
    Size size = spotPhone,
    EdgeInsets safeArea = spotPhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        await seed(tester, spotCoverUrl, SpotLight.cacheWidth);
        await seed(tester, spotCoverUrl, SpotCoverThumb.cacheWidth);
        await seed(tester, spotAvatarUrl, SpotPortrait.cacheWidth);
      }
      final coverUrl = photos == null ? null : spotCoverUrl;
      await pumpSpot(
        tester,
        tournament:
            tournament?.call(coverUrl) ?? spotTournament(coverUrl: coverUrl),
        athlete: athlete == null ? spotAthlete() : athlete(),
        invite: invite,
        server: server?.call(),
        size: size,
        safeArea: safeArea,
        textScale: textScale,
        brightness: brightness,
      );
      await act?.call(tester);
      final error = tester.takeException();
      await save(tester, name);
      debugDisableShadows = true;
      expect(error, isNull);
    });
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await settleSpot(tester);
  }

  TournamentDetail formedPair(String? url) =>
      spotTournament(coverUrl: url, requireFormedPair: true);
  TournamentDetail solo(String? url) =>
      spotTournament(coverUrl: url, category: soloCategory);
  TournamentDetail team(String? url) =>
      spotTournament(coverUrl: url, category: teamCategory);
  FakeSpotServer busy() => FakeSpotServer()..pending = Completer<String>();
  FakeSpotServer failing() => FakeSpotServer()..failure = Exception('rede');

  // As cenas do desenho.
  shot('1-dupla');
  shot('2-convite', invite: SpotInvite());
  shot('3-individual', tournament: solo);
  shot('4-obrigatoria', tournament: formedPair);
  shot('5-equipe', tournament: team);
  shot(
    '6-reservando',
    server: busy,
    act: (tester) => tapKey(tester, 'spot-hold-action'),
  );
  shot(
    '7-erro',
    server: failing,
    act: (tester) => tapKey(tester, 'spot-hold-action'),
  );
  shot('8-longo', tournament: (_) => longSpotTournament);

  // Tema claro.
  const light = Brightness.light;
  shot('claro-1-dupla', brightness: light);
  shot('claro-2-convite', brightness: light, invite: SpotInvite());
  shot('claro-3-individual', brightness: light, tournament: solo);
  shot('claro-5-equipe', brightness: light, tournament: team);
  shot(
    'claro-7-erro',
    brightness: light,
    server: failing,
    act: (tester) => tapKey(tester, 'spot-hold-action'),
  );
  shot(
    'claro-8-longo',
    brightness: light,
    tournament: (_) => longSpotTournament,
  );

  // Telas e fontes fora do comum.
  const small = Size(320, 568);
  const smallSafe = EdgeInsets.only(top: 20);
  shot('tela-320', size: small, safeArea: smallSafe);
  shot('tela-320-equipe', size: small, safeArea: smallSafe, tournament: team);
  shot('tela-375x667', size: const Size(375, 667), safeArea: smallSafe);
  shot('fonte-130', textScale: 1.3);
  shot('fonte-130-equipe', textScale: 1.3, tournament: team);
  shot('fonte-130-convite', textScale: 1.3, invite: SpotInvite());
  shot(
    'tablet',
    size: const Size(834, 1194),
    safeArea: const EdgeInsets.only(top: 24, bottom: 20),
  );

  // Fora do desenho.
  shot('sem-perfil', athlete: () => null);
  shot('com-foto', athlete: () => spotAthlete(avatarUrl: spotAvatarUrl));
  shot(
    'com-foto-convite',
    athlete: () => spotAthlete(avatarUrl: spotAvatarUrl),
    invite: SpotInvite(),
  );
  shot('sem-capa', tournament: (_) => spotTournament());
  shot('sem-capa-nem-arte', tournament: (_) => spotTournament(sport: 'xadrez'));
  shot(
    'convite-equipe',
    tournament: team,
    invite: SpotInvite(isTeamInvite: true),
  );
  shot('tudo-por-voce', act: (tester) => tapKey(tester, 'spot-whole-toggle'));
  shot(
    'guardando-dedo',
    act: (tester) async {
      await tester.startGesture(
        tester.getCenter(find.byKey(const Key('spot-hold-action'))),
      );
      await settleSpot(tester);
    },
  );
  shot(
    'individual-reservando',
    tournament: solo,
    server: busy,
    act: (tester) => tapKey(tester, 'spot-main-action'),
  );
  shot(
    'individual-erro',
    tournament: solo,
    server: failing,
    act: (tester) => tapKey(tester, 'spot-main-action'),
  );
}
