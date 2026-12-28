import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/features/benefits_club/application/benefits_club_providers.dart';
import 'package:nexago_app/features/ladder/application/ladder_providers.dart';
import 'package:nexago_app/features/raffle/application/raffle_providers.dart';

/// Peças do Hub que ficam abaixo da dobra, na ordem em que aparecem.
///
/// CONTRATO: a casca lê [hubMosaicVisibleExtrasProvider] para montar a grade
/// e o rótulo "Mais N" da doca; quem desenha cada uma é `HubMosaicExtraTile`.
enum HubMosaicExtra {
  /// Ranking Escada do atleta: só para quem está num ranking.
  ladder,

  /// Clube de Vantagens Nexa: só com a flag ou para quem testa.
  benefitsClub,

  /// Sorteio nexaGO: só com sorteio aberto.
  raffle,

  /// Organizadores: sempre.
  organizers;

  /// `ladder` e `benefitsClub` dividem uma linha quando as duas aparecem;
  /// sozinha, a peça ocupa a largura inteira. As outras são sempre largas.
  bool get canShareRow =>
      this == HubMosaicExtra.ladder || this == HubMosaicExtra.benefitsClub;
}

/// Quais extras aparecem para a pessoa agora, em ordem. Carregando ou com
/// erro, a peça condicional fica de fora (o Hub não pula nem quebra).
final hubMosaicVisibleExtrasProvider =
    Provider.autoDispose<List<HubMosaicExtra>>((ref) {
  final inLadder = ref.watch(
    myLaddersProvider.select((mine) => mine.valueOrNull?.isNotEmpty ?? false),
  );
  final hasBenefitsClub = ref.watch(benefitsHubCardVisibleProvider);
  final hasOpenRaffle =
      ref.watch(openRafflesProvider.select((open) => open.isNotEmpty));
  return List.unmodifiable([
    if (inLadder) HubMosaicExtra.ladder,
    if (hasBenefitsClub) HubMosaicExtra.benefitsClub,
    if (hasOpenRaffle) HubMosaicExtra.raffle,
    HubMosaicExtra.organizers,
  ]);
});
