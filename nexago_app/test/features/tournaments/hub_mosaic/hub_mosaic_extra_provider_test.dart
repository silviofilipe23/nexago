import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';

import 'hub_mosaic_extra_test_support.dart';

List<HubMosaicExtra> _visible(List<Override> overrides) {
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  return container.read(hubMosaicVisibleExtrasProvider);
}

void main() {
  test('Organizadores sempre; o resto só com motivo', () {
    expect(_visible(hubPeopleOverrides()), [HubMosaicExtra.organizers]);
  });

  test('com tudo, a ordem é a do enum', () {
    expect(
      _visible(
        hubPeopleOverrides(
          ladders: [myLadder('l1', 'Escada', position: 1)],
          raffles: [openRaffle('r1', 'Kit')],
          benefitsVisible: true,
        ),
      ),
      HubMosaicExtra.values,
    );
  });

  test('cada peça condicional entra sozinha', () {
    expect(
      _visible(hubPeopleOverrides(benefitsVisible: true)),
      [HubMosaicExtra.benefitsClub, HubMosaicExtra.organizers],
    );
    expect(
      _visible(hubPeopleOverrides(raffles: [openRaffle('r1', 'Kit')])),
      [HubMosaicExtra.raffle, HubMosaicExtra.organizers],
    );
  });

  final pending = <String, AsyncValue<Never>>{
    'carregando': const AsyncLoading(),
    'erro': AsyncError(Exception('sem rede'), StackTrace.empty),
  };
  for (final MapEntry(key: name, value: state) in pending.entries) {
    test('escada em $name fica de fora', () {
      expect(
        _visible(hubPeopleOverrides(laddersState: state)),
        [HubMosaicExtra.organizers],
      );
    });
  }
}
