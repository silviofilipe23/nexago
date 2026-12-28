import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/features/benefits_club/domain/benefit_event.dart';
import 'package:nexago_app/features/benefits_club/domain/partner.dart';
import 'package:nexago_app/features/benefits_club/presentation/widgets/partner_visuals.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_benefits.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_ladder.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_raffle.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

import '../../benefits_club/support/benefits_club_fakes.dart';
import 'hub_mosaic_extra_test_support.dart';

HubMosaicExtraTile _tile(HubMosaicExtra extra, {bool wide = true}) =>
    HubMosaicExtraTile(extra: extra, wide: wide);

void main() {
  final escada = myLadder('l1', 'Escada Arena CFC', position: 4);
  final kit = openRaffle('r1', 'Kit de verão nexaGO');

  group('Escada', () {
    testWidgets('um ranking: posição grande, resumo e toque no detalhe',
        (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.ladder, wide: false),
        overrides: hubPeopleOverrides(ladders: [escada]),
      );

      expect(find.text('4º'), findsOneWidget);
      expect(find.text('Rodada 3 · você é o 4º'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Escada Arena CFC. Rodada 3 · você é o 4º'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(HubMosaicExtraLadder.tileKey));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('ROTA:${AppRouteNames.ladderDetail}'),
        findsOneWidget,
      );
      expect(find.textContaining('l1'), findsOneWidget);
    });

    testWidgets('vários rankings: a contagem, sem posição, e a lista',
        (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.ladder),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(
          ladders: [escada, myLadder('l2', 'Escada Sul', position: 2)],
        ),
      );

      expect(find.text('Ranking Escada'), findsOneWidget);
      expect(find.text('Você está em 2 rankings'), findsOneWidget);
      expect(find.text('4º'), findsNothing);
      await tester.tap(find.byKey(HubMosaicExtraLadder.tileKey));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:${AppRouteNames.ladders}'), findsOneWidget);
    });

    testWidgets('sem posição ainda, não inventa número', (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.ladder),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(ladders: [myLadder('l1', 'Escada')]),
      );

      expect(find.textContaining('º'), findsNothing);
    });

    testWidgets('o atalho leva a posição e abre aquele ranking',
        (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.ladder),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(
          ladders: [escada, myLadder('l2', 'Escada Sul', position: 2)],
        ),
      );
      await openShortcuts(tester, 'Ranking Escada');

      expect(find.text('2º'), findsOneWidget);
      await tester.tap(find.text('Escada Sul'));
      await tester.pumpAndSettle();
      expect(find.textContaining('l2'), findsOneWidget);
    });
  });

  group('Clube', () {
    testWidgets('com patrocinador: "Oferecido por" e o nome', (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.benefitsClub, wide: false),
        overrides: hubPeopleOverrides(sponsor: sponsorPartner),
      );

      expect(find.text('Oferecido por'), findsOneWidget);
      expect(find.text('Areia Sports'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Clube de Vantagens Nexa, novo, oferecido por Areia Sports. '
          'Descontos dos parceiros NexaGO',
        ),
        findsOneWidget,
      );
    });

    for (final width in [173.0, 158.0]) {
      testWidgets('meia largura de ${width.toInt()} pt: nome inteiro',
          (tester) async {
        await pumpHubTile(
          tester,
          _tile(HubMosaicExtra.benefitsClub, wide: false),
          width: width,
          overrides: hubPeopleOverrides(sponsor: sponsorPartner),
        );

        for (final line in ['Clube de', 'Vantagens Nexa']) {
          final paragraph =
              tester.renderObject<RenderParagraph>(find.text(line));
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(
            paragraph.size.width,
            greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(99) - 0.5),
          );
          // O que aparece na tela, já encolhido, termina antes do "⋯".
          expect(
            tester.getRect(find.text(line)).right,
            lessThanOrEqualTo(
              tester.getRect(find.byType(HubMosaicExtraTile)).right - 34,
            ),
          );
        }
      });
    }

    for (final wide in [true, false]) {
      testWidgets(
          '${wide ? 'larga' : 'estreita'}: logo do patrocinador e nome na cor '
          'da marca', (tester) async {
        const partner = Partner(
          id: 'p1',
          name: 'Areia Sports',
          logoUrl: 'https://parceiro.example/logo.png',
          brandColor: '#35D07F',
        );
        await pumpHubTile(
          tester,
          _tile(HubMosaicExtra.benefitsClub, wide: wide),
          width: wide ? wideTileWidth : halfTileWidth,
          overrides: hubPeopleOverrides(sponsor: partner),
        );

        expect(tester.widget<PartnerLogo>(find.byType(PartnerLogo)).partner,
            partner);
        expect(
          tester
              .widget<CachedNetworkImage>(find.byType(CachedNetworkImage))
              .imageUrl,
          partner.logoUrl,
        );
        // Enquanto a imagem não chega, as iniciais.
        expect(find.text('AS'), findsOneWidget);
        expect(textColorOf(tester, 'Areia Sports'), const Color(0xFF35D07F));
      });
    }

    testWidgets('marca que não se lê sobre a peça vira a tinta do tema',
        (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.benefitsClub),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(
          sponsor: const Partner(
            id: 'p1',
            name: 'Areia Sports',
            brandColor: '#2A1040',
          ),
        ),
      );

      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(textColorOf(tester, 'Areia Sports'), AppColors.white);
    });

    testWidgets('sem patrocinador: a descrição de sempre', (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.benefitsClub),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(),
      );

      expect(find.text('Descontos dos parceiros NexaGO'), findsOneWidget);
      expect(find.text('Oferecido por'), findsNothing);
    });

    testWidgets('conta a visualização uma vez, mesmo remontando',
        (tester) async {
      final service = FakeBenefitsClubService();
      final overrides = hubPeopleOverrides(benefitsService: service);
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await pumpHubTile(
        tester,
        ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, value, _) => value
              ? _tile(HubMosaicExtra.benefitsClub)
              : const SizedBox.shrink(),
        ),
        overrides: overrides,
      );
      shown.value = false;
      await tester.pump();
      shown.value = true;
      await tester.pump();
      await tester.pump();

      expect(service.of(BenefitEventType.hubCardView), hasLength(1));
    });

    testWidgets('o toque leva a origem do card; o atalho, os benefícios',
        (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.benefitsClub),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(),
      );
      await tester.tap(find.byKey(HubMosaicExtraBenefits.tileKey));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(BenefitSource.queryParam),
        findsOneWidget,
      );
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await tester.pumpAndSettle();

      await tapShortcut(
        tester,
        tile: 'Clube de Vantagens Nexa',
        label: 'Meus benefícios',
      );
      expect(
        find.textContaining('ROTA:${AppRouteNames.benefitsMine}'),
        findsOneWidget,
      );
    });
  });

  group('Sorteio', () {
    testWidgets('um aberto: o título e quem concorre', (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.raffle),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(raffles: [kit]),
      );

      expect(find.text('Kit de verão nexaGO'), findsOneWidget);
      expect(find.text('todo mundo concorre, sem inscrição'), findsOneWidget);
      await tester.tap(find.byKey(HubMosaicExtraRaffle.tileKey));
      await tester.pumpAndSettle();
      expect(find.textContaining('r1'), findsOneWidget);
    });

    testWidgets('com inscrição, só o título: não promete regra',
        (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.raffle),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(
          raffles: [openRaffle('r1', 'Camisa', mode: 'signup')],
        ),
      );

      expect(
        find.bySemanticsLabel('Sorteio nexaGO. Camisa'),
        findsOneWidget,
      );
    });

    testWidgets('vários: quantos são, e o toque abre a lista', (tester) async {
      await pumpHubTile(
        tester,
        _tile(HubMosaicExtra.raffle),
        width: wideTileWidth,
        overrides: hubPeopleOverrides(raffles: [kit, openRaffle('r2', 'Bola')]),
      );

      expect(
        find.bySemanticsLabel(
          'Sorteio nexaGO. 2 sorteios abertos, para atletas',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(HubMosaicExtraRaffle.tileKey));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:${AppRouteNames.raffles}'), findsOneWidget);
    });
  });

  testWidgets('Organizadores: sem menu, e o toque abre a lista',
      (tester) async {
    await pumpHubTile(
      tester,
      _tile(HubMosaicExtra.organizers),
      width: wideTileWidth,
      overrides: hubPeopleOverrides(),
    );

    expect(find.bySemanticsLabel('Atalhos de Organizadores'), findsNothing);
    await tester.tap(find.text('Organizadores'));
    await tester.pumpAndSettle();
    expect(
      find.text('ROTA:${AppRouteNames.organizersDirectory}'),
      findsOneWidget,
    );
  });

  List<Override> everything() => hubPeopleOverrides(
        ladders: [escada],
        raffles: [kit],
        benefitsVisible: true,
        sponsor: sponsorPartner,
      );

  const heights = {
    HubMosaicExtra.ladder: HubMosaicMetrics.extraTileHeight,
    HubMosaicExtra.benefitsClub: HubMosaicMetrics.extraTileHeight,
    HubMosaicExtra.raffle: HubMosaicMetrics.raffleTileHeight,
    HubMosaicExtra.organizers: HubMosaicMetrics.organizersTileHeight,
  };
  for (final MapEntry(key: extra, value: height) in heights.entries) {
    for (final wide in [if (extra.canShareRow) false, true]) {
      testWidgets(
          '${extra.name} ${wide ? 'larga' : 'estreita'}: altura fixa e 1,3x '
          'sem estouro', (tester) async {
        await pumpHubTile(
          tester,
          _tile(extra, wide: wide),
          width: wide ? wideTileWidth : halfTileWidth,
          overrides: everything(),
          textScale: 1.3,
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(HubMosaicExtraTile)).height,
          height,
        );
      });
    }
  }

  testWidgets('tema claro: textos do Clube e do Sorteio têm contraste',
      (tester) async {
    await pumpHubTile(
      tester,
      _tile(HubMosaicExtra.benefitsClub),
      overrides: everything(),
      brightness: Brightness.light,
    );
    final palette =
        HubMosaicPalette.of(tester.element(find.byType(HubMosaicExtraTile)));
    final club = HubMosaicExtraFills.benefitsClub(palette).colors.last;

    expect(
      contrastOf(textColorOf(tester, 'Areia Sports'), club),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrastOf(textColorOf(tester, 'Oferecido por'), club),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrastOf(
        HubMosaicExtraFills.onRaffleMuted,
        HubMosaicExtraFills.raffle,
      ),
      greaterThanOrEqualTo(4.5),
    );
  });
}
