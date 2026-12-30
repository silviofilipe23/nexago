import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_wizard/registration_waiting_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import '../registration_partner_seat/partner_seat_test_support.dart'
    show seatPair;
import '../registration_spot/registration_terms_test_support.dart'
    show
        loadSpotFonts,
        longSpotTournament,
        settleSpot,
        spotAthlete,
        spotCoverUrl,
        spotPhone,
        spotPhoneSafe,
        spotTournament;

const _guestPhotoUrl = 'https://x/atleta.webp';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `WAITING_SHOTS=/caminho flutter test <este arquivo>`
///
/// `WAITING_COVERS=/pasta` põe `torneio.webp` de capa e `atleta.webp` na
/// convidada; sem ela, ficam a arte do esporte e as iniciais.
void main() {
  final outDir = Platform.environment['WAITING_SHOTS'];
  final photos = Platform.environment['WAITING_COVERS'];

  setUpAll(loadSpotFonts);

  TournamentPartnerInvite invite({
    String status = 'pending',
    Duration left = const Duration(hours: 48),
    String name = 'Mari Costa',
  }) => TournamentPartnerInvite(
    id: 'i1',
    tournamentId: 't1',
    categoryId: 'c1',
    inviterUid: 'bia',
    inviterName: 'Bia Martins',
    inviteeUid: 'mari',
    inviteeName: name,
    status: status,
    registrationId: status == 'accepted' ? 'reg' : null,
    createdAt: DateTime.now().subtract(const Duration(hours: 48) - left),
    // A folga cobre o tempo de o próprio teste rodar.
    expiresAt: DateTime.now().add(left + const Duration(seconds: 50)),
  );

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
    TournamentPartnerInvite Function()? first,

    /// O convite saiu da lista, e o documento dele diz isto.
    TournamentPartnerInvite Function()? gone,

    /// O convite seguinte na lista, como o aceite.
    TournamentPartnerInvite Function()? then,
    TournamentDetail Function(String? coverUrl)? tournament,
    bool isHeld = false,
    _FakeServer Function()? server,
    Size size = spotPhone,
    EdgeInsets safeArea = spotPhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    bool isStill = true,

    /// Quanto depois de [then], para ver a virada no meio.
    Duration? pause,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        await seed(tester, spotCoverUrl, SpotLight.cacheWidth);
        await seed(tester, spotCoverUrl, SpotCoverThumb.cacheWidth);
        await seed(tester, _guestPhotoUrl, SpotPortrait.cacheWidth);
      }
      final coverUrl = photos == null ? null : spotCoverUrl;
      final inset = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1
        ..padding = inset
        ..viewPadding = inset;
      tester.platformDispatcher
        ..textScaleFactorTestValue = textScale
        ..platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final feed = StreamController<List<TournamentPartnerInvite>>();
      final router = _router(isHeld: isHeld);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            athleteProfileProvider.overrideWith(
              (ref) => Stream.value(spotAthlete()),
            ),
            tournamentDetailProvider('t1').overrideWith(
              (ref) => Stream.value(
                tournament?.call(coverUrl) ??
                    spotTournament(coverUrl: coverUrl, category: seatPair),
              ),
            ),
            inviterTournamentPartnerInvitesProvider.overrideWith(
              (ref) => feed.stream,
            ),
            appUserPublicProfileProvider.overrideWith(
              (ref, uid) async => AppUserProfile(
                uid: uid,
                profilePhotoUrl: photos == null ? null : _guestPhotoUrl,
              ),
            ),
            tournamentPartnerInviteServiceProvider.overrideWithValue(
              server?.call() ?? _FakeServer(),
            ),
            if (gone != null)
              tournamentPartnerInviteProvider(
                'i1',
              ).overrideWith((ref) => Stream.value(gone())),
            if (isHeld)
              tournamentRegistrationSnapshotProvider(
                'held',
              ).overrideWith((ref) => Stream.value(_held)),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('pt', 'BR')],
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: isStill),
              child: AppTextScale(child: child!),
            ),
          ),
        ),
      );
      feed.add([(first ?? invite)()]);
      await settleSpot(tester);
      if (gone != null) {
        feed.add(const []);
        await settleSpot(tester);
      }
      if (then != null) {
        feed.add([then()]);
        if (pause == null) {
          await settleSpot(tester);
        } else {
          await tester.pump();
          await tester.pump();
          for (var t = 0; t < pause.inMilliseconds; t += 20) {
            await tester.pump(const Duration(milliseconds: 20));
          }
        }
      }
      await act?.call(tester);
      final error = tester.takeException();
      await save(tester, name);
      debugDisableShadows = true;
      expect(error, isNull);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      unawaited(feed.close());
    });
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await settleSpot(tester);
  }

  Future<void> ask(WidgetTester tester) =>
      tap(tester, 'waiting-ring-ask-cancel');
  Future<void> cancel(WidgetTester tester) async {
    await ask(tester);
    await tap(tester, 'waiting-ring-cancel');
  }

  Future<void> pull(WidgetTester tester) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('waiting-ring-guest'))),
    );
    await finger.moveBy(const Offset(24, 0));
    await tester.pump();
    await finger.moveBy(const Offset(46, 0));
    await settleSpot(tester);
  }

  TournamentPartnerInvite accepted() =>
      invite(status: 'accepted', left: const Duration(minutes: 2746));
  TournamentPartnerInvite declined() => invite(status: 'declined');
  TournamentPartnerInvite almostOver() =>
      invite(left: const Duration(hours: 2, minutes: 45));

  void scenes(
    String prefix, {
    Size size = spotPhone,
    EdgeInsets safeArea = spotPhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) {
    void scene(
      String name, {
      TournamentPartnerInvite Function()? first,
      TournamentPartnerInvite Function()? gone,
      TournamentPartnerInvite Function()? then,
      TournamentDetail Function(String? coverUrl)? tournament,
      bool isHeld = false,
      _FakeServer Function()? server,
      Future<void> Function(WidgetTester tester)? act,
    }) => shot(
      '$prefix$name',
      first: first,
      gone: gone,
      then: then,
      tournament: tournament,
      isHeld: isHeld,
      server: server,
      act: act,
      size: size,
      safeArea: safeArea,
      textScale: textScale,
      brightness: brightness,
    );

    scene('espera');
    scene('aceitou', then: accepted);
    scene('recusou', gone: declined);
    scene('voltou', first: almostOver);
    scene(
      'exigida',
      tournament: (url) => spotTournament(
        coverUrl: url,
        category: seatPair,
        requireFormedPair: true,
      ),
    );
    scene('reservada', isHeld: true);
    scene('expirou', gone: () => invite(left: const Duration(minutes: -5)));
    scene('cancelar', act: ask);
    scene('reservada-cancelar', isHeld: true, act: ask);
    scene(
      'erro',
      server: () => _FakeServer(failure: Exception('rede')),
      act: cancel,
    );
    scene(
      'ocupado',
      server: () => _FakeServer(pending: Completer()),
      act: cancel,
    );
    scene('poucos-minutos', first: () => invite(left: Duration.zero));
    scene(
      'nome-comprido',
      first: () => invite(name: 'Maria Eduarda Albuquerque de Vasconcelos'),
      tournament: (_) => longSpotTournament,
    );
  }

  scenes('');
  scenes('claro-', brightness: Brightness.light);
  scenes('pequena-', size: const Size(360, 640), safeArea: EdgeInsets.zero);
  scenes('fonte130-', textScale: 1.3);
  scenes('tablet-', size: const Size(820, 1180));

  shot('arrasta', act: pull);
  shot(
    'pequena-rolada',
    isHeld: true,
    size: const Size(360, 640),
    safeArea: EdgeInsets.zero,
    act: (tester) async {
      await tester.drag(
        find.text('Dupla Feminina Intermediário'),
        const Offset(0, -400),
      );
      await settleSpot(tester);
    },
  );
  for (final at in [160, 420, 640]) {
    shot(
      'virada-$at',
      then: accepted,
      isStill: false,
      pause: Duration(milliseconds: at),
    );
  }
}

const _held = TournamentRegistrationSnapshot(
  registrationId: 'held',
  isPaid: false,
  paidAmount: 0,
  partnerPending: true,
  player1Id: 'bia',
  participantUids: ['bia'],
);

GoRouter _router({required bool isHeld}) {
  GoRoute stub(String path, String name) =>
      GoRoute(path: path, name: name, builder: (_, _) => const Scaffold());
  return GoRouter(
    initialLocation: '/espera',
    routes: [
      GoRoute(
        path: '/espera',
        builder: (_, _) => RegistrationWaitingPage(
          tournamentId: 't1',
          categoryId: 'c1',
          registrationId: isHeld ? 'held' : null,
          lgpdAccepted: true,
        ),
      ),
      stub('/porteiro/:tournamentId', AppRouteNames.tournamentRegistration),
      stub(
        '/parceiro/:tournamentId',
        AppRouteNames.tournamentRegistrationPartner,
      ),
      stub(
        '/pagamento/:tournamentId',
        AppRouteNames.tournamentRegistrationPayment,
      ),
      stub('/torneio/:tournamentId', AppRouteNames.tournamentDetail),
    ],
  );
}

class _FakeServer implements TournamentPartnerInviteService {
  _FakeServer({this.failure, this.pending});

  final Object? failure;
  final Completer<void>? pending;

  @override
  Future<void> cancelInvite(String inviteId, {bool asDecline = false}) async {
    if (failure case final failure?) throw failure;
    await pending?.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
