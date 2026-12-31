import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;
import 'substitution_turn_page_test_support.dart';
import 'substitution_turn_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `SUBS_SHOTS=/caminho SUBS_FOTOS=/pasta flutter test <este arquivo>`
///
/// A pasta das fotos tem `bia.webp`, `mari.webp` e `torneio.webp`; sem ela,
/// ficam as iniciais e a arte do esporte.
void main() {
  final outDir = Platform.environment['SUBS_SHOTS'];
  final photos = Platform.environment['SUBS_FOTOS'];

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

  Map<String, AppUserProfile> withoutPhotos() => {
    for (final entry in turnProfiles.entries)
      entry.key: AppUserProfile(uid: entry.key, fullName: entry.value.fullName),
  };

  void shot(
    String name, {
    TournamentPartnerInvite? invite,
    bool hasInvite = true,
    MyTournamentRegistration? registration,
    bool hasRegistration = true,
    TournamentRegistrationSnapshot? snapshot,
    String? tournamentName,
    bool hasPhoto = true,
    Map<String, AppUserProfile>? profiles,
    FakeTurnServer Function()? server,
    int passedMinutes = 1080,
    Size size = turnPhone,
    EdgeInsets safeArea = turnPhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    Future<void> Function(WidgetTester tester, TurnHarness screen)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        await seed(tester, turnCoverUrl, SpotCoverThumb.cacheWidth);
        await seed(tester, biaPhotoUrl, SpotPortrait.cacheWidth);
        await seed(tester, mariPhotoUrl, SpotPortrait.cacheWidth);
      }
      final screen = await pumpTurn(
        tester,
        invite: invite,
        hasInvite: hasInvite,
        registration: registration,
        hasRegistration: hasRegistration,
        snapshot: snapshot,
        tournament: turnTournament(
          coverUrl: photos == null ? null : turnCoverUrl,
          name: tournamentName ?? 'Open de Verão Areia Viva',
        ),
        profiles:
            profiles ??
            (hasPhoto && photos != null ? turnProfiles : withoutPhotos()),
        server: server?.call(),
        now: turnSentAt.add(Duration(minutes: passedMinutes)),
        size: size,
        safeArea: safeArea,
        textScale: textScale,
        brightness: brightness,
      );
      await act?.call(tester, screen);
      final error = tester.takeException();
      await save(tester, name);
      debugDisableShadows = true;
      await tester.pumpWidget(const SizedBox());
      expect(error, isNull);
    });
  }

  final reminded = turnSentAt.add(const Duration(minutes: 960));
  final own = turnInvite(replacedUid: 'bia', replacedName: 'Bia Martins');
  MyTournamentRegistration team() => turnRegistration(
    roster: const ['bia', 'ju', 'carol', 'ana'],
    teamSize: 4,
    teamName: 'Areia Forte',
    entryFee: 240,
  );
  const small = Size(360, 640);

  shot('espera');
  shot('aceitou', invite: turnInvite(status: 'accepted'));
  shot('recusou', invite: turnInvite(status: 'declined'));
  shot('cancelar', act: (tester, _) => tapTurn(tester, turnAskCancel));
  shot('cancelada', invite: turnInvite(status: 'cancelled'));
  shot(
    'chave',
    invite: turnInvite(status: 'stale', staleReason: 'bracket_published'),
  );
  shot('encerrada', invite: turnInvite(status: 'stale'));
  shot('equipe', registration: team());
  shot(
    'equipe-aceitou',
    invite: turnInvite(status: 'accepted'),
    registration: team(),
  );
  shot(
    'equipe-seis',
    registration: turnRegistration(
      roster: const ['bia', 'ju', 'carol', 'ana', 'x', 'y'],
      teamSize: 6,
    ),
  );
  shot(
    'erro',
    server: () => FakeTurnServer(remindError: Exception('x')),
    act: (tester, _) => tapTurn(tester, turnPrimary),
  );
  shot('eusaio', invite: own);
  shot(
    'eusaio-aceitou',
    invite: turnInvite(
      status: 'accepted',
      replacedUid: 'bia',
      replacedName: 'Bia Martins',
    ),
    hasRegistration: false,
    snapshot: turnSnapshot(roster: const ['mari', 'ana']),
  );
  shot('expirou', invite: turnInvite(hasSeen: false), passedMinutes: 2881);
  shot('lembrado', invite: turnInvite(lastReminderAt: reminded));
  shot('naopaga', registration: turnRegistration(isPaid: false));
  shot(
    'parcial',
    registration: turnRegistration(isPaid: false, hasPartialPayment: true),
    snapshot: turnSnapshot(
      isPaid: false,
      paidUids: const ['ana'],
      holdExpiresAt: turnSentAt.add(const Duration(hours: 48, minutes: 30)),
    ),
  );
  shot('naoviu', invite: turnInvite(hasSeen: false), passedMinutes: 4);
  shot(
    'pouco',
    invite: turnInvite(lastReminderAt: reminded),
    passedMinutes: 2715,
  );
  shot('semfoto', hasPhoto: false);
  shot('previa', act: (tester, _) => tapTurn(tester, turnAxis));
  shot(
    'giro-meio',
    act: (tester, _) async {
      await tester.tap(find.byKey(turnAxis));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 310));
    },
  );
  shot(
    'aceite-meio',
    act: (tester, screen) async {
      screen.invites.add(turnInvite(status: 'accepted'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    },
  );
  shot(
    'enviando',
    server: () => FakeTurnServer(pending: Completer()),
    act: (tester, _) => tapTurn(tester, turnPrimary),
  );
  shot(
    'enviado',
    act: (tester, _) async {
      await tester.tap(find.byKey(turnPrimary));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
    },
  );
  for (final (name, status) in [
    ('espera', 'pending'),
    ('aceitou', 'accepted'),
    ('recusou', 'declined'),
  ]) {
    shot(
      'claro-$name',
      invite: turnInvite(status: status),
      brightness: Brightness.light,
    );
  }
  shot(
    'claro-cancelar',
    brightness: Brightness.light,
    act: (tester, _) => tapTurn(tester, turnAskCancel),
  );
  shot('pequena-espera', size: small, safeArea: EdgeInsets.zero);
  shot(
    'pequena-rolada',
    size: small,
    safeArea: EdgeInsets.zero,
    act: (tester, _) async {
      await tester.dragFrom(const Offset(90, 330), const Offset(0, -500));
      await settleSpot(tester);
    },
  );
  shot(
    'pequena-aceitou',
    invite: turnInvite(status: 'accepted'),
    size: small,
    safeArea: EdgeInsets.zero,
  );
  shot('fonte130-espera', textScale: 1.3);
  shot(
    'fonte130-aceitou',
    invite: turnInvite(status: 'accepted'),
    textScale: 1.3,
  );
  shot('tablet-espera', size: const Size(820, 1180));
  shot(
    'nomes-longos',
    invite: turnInvite(
      inviteeName: 'Maximiliana Albuquerque de Vasconcelos',
      replacedName: 'Wanderleia Nascimento dos Santos',
    ),
    registration: turnRegistration(
      roster: const ['bia', 'ju', 'carol', 'ana'],
      teamSize: 4,
      teamName: 'Amigos da Praia Brava de Florianópolis',
      tournamentName:
          'Circuito Catarinense de Vôlei de Praia 2027 · 3ª Etapa Grande '
          'Florianópolis',
      categoryName: 'Feminino Intermediário Avançado Quarteto',
    ),
    tournamentName:
        'Circuito Catarinense de Vôlei de Praia 2027 · 3ª Etapa Grande '
        'Florianópolis',
  );
  shot('naoachou', hasInvite: false);
  testWidgets('carregando', skip: outDir == null, (tester) async {
    debugDisableShadows = false;
    await pumpTurn(tester, isPending: true);
    await save(tester, 'carregando');
    debugDisableShadows = true;
  });
}
