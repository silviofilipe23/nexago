import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';

const _ladder = HubMosaicExtra.ladder;
const _club = HubMosaicExtra.benefitsClub;
const _raffle = HubMosaicExtra.raffle;
const _organizers = HubMosaicExtra.organizers;

void main() {
  group('linhas dos extras', () {
    test('Escada e Clube dividem a linha; o resto é largo', () {
      expect(hubMosaicExtraRows([_ladder, _club, _raffle, _organizers]), [
        [_ladder, _club],
        [_raffle],
        [_organizers],
      ]);
    });

    test('sozinha, a peça que divide fica larga', () {
      expect(hubMosaicExtraRows([_ladder, _organizers]), [
        [_ladder],
        [_organizers],
      ]);
      expect(hubMosaicExtraRows([_club, _raffle]), [
        [_club],
        [_raffle],
      ]);
    });

    test('sem extras, sem linhas', () {
      expect(hubMosaicExtraRows(const []), isEmpty);
    });
  });

  group('densidade', () {
    HubMosaicDensity density({
      double contentTop = 100,
      double dockTop = 686,
      bool banner = false,
    }) =>
        hubMosaicDensityFor(
          contentTop: contentTop,
          dockTop: dockTop,
          showsAccessBanner: banner,
        );

    test('cheia quando as seis peças cabem', () {
      expect(density(), HubMosaicDensity.regular);
      expect(density(dockTop: 678), HubMosaicDensity.regular);
    });

    test('compacta quando a tela é baixa', () {
      expect(density(dockTop: 676), HubMosaicDensity.compact);
    });

    test('compacta sempre que o aviso de cadastro aparece', () {
      expect(density(dockTop: 2000, banner: true), HubMosaicDensity.compact);
    });
  });

  test('rótulo do "Mais N" diz o que há embaixo', () {
    expect(
      hubMosaicMoreSemanticsLabel([_organizers]),
      'Ver mais: Organizadores',
    );
    expect(
      hubMosaicMoreSemanticsLabel([_ladder, _raffle, _organizers]),
      'Ver mais 3: Ranking Escada, Sorteio nexaGO e Organizadores',
    );
  });
}
