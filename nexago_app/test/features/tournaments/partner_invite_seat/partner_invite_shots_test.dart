import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_photo.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;
import 'partner_invite_page_test_support.dart';
import 'partner_invite_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `INVITE_SHOTS=/caminho flutter test <este arquivo>`
///
/// `INVITE_COVERS=/pasta` põe `torneio.webp` de capa e `atleta.webp` em quem
/// convidou; sem ela, ficam a arte do esporte e as iniciais.
void main() {
  final outDir = Platform.environment['INVITE_SHOTS'];
  final photos = Platform.environment['INVITE_COVERS'];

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
    TournamentDetail Function(String? coverUrl)? tournament,
    bool hasPhoto = true,
    InviteAccess access = InviteAccess.complete,
    FakeInviteServer Function()? server,
    Size size = invitePhone,
    EdgeInsets safeArea = invitePhoneSafe,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (photos != null) {
        await seed(tester, inviteCoverUrl, SpotCoverThumb.cacheWidth);
        await seed(tester, inviterPhotoUrl, SpotPortrait.cacheWidth);
      }
      final coverUrl = photos == null ? null : inviteCoverUrl;
      await pumpInvite(
        tester,
        invite: invite ?? sampleInvite(),
        tournament:
            tournament?.call(coverUrl) ?? inviteTournament(coverUrl: coverUrl),
        inviterPhoto: hasPhoto && photos != null ? inviterPhotoUrl : null,
        access: access,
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

  Future<void> term(WidgetTester tester) => tapInvite(tester, invitePrimary);
  Future<void> join(WidgetTester tester) async {
    await term(tester);
    await tapInvite(tester, inviteTermCheck);
    await tapInvite(tester, inviteConfirm);
    await tester.tap(find.text('Confirmar e continuar'));
    await settleSpot(tester);
  }

  Future<void> ask(WidgetTester tester) => tapInvite(tester, inviteAskRefuse);
  Future<void> scroll(WidgetTester tester) async {
    await tester.drag(find.text('16–17 Jan'), const Offset(0, -500));
    await settleSpot(tester);
  }

  FakeInviteServer failing() => FakeInviteServer(acceptError: Exception('x'));
  const small = Size(360, 640);

  shot('abrir');
  shot('termo', act: term);
  shot('formada', act: join);
  shot('pouco', invite: sampleInvite(sentAt: DateTime(2026, 12, 28, 17, 57)));
  shot(
    'uniforme',
    tournament: (url) => inviteTournament(
      coverUrl: url,
      category: inviteCategory(hasUniform: true),
    ),
  );
  shot(
    'equipe',
    invite: sampleInvite(isTeamInvite: true, teamName: 'Areia Forte'),
  );
  shot(
    'substituicao',
    invite: sampleInvite(isSubstitutionInvite: true, replacedName: 'Ana Souza'),
  );
  shot('bloqueado', access: InviteAccess.missing);
  shot('semfoto', hasPhoto: false);
  shot('recusar', act: ask);
  shot(
    'recusado',
    act: (tester) async {
      await ask(tester);
      await tapInvite(tester, inviteRefuse);
    },
  );
  shot('expirou', invite: sampleInvite(sentAt: DateTime(2026, 12, 28, 15)));
  shot('erro', server: failing, act: join);
  shot('claro-abrir', brightness: Brightness.light);
  shot('claro-termo', brightness: Brightness.light, act: term);
  shot('claro-formada', brightness: Brightness.light, act: join);
  shot('claro-recusar', brightness: Brightness.light, act: ask);
  shot(
    'claro-expirou',
    brightness: Brightness.light,
    invite: sampleInvite(sentAt: DateTime(2026, 12, 28, 15)),
  );
  shot('pequena-abrir', size: small, safeArea: EdgeInsets.zero);
  shot('pequena-rolada', size: small, safeArea: EdgeInsets.zero, act: scroll);
  shot('pequena-termo', size: small, safeArea: EdgeInsets.zero, act: term);
  shot('pequena-formada', size: small, safeArea: EdgeInsets.zero, act: join);
  shot(
    'pequena-erro',
    size: small,
    safeArea: EdgeInsets.zero,
    server: failing,
    act: join,
  );
  shot('fonte130-abrir', textScale: 1.3);
  shot('fonte130-rolada', textScale: 1.3, act: scroll);
  shot('fonte130-termo', textScale: 1.3, act: term);
  shot('fonte130-formada', textScale: 1.3, act: join);
  shot('tablet-abrir', size: const Size(820, 1180));
  shot('tablet-termo', size: const Size(820, 1180), act: term);
  shot(
    'nomes-longos',
    invite: sampleInvite(
      inviterName: 'Maximiliana Albuquerque de Vasconcelos',
      isTeamInvite: true,
      teamName: 'Amigos da Praia Brava de Florianópolis',
    ),
    tournament: (url) => inviteTournament(
      coverUrl: url,
      name:
          'Circuito Catarinense de Vôlei de Praia 2027 · 3ª Etapa Grande '
          'Florianópolis',
      location: 'Centro de Treinamento Praia Brava',
      category: inviteCategory(hasUniform: true, teamSize: 4),
    ),
  );
  shot(
    'gratuita',
    tournament: (url) =>
        inviteTournament(coverUrl: url, category: inviteCategory(entryFee: 0)),
  );
  shot(
    'gratuita-formada',
    tournament: (url) =>
        inviteTournament(coverUrl: url, category: inviteCategory(entryFee: 0)),
    act: join,
  );
  shot(
    'substituicao-formada',
    invite: sampleInvite(isSubstitutionInvite: true, replacedName: 'Ana Souza'),
    act: join,
  );
  shot(
    'arrasta',
    act: (tester) async {
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(inviteDisc)),
      );
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -80));
      await settleSpot(tester);
    },
  );
  shot(
    'solte',
    act: (tester) async {
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(inviteDisc)),
      );
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -200));
      await settleSpot(tester);
    },
  );
  shot(
    'aceitando',
    server: () => FakeInviteServer(pending: Completer()),
    act: join,
  );
}
