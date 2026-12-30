import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/data/payment_service.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_payment_method.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import '../registration_spot/registration_terms_test_support.dart';
import 'wallet_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `WALLET_SHOTS=/caminho flutter test <este arquivo>`
///
/// `WALLET_COVERS=/pasta` põe `torneio.webp` de capa e `atleta.webp` na dupla.
void main() {
  final outDir = Platform.environment['WALLET_SHOTS'];
  final photos = Platform.environment['WALLET_COVERS'];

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
    String name,
    WalletScene Function(String? cover, String? photo) scene, {
    Size size = spotPhone,
    EdgeInsets safeArea = spotPhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    Future<void> Function(WidgetTester tester, WalletScene scene)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        for (final width in [SpotCoverThumb.cacheWidth, SpotLight.cacheWidth]) {
          await seed(tester, spotCoverUrl, width);
        }
        await seed(tester, walletPhotoUrl, SpotPortrait.cacheWidth);
      }
      final made = scene(
        photos == null ? null : spotCoverUrl,
        photos == null ? null : walletPhotoUrl,
      );
      await made.pump(
        tester,
        size: size,
        safeArea: safeArea,
        textScale: textScale,
        brightness: brightness,
      );
      await act?.call(tester, made);
      final error = tester.takeException();
      await save(tester, name);
      debugDisableShadows = true;
      expect(error, isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  Future<void> charge(WidgetTester tester, WalletScene _) =>
      tapWallet(tester, 'wallet-action');
  Future<void> card(WidgetTester tester, WalletScene _) async {
    await swapTo(tester, 'card');
    await tapWallet(tester, 'wallet-action');
  }

  WalletScene plain(String? cover, String? photo) =>
      WalletScene(coverUrl: cover, photoUrl: photo);
  WalletScene live(String? cover, String? photo) => WalletScene(
    coverUrl: cover,
    photoUrl: photo,
    left: const Duration(seconds: 1512),
  );
  Future<void> paid(WidgetTester tester, WalletScene scene) async {
    await charge(tester, scene);
    await scene.payMine(tester);
  }

  const small = Size(360, 640);
  const smallSafe = EdgeInsets.only(top: 24);
  const light = Brightness.light;

  shot('pagar', plain);
  shot('pix', live, act: charge);
  shot('pago', plain, act: paid);
  shot(
    'inteira',
    plain,
    act: (tester, _) => tapWallet(tester, 'wallet-amount-full'),
  );
  shot(
    'pouco',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      left: const Duration(seconds: 402),
    ),
  );
  shot(
    'descontos',
    plain,
    act: (tester, _) async {
      await tapWallet(tester, 'wallet-cashback');
      await tapWallet(tester, 'wallet-code');
      await tester.enterText(walletKey('squad-code-field'), 'praia5');
      await tester.pump();
      await tapWallet(tester, 'squad-code-apply');
    },
  );
  shot(
    'taxa',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      payments: FakeWalletPayments(feeRule: walletAthleteFeeRule),
    ),
  );
  shot(
    'sopix',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      methods: const [RegistrationPaymentMethod.pix],
    ),
  );
  shot(
    'semcpf',
    (c, p) => WalletScene(coverUrl: c, photoUrl: p, cpf: null),
    act: (tester, _) async {
      await tapWallet(tester, 'wallet-action');
      // O teclado do aparelho, que o teste não desenha.
      tester.view
        ..viewInsets = const FakeViewPadding(bottom: 291)
        ..padding = FakeViewPadding(top: spotPhoneSafe.top);
      await settleSpot(tester);
    },
  );
  shot('semprazo', (c, p) => WalletScene(coverUrl: c, photoUrl: p, left: null));
  shot(
    'biapagou',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      left: null,
      paidUids: const ['bia'],
      paidAmount: 90,
    ),
  );
  WalletScene team(String? c, String? p) => WalletScene(
    coverUrl: c,
    photoUrl: p,
    category: walletTeam,
    teamName: 'Areia Forte',
    uids: const ['mari', 'bia', 'julia', 'ana'],
  );
  shot('equipe', team);
  shot(
    'sozinha',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      uids: const ['mari'],
      isPartnerPending: true,
    ),
  );
  shot('cartao', live, act: card);
  shot('cancelar', plain, act: (tester, _) => tapWallet(tester, 'wallet-exit'));
  shot(
    'garantida',
    plain,
    act: (tester, scene) async {
      await charge(tester, scene);
      await scene.payAll(tester);
    },
  );
  shot(
    'expirou',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      left: const Duration(seconds: -1),
    ),
  );
  shot(
    'erro',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      left: const Duration(seconds: 1500),
      payments: FakeWalletPayments(error: Exception('rede')),
    ),
    act: charge,
  );
  shot('claro-pagar', plain, brightness: light);
  shot('claro-pix', live, brightness: light, act: charge);
  shot('claro-pago', plain, brightness: light, act: paid);
  shot('pequena-pagar', plain, size: small, safeArea: smallSafe);
  shot('pequena-pix', live, size: small, safeArea: smallSafe, act: charge);
  shot('fonte130-pagar', plain, textScale: 1.3);
  shot('fonte130-pix', live, textScale: 1.3, act: charge);
  shot('fonte130-pago', plain, textScale: 1.3, act: paid);
  shot('tablet-pagar', plain, size: const Size(834, 1194));
  shot('tablet-pix', live, size: const Size(834, 1194), act: charge);
  const long = TournamentCategoryOffer(
    id: 'c1',
    name: 'Dupla Mista Intermediário e Avançado Sub-23',
    entryFee: 2500,
    maxTeams: 16,
    spotsTotal: 16,
    spotsLeft: 5,
    teamSize: 2,
  );
  WalletScene longNames(String? c, String? p) => WalletScene(
    category: long,
    tournamentName:
        'Circuito Catarinense de Vôlei de Praia 2027 · 3ª Etapa Grande '
        'Florianópolis',
    venue: 'Centro de Treinamento Praia Brava',
    names: const {
      'mari': 'Mariana Albuquerque',
      'bia': 'Maximiliana Eduarda de Vasconcelos',
    },
  );
  shot('nomes-longos', longNames);
  shot('nomes-longos-pago', longNames, act: paid);
  shot(
    'nomes-longos-pequena',
    longNames,
    size: small,
    safeArea: smallSafe,
    textScale: 1.3,
  );
  shot(
    'individual',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      category: walletSolo,
      uids: const ['mari'],
    ),
  );
  FakeWalletSquad ambassador(SquadOwnPerk perk) => FakeWalletSquad(
    link: SquadCodeCheck(
      ambassadorName: null,
      code: null,
      origin: null,
      discountPct: 0,
      feePercent: null,
      ownPerk: perk,
    ),
  );
  shot(
    'embaixador-gratis',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      squad: ambassador(const SquadOwnPerk.free(available: true, remaining: 2)),
    ),
  );
  shot(
    'embaixador-usou',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      squad: ambassador(
        const SquadOwnPerk.free(available: false, remaining: 0),
      ),
    ),
  );
  const pending = RegistrationCancellationRequest(
    status: RegistrationCancellationStatus.pending,
    reason: 'Lesão no ombro',
    responseNote: '',
  );
  WalletScene asked(String? c, String? p) => WalletScene(
    coverUrl: c,
    photoUrl: p,
    left: null,
    paidUids: const ['mari'],
    paidAmount: 90,
    request: pending,
  );
  shot('cancelamento-pendente', asked);
  shot(
    'cancelamento-folha',
    asked,
    act: (tester, _) => tapWallet(tester, 'wallet-exit'),
  );
  shot(
    'equipe-folha',
    (c, _) => team(c, null),
    act: (tester, _) => tapWallet(tester, 'wallet-people'),
  );
  shot(
    'codigo-folha',
    plain,
    act: (tester, _) => tapWallet(tester, 'wallet-code'),
  );
  shot(
    'qr-grande',
    live,
    act: (tester, scene) async {
      await charge(tester, scene);
      await tapWallet(tester, 'wallet-qr');
    },
  );
  shot(
    'pix-copiado',
    live,
    act: (tester, scene) async {
      await charge(tester, scene);
      await tapWallet(tester, 'wallet-action');
    },
  );
  shot('claro-cartao', live, brightness: light, act: card);
  shot(
    'claro-descontos',
    plain,
    brightness: light,
    act: (tester, _) => tapWallet(tester, 'wallet-cashback'),
  );
  shot(
    'claro-expirou',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      left: const Duration(seconds: -1),
    ),
    brightness: light,
  );
  shot(
    'claro-garantida',
    plain,
    brightness: light,
    act: (tester, scene) async {
      await charge(tester, scene);
      await scene.payAll(tester);
    },
  );
  shot(
    'sozinha-paga',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      uids: const ['mari'],
      isPartnerPending: true,
    ),
    act: (tester, scene) async {
      await charge(tester, scene);
      await scene.payAll(tester);
    },
  );
  shot(
    'equipe-paga',
    team,
    act: (tester, scene) async {
      await charge(tester, scene);
      await scene.update(
        tester,
        scene.snap(paidUids: const ['mari'], paidAmount: 60),
      );
    },
  );
  shot(
    'venceu-aviso',
    (c, p) => WalletScene(
      coverUrl: c,
      photoUrl: p,
      payments: FakeWalletPayments(
        pix: (now, _) => ArenaBookingPixPaymentResult(
          paymentId: 'p',
          qrCode: walletPixCode,
          qrCodeBase64: '',
          expiresAt: now.add(const Duration(minutes: 1)),
          amountToPayNowReais: 90,
        ),
      ),
    ),
    act: (tester, scene) async {
      await charge(tester, scene);
      await tester.pump(const Duration(minutes: 1));
      await settleSpot(tester);
    },
  );
}
