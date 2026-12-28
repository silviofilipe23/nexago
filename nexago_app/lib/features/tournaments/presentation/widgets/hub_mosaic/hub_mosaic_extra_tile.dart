import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_benefits.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_ladder.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_organizers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_raffle.dart';

/// Desenha uma peça de baixo da dobra. Quem decide se ela aparece é o
/// `hubMosaicVisibleExtrasProvider`.
///
/// [wide] diz se a peça ocupa a largura inteira (`ladder` e `benefitsClub`
/// dividem a linha quando as duas aparecem).
class HubMosaicExtraTile extends ConsumerWidget {
  const HubMosaicExtraTile({
    super.key,
    required this.extra,
    required this.wide,
  });

  final HubMosaicExtra extra;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (extra) {
        HubMosaicExtra.ladder => HubMosaicExtraLadder(wide: wide),
        HubMosaicExtra.benefitsClub => HubMosaicExtraBenefits(wide: wide),
        HubMosaicExtra.raffle => const HubMosaicExtraRaffle(),
        HubMosaicExtra.organizers => const HubMosaicExtraOrganizers(),
      };
}
