import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import '../partner_invite_seat/partner_invite_test_support.dart'
    show inviteTournament;
import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;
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
    TournamentPartnerInvite? invite,
    List<MyTournamentRegistration>? registrations,
    Size size = const Size(390, 844),
    EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        await seed(tester, coverUrl, SpotCoverThumb.cacheWidth);
        await seed(tester, photoUrl, SpotPortrait.cacheWidth);
      }
      await pumpSwapFollow(
        tester,
        invites: Stream.value(invite ?? _seen()),
        registrations: Stream.value(registrations ?? [swapRegistration()]),
        tournament: inviteTournament(
          coverUrl: photos == null ? null : coverUrl,
        ),
        photos: photos == null ? const {} : {'bia': photoUrl},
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

  Future<void> ask(WidgetTester tester) => tapSwap(tester, 'Cancelar troca');
  Future<void> scroll(WidgetTester tester) async {
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -600),
    );
    await settleSpot(tester);
  }

  final declined = swapInvite(status: 'declined');
  final expired = swapInvite(left: const Duration(hours: -1));
  final accepted = swapInvite(status: 'accepted');
  final low = swapInvite(
    left: const Duration(hours: 5),
    viewedAt: swapNow.subtract(const Duration(hours: 20)),
  );
  final now = [
    swapRegistration(uids: const ['bia', 'carol']),
  ];
  const small = Size(360, 640);
  const tablet = Size(820, 1180);

  shot('enviado');
  shot('pouco', invite: low);
  shot('sem-visto', invite: swapInvite());
  shot(
    'ultimos-minutos',
    invite: swapInvite(left: const Duration(seconds: 40)),
  );
  shot(
    'lembrou',
    invite: swapInvite(
      viewedAt: swapNow.subtract(const Duration(minutes: 25)),
      lastReminderAt: swapNow,
    ),
  );
  shot('cancelar', act: ask);
  shot('recusou', invite: declined);
  shot('venceu', invite: expired);
  shot('cancelada', invite: swapInvite(status: 'cancelled'));
  shot('aceitou', invite: accepted, registrations: now);
  shot(
    'enviado-equipe',
    invite: swapInvite(isTeam: true),
    registrations: [
      swapTeam(const ['bia', 'mari', 'ju', 'lu']),
    ],
  );
  shot(
    'aceitou-equipe',
    invite: swapInvite(isTeam: true, status: 'accepted'),
    registrations: [
      swapTeam(const ['bia', 'carol', 'ju', 'lu']),
    ],
  );
  shot('eu-sai', invite: swapInvite(replacedUid: 'bia'));
  shot(
    'eu-sai-aceitou',
    invite: swapInvite(replacedUid: 'bia', status: 'accepted'),
    registrations: const [],
  );
  shot('nao-paga', registrations: [swapRegistration(isPaid: false)]);
  shot(
    'nao-paga-aceitou',
    invite: accepted,
    registrations: [
      swapRegistration(uids: const ['bia', 'carol'], isPaid: false),
    ],
  );
  shot('claro-enviado', brightness: Brightness.light);
  shot('claro-pouco', brightness: Brightness.light, invite: low);
  shot('claro-cancelar', brightness: Brightness.light, act: ask);
  shot('claro-venceu', brightness: Brightness.light, invite: expired);
  shot(
    'claro-aceitou',
    brightness: Brightness.light,
    invite: accepted,
    registrations: now,
  );
  shot('pequena-enviado', size: small, safeArea: EdgeInsets.zero);
  shot('pequena-rolada', size: small, safeArea: EdgeInsets.zero, act: scroll);
  shot('pequena-cancelar', size: small, safeArea: EdgeInsets.zero, act: ask);
  shot(
    'pequena-aceitou',
    size: small,
    safeArea: EdgeInsets.zero,
    invite: accepted,
    registrations: now,
  );
  shot('fonte130-enviado', textScale: 1.3);
  shot('fonte130-cancelar', textScale: 1.3, act: ask);
  shot('fonte130-venceu', textScale: 1.3, invite: expired);
  shot(
    'fonte130-aceitou',
    textScale: 1.3,
    invite: accepted,
    registrations: now,
  );
  shot('tablet-enviado', size: tablet);
  shot('tablet-aceitou', size: tablet, invite: accepted, registrations: now);
}

TournamentPartnerInvite _seen() =>
    swapInvite(viewedAt: swapNow.subtract(const Duration(minutes: 25)));
