import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pendencies.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';

import '../agenda/agenda_pass_test_support.dart';
import '../agenda/agenda_pendency_test_support.dart';
import '../agenda/athlete_agenda_page_test_support.dart';
import '../arena_review_test_support.dart' show FakeReviewService;
import 'agenda_review_island_test_support.dart';

/// Só gera imagem da Agenda com a ilha de avaliação, para comparar com o
/// desenho a olho:
///
/// `AGENDA_PASS_SHOTS=/caminho flutter test <este arquivo>`
///
/// `ARENA_REVIEW_COVERS=/pasta` põe `volei_praia.webp` e `beach_tennis.webp` de
/// capa; sem ela, fica o fundo de quem não tem capa.
void main() {
  final covers = Platform.environment['ARENA_REVIEW_COVERS'];

  setUpAll(setUpAgendaPassTests);

  final now = DateTime(2026, 12, 28, 17, 20);
  const cfc = PendingArenaReview(
    bookingId: 'b1',
    arenaId: 'cfc',
    arenaName: 'Arena CFC',
    courtName: 'Quadra 2',
    dateRaw: '2026-12-27',
    startTime: '18:00',
    endTime: '19:00',
    sport: 'beachVolleyball',
  );
  const bpz = PendingArenaReview(
    bookingId: 'b2',
    arenaId: 'bpz',
    arenaName: 'Arena Beach Point Zona Sul',
    courtName: 'Quadra Central 1',
    dateRaw: '2026-12-24',
    startTime: '20:00',
    endTime: '21:30',
    sport: 'beachTennis',
  );
  String urlOf(String arenaId) =>
      'https://fotos.test/${arenaId == 'cfc' ? 'volei_praia' : 'beach_tennis'}'
      '.webp';

  final twoPendencies = <AgendaPendency>[
    agendaCharge(
      'pix',
      'Pix do Clubinho',
      25,
      kind: AthleteChargeKind.booking,
      payee: 'Arena Litoral',
      note: 'aguardando o Pix',
    ),
    const AgendaInvitePendency(inviteId: 'inv-1', inviterName: 'Marina Prado'),
  ];

  /// Põe a foto do disco no cache, no lugar da que viria da rede.
  Future<void> seedCover(WidgetTester tester, String url) => tester.runAsync(
    () async {
      final file = File('$covers/${url.split('/').last}');
      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      final image = (await codec.getNextFrame()).image;
      PaintingBinding.instance.imageCache.putIfAbsent(
        CachedNetworkImageProvider(url),
        () =>
            OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
      );
    },
  );

  void shot(
    String name, {
    PendingArenaReview review = cfc,
    bool cover = true,
    List<AgendaPendency> pendencies = const [],
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: agendaPassShotsDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      setAgendaPassSurface(tester, size: size, textScale: textScale);
      final url = cover && covers != null ? urlOf(review.arenaId) : null;
      if (url != null) await seedCover(tester, url);
      await pumpAgendaPage(
        tester,
        inShell: true,
        brightness: brightness,
        now: now,
        unread: 2,
        pendencies: pendencies,
        review: review,
        items: [
          agendaPassRental('r1', DateTime(2026, 12, 28, 19), now: now),
          agendaPassClub('c1', DateTime(2026, 12, 30, 18, 30)),
          agendaPassClass('a1', DateTime(2026, 12, 31, 7)),
        ],
        overrides: [
          arenaReviewCoverProvider.overrideWith((ref, id) async => url),
          arenaReviewServiceProvider.overrideWithValue(FakeReviewService()),
        ],
      );
      await settleIsland(tester);
      await act?.call(tester);
      await saveAgendaPassShot(tester, name);
      // Recados com hora para sair não ficam pendurados no fim do teste.
      await tester.pump(const Duration(seconds: 7));
      debugDisableShadows = true;
    });
  }

  /// Põe o dedo na estrela [from] e leva até [to], sem soltar.
  Future<void> Function(WidgetTester) holding(int from, int to) =>
      (tester) async {
        final finger = await tester.startGesture(
          tester.getCenter(islandStar(from)),
        );
        await tester.pump();
        await finger.moveTo(
          Offset.lerp(
            tester.getCenter(islandStar(from)),
            tester.getCenter(islandStar(to)),
            0.5,
          )!,
        );
        await finger.moveTo(tester.getCenter(islandStar(to)));
        await settleIsland(tester);
        addTearDown(finger.cancel);
      };

  Future<void> dismiss(WidgetTester tester) async {
    await tester.tap(islandDismiss);
    await settleIsland(tester);
  }

  Future<void> send(WidgetTester tester) async {
    await tester.tap(islandStar(5));
    await openFromIsland(tester);
    await tester.tap(find.byKey(const ValueKey('arena-review-submit')));
    await openFromIsland(tester);
    await tester.binding.handlePopRoute();
    await openFromIsland(tester);
  }

  shot('ilha-so');
  shot('ilha-pendencias', review: bpz, pendencies: twoPendencies);
  shot('ilha-deslizando', act: holding(1, 4));
  shot('ilha-nota1', act: holding(2, 1));
  shot('ilha-nota3', act: holding(1, 3));
  shot('ilha-dispensada', act: dismiss);
  shot('ilha-dispensada-pendencias', pendencies: twoPendencies, act: dismiss);
  shot('ilha-enviada', act: send);
  shot('ilha-sem-capa', cover: false);
  shot('ilha-sem-capa-tenis', review: bpz, cover: false);
  shot('ilha-claro', brightness: Brightness.light);
  shot(
    'ilha-claro-pendencias',
    review: bpz,
    pendencies: twoPendencies,
    brightness: Brightness.light,
  );
  shot('ilha-claro-dispensada', brightness: Brightness.light, act: dismiss);
  shot('ilha-claro-enviada', brightness: Brightness.light, act: send);
  shot('ilha-360', size: const Size(360, 640), review: bpz);
  shot('ilha-320', size: const Size(320, 568), review: bpz);
  shot('ilha-320-dispensada', size: const Size(320, 568), act: dismiss);
  shot(
    'ilha-320-fonte-130',
    size: const Size(320, 568),
    textScale: 1.3,
    review: bpz,
    pendencies: twoPendencies,
  );
  shot('ilha-fonte-130', textScale: 1.3, review: bpz);
  shot('ilha-tablet', size: const Size(834, 1194), review: bpz);
  shot(
    'ilha-saindo',
    act: (tester) async {
      final finger = await tester.startGesture(
        tester.getTopLeft(islandCapsule) + const Offset(50, 40),
      );
      await finger.moveBy(const Offset(30, 0));
      await finger.moveBy(const Offset(60, 0));
      await tester.pump();
      addTearDown(finger.cancel);
    },
  );

  // A passagem da ilha para a tela de avaliar, e a volta.
  for (final (name, ms) in const [
    ('1', 40),
    ('2', 100),
    ('3', 180),
    ('4', 280),
    ('5', 460),
  ]) {
    testWidgets('passagem $name', skip: agendaPassShotsDir == null, (
      tester,
    ) async {
      debugDisableShadows = false;
      setAgendaPassSurface(tester);
      final url = covers == null ? null : urlOf('cfc');
      if (url != null) await seedCover(tester, url);
      await pumpAgendaPage(
        tester,
        inShell: true,
        now: now,
        review: cfc,
        items: [agendaPassRental('r1', DateTime(2026, 12, 28, 19), now: now)],
        overrides: [
          arenaReviewCoverProvider.overrideWith((ref, id) async => url),
        ],
      );
      await settleIsland(tester);
      await tester.tap(islandStar(5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
      await saveAgendaPassShotNow(tester, 'passagem-ida-$name');
      await openFromIsland(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms * 340 ~/ 460));
      await saveAgendaPassShotNow(tester, 'passagem-volta-$name');
      await openFromIsland(tester);
      debugDisableShadows = true;
    });
  }
}
