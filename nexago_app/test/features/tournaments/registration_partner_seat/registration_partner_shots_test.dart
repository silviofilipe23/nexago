import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import '../registration_spot/registration_terms_test_support.dart';
import 'partner_seat_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `PARTNER_SHOTS=/caminho flutter test <este arquivo>`
///
/// `PARTNER_COVERS=/pasta` põe `torneio.webp` de capa; sem ela, fica a arte do
/// esporte.
void main() {
  final outDir = Platform.environment['PARTNER_SHOTS'];
  final photos = Platform.environment['PARTNER_COVERS'];

  setUpAll(loadSpotFonts);

  /// Põe a capa no cache, no lugar da que viria da rede.
  Future<void> seed(WidgetTester tester, int width) => tester.runAsync(
    () async {
      final file = File('$photos/${spotCoverUrl.split('/').last}');
      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      final image = (await codec.getNextFrame()).image;
      final key = await ResizeImage(
        const CachedNetworkImageProvider(spotCoverUrl),
        width: width,
      ).obtainKey(ImageConfiguration.empty);
      PaintingBinding.instance.imageCache.putIfAbsent(
        key,
        () =>
            OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
      );
    },
  );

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
    await tester.pump(const Duration(milliseconds: 60));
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
    String? registrationId,
    TournamentRegistrationSnapshot? snapshot,
    List<TournamentPartnerInvite> Function()? invites,
    List<AppUserProfile>? recents,
    bool isWaitingRecents = false,
    FakeSeatServer Function()? server,
    FakeSeatSearch Function()? search,
    Size size = spotPhone,
    EdgeInsets safeArea = spotPhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    bool isStill = true,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        await seed(tester, SpotLight.cacheWidth);
        await seed(tester, SpotCoverThumb.cacheWidth);
      }
      final coverUrl = photos == null ? null : spotCoverUrl;
      await pumpSeats(
        tester,
        tournament:
            tournament?.call(coverUrl) ??
            spotTournament(coverUrl: coverUrl, category: seatPair),
        registrationId: registrationId,
        snapshot: snapshot,
        invites: invites?.call() ?? const [],
        recents: recents,
        pendingRecents: isWaitingRecents ? Completer() : null,
        server: server?.call(),
        search: search?.call(),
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
      // Deixa a despedida passar.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
  }

  Future<void> search(WidgetTester tester, String text) async {
    await typeSeat(tester, text);
    await closeKeyboard(tester);
  }

  Future<void> choose(WidgetTester tester) async {
    await search(tester, 'mar');
    await tapPerson(tester, 'mari');
  }

  Future<void> invite(WidgetTester tester) async {
    await choose(tester);
    await tapInvite(tester);
  }

  Future<void> withKeyboard(WidgetTester tester, String text) async {
    openKeyboard(tester);
    await typeSeat(tester, text);
  }

  TournamentDetail formedPair(String? url) => spotTournament(
    coverUrl: url,
    category: seatPair,
    requireFormedPair: true,
  );
  TournamentDetail team(String? url) =>
      spotTournament(coverUrl: url, category: seatTeam);
  FakeSeatServer busy() => FakeSeatServer()..pending = Completer();
  FakeSeatServer failing() => FakeSeatServer()..failure = Exception('rede');
  FakeSeatServer incomplete() => FakeSeatServer()..missingSteps = ['WhatsApp'];
  FakeSeatSearch nobody() => FakeSeatSearch(const []);
  FakeSeatSearch slow() => FakeSeatSearch(const [])..pending = Completer();
  FakeSeatSearch broken() =>
      FakeSeatSearch(const [])..failure = Exception('rede');
  List<TournamentPartnerInvite> pendingJu() => [seatInvite(seatJu)];

  /// As cenas do desenho, numa tela qualquer.
  void scenes(
    String prefix, {
    Size size = spotPhone,
    EdgeInsets safeArea = spotPhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) {
    void scene(
      String name, {
      TournamentDetail Function(String? coverUrl)? tournament,
      String? registrationId,
      TournamentRegistrationSnapshot? snapshot,
      List<TournamentPartnerInvite> Function()? invites,
      List<AppUserProfile>? recents,
      FakeSeatServer Function()? server,
      FakeSeatSearch Function()? find,
      Future<void> Function(WidgetTester tester)? act,
    }) => shot(
      '$prefix$name',
      tournament: tournament,
      registrationId: registrationId,
      snapshot: snapshot,
      invites: invites,
      recents: recents,
      server: server,
      search: find,
      act: act,
      size: size,
      safeArea: safeArea,
      textScale: textScale,
      brightness: brightness,
    );

    scene('abrir');
    scene('busca', act: choose);
    scene('nada', find: nobody, act: (tester) => search(tester, 'rafa'));
    scene('teclado', act: (tester) => withKeyboard(tester, 'mar'));
    scene(
      'teclado-escolhida',
      act: (tester) async {
        await choose(tester);
        await withKeyboard(tester, 'mari');
      },
    );
    scene('enviando', server: busy, act: invite);
    scene('enviado', act: invite);
    scene('incompleto', server: incomplete, act: invite);
    scene('erro', server: failing, act: invite);
    scene('obrigatoria', tournament: formedPair);
    scene('reservada', registrationId: seatHeldId, snapshot: seatHeld);
    scene(
      'equipe',
      tournament: team,
      registrationId: seatTeamId,
      snapshot: seatRoster,
      invites: pendingJu,
    );
    scene(
      'equipe-escolhida',
      tournament: team,
      registrationId: seatTeamId,
      snapshot: seatRoster,
      invites: pendingJu,
      act: choose,
    );
    scene('sem-recentes', recents: const []);
  }

  scenes('');
  scenes('claro-', brightness: Brightness.light);
  scenes('fonte130-', textScale: 1.3);
  scenes(
    'pequena-',
    size: const Size(360, 640),
    safeArea: const EdgeInsets.only(top: 24),
  );
  scenes(
    'tablet-',
    size: const Size(834, 1194),
    safeArea: const EdgeInsets.only(top: 24, bottom: 20),
  );

  // Fora do desenho.
  shot('esperando-recentes', isWaitingRecents: true);
  shot(
    'carregando',
    search: slow,
    act: (tester) => withKeyboard(tester, 'mar'),
  );
  shot('teclado-vazio', act: (tester) => withKeyboard(tester, ''));
  shot('teclado-duas', act: (tester) => withKeyboard(tester, 'ma'));
  shot(
    'teclado-nada',
    search: nobody,
    act: (tester) => withKeyboard(tester, 'rafa'),
  );
  shot('busca-falhou', search: broken, act: (tester) => search(tester, 'mar'));
  shot(
    'reservada-escolhida',
    registrationId: seatHeldId,
    snapshot: seatHeld,
    act: (tester) => tapRecent(tester, 'carol'),
  );
  shot(
    'equipe-teclado',
    tournament: team,
    registrationId: seatTeamId,
    snapshot: seatRoster,
    invites: pendingJu,
    act: (tester) => withKeyboard(tester, 'mar'),
  );
  shot(
    'equipe-enviada',
    tournament: team,
    registrationId: seatTeamId,
    snapshot: seatRoster,
    invites: pendingJu,
    act: invite,
  );
  shot('equipe-nome', tournament: team);
  shot(
    'equipe-integrante',
    tournament: team,
    registrationId: seatTeamId,
    snapshot: const TournamentRegistrationSnapshot(
      registrationId: seatTeamId,
      isPaid: false,
      paidAmount: 0,
      teamName: 'Areia Braba',
      teamSize: 4,
      captainUid: 'carol',
      participantUids: ['carol', 'bia'],
    ),
  );
  shot(
    'equipe-completa',
    tournament: team,
    registrationId: seatTeamId,
    snapshot: const TournamentRegistrationSnapshot(
      registrationId: seatTeamId,
      isPaid: false,
      paidAmount: 0,
      teamName: 'Areia Braba',
      teamSize: 4,
      captainUid: 'bia',
      participantUids: ['bia', 'carol', 'ju', 'lua'],
    ),
  );
  shot(
    'voo',
    isStill: false,
    act: (tester) async {
      await search(tester, 'mar');
      await tester.tap(find.byKey(const ValueKey('person-malu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
    },
  );
}
