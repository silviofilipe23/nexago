import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/data/booking_story_photo_picker.dart';
import 'package:nexago_app/features/prize_draw/presentation/prize_requirements_page.dart';
import 'package:nexago_app/features/prize_draw/presentation/prize_story_page.dart';

import '../support/prize_draw_fixtures.dart';
import '../support/prize_draw_harness.dart';

const _requirementsPage = PrizeRequirementsPage(
  tournamentId: testTournamentId,
  prizeId: 'kit',
);

final _kitDraw = drawOf([
  prizeMap(
    id: 'kit',
    name: 'Kit viseira + munhequeira',
    sponsorName: 'Loja X',
    requirements: [
      followRequirement('r1'),
      {
        'id': 'r2',
        'type': 'post_tag',
        'handle': '@apoio',
        'url': null,
        'text': 'Deixe o story no ar até retirar o brinde.',
      },
    ],
  ),
]);

void main() {
  late FakePrizeDrawService service;

  setUp(() => service = FakePrizeDrawService());

  group('requisitos (02b)', () {
    testWidgets('confirmar só libera com tudo declarado e o @', (
      tester,
    ) async {
      await pumpPrizeDrawScreen(
        tester,
        page: _requirementsPage,
        repository: FakePrizeDrawRepository(draw: _kitDraw),
        service: service,
      );
      expect(find.text('O apoiador pede 2 coisas'), findsOneWidget);
      expect(find.text('Faltam 2 requisitos'), findsOneWidget);
      expect(find.text('Abrir Instagram'), findsNWidgets(2));

      await tester.tap(find.text('Já sigo'));
      await tester.pump();
      expect(find.text('Falta 1 requisito'), findsOneWidget);

      await tester.tap(find.text('Já postei'));
      await tester.pump();
      expect(find.text('Informe seu @ no Instagram'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('prize-instagram-field')),
        'marina.costa',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar e participar'));
      await tester.pumpAndSettle();

      final call = service.joins.single;
      expect(call.prizeIds, ['kit']);
      expect(call.declared['kit'], unorderedEquals(['r1', 'r2']));
      expect(call.instagramHandle, '@marina.costa');
    });

    testWidgets('@ salvo no perfil vem preenchido', (tester) async {
      await pumpPrizeDrawScreen(
        tester,
        page: _requirementsPage,
        repository: FakePrizeDrawRepository(draw: _kitDraw, saved: 'marina'),
        service: service,
      );
      final field = tester.widget<TextField>(
        find.byKey(const Key('prize-instagram-field')),
      );
      expect(field.controller!.text, '@marina');
    });

    testWidgets('Abrir Instagram usa o abridor de link externo', (
      tester,
    ) async {
      final opened = <String>[];
      await pumpPrizeDrawScreen(
        tester,
        page: _requirementsPage,
        repository: FakePrizeDrawRepository(draw: _kitDraw),
        service: service,
        linkOpener: (url) async {
          opened.add(url);
          return true;
        },
      );
      await tester.tap(find.text('Abrir Instagram').first);
      await tester.pump();
      expect(opened, ['https://instagram.com/apoio']);
    });
  });

  group('montar o story (06b)', () {
    final wonDraw = drawOf([
      prizeMap(id: 'kit', name: 'Kit viseira', awards: [awardMap(index: 0)]),
    ]);
    final wonEntry = entryOf(
      prizeIds: ['kit'],
      wins: [
        {'prizeId': 'kit', 'awardIndex': 0, 'pickupCode': 'BR-1'},
      ],
    );
    const storyPage = PrizeStoryPage(
      tournamentId: testTournamentId,
      prizeId: 'kit',
    );

    testWidgets('permissão negada volta para o padrão com aviso', (
      tester,
    ) async {
      await pumpPrizeDrawScreen(
        tester,
        page: storyPage,
        repository: FakePrizeDrawRepository(draw: wonDraw, entry: wonEntry),
        service: service,
        extraOverrides: [
          bookingStoryPhotoPickerProvider.overrideWithValue(
            (_) async => throw PlatformException(code: 'camera_access_denied'),
          ),
        ],
      );
      await tester.tap(find.text('Com foto'));
      await tester.pump();
      await tester.tap(find.text('Tirar foto'));
      await tester.pump();

      expect(find.textContaining('Não foi possível abrir a câmera'), findsOne);
      expect(find.text('Tirar foto'), findsNothing);
      expect(find.byType(InteractiveViewer), findsNothing);
    });

    testWidgets('foto escolhida vira fundo enquadrável', (tester) async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAE'
        'hQGAhKmMIQAAAABJRU5ErkJggg==',
      );
      await pumpPrizeDrawScreen(
        tester,
        page: storyPage,
        repository: FakePrizeDrawRepository(draw: wonDraw, entry: wonEntry),
        service: service,
        extraOverrides: [
          bookingStoryPhotoPickerProvider.overrideWithValue((_) async => png),
        ],
      );
      expect(find.text('Ganhei!'), findsOneWidget);
      await tester.tap(find.text('Com foto'));
      await tester.pump();
      await tester.tap(find.text('Escolher da galeria'));
      await tester.pump();

      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(
        find.text('Arraste a foto para enquadrar · pince para aproximar'),
        findsOneWidget,
      );
      expect(find.text('Compartilhar no Instagram'), findsOneWidget);
      expect(find.text('Salvar imagem'), findsOneWidget);
    });

    testWidgets('sem prêmio valendo não monta story', (tester) async {
      await pumpPrizeDrawScreen(
        tester,
        page: storyPage,
        repository: FakePrizeDrawRepository(draw: wonDraw),
        service: service,
      );
      expect(find.text('Story indisponível'), findsOneWidget);
    });
  });
}
