import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/ui/nexa_segmented_control.dart';
import '../../domain/ranking_list_models.dart';

/// Alterna entre ranking de equipes e de atletas.
///
/// Delega a apresentação para [NexaSegmentedControl] — mantém esta API
/// própria (mode/onChanged) porque é assim que a tela de ranking a chama. Em
/// tom neutro: o laranja da tela é do 1º lugar e do "Compartilhar".
class RankingModeSegment extends StatelessWidget {
  const RankingModeSegment({
    super.key,
    required this.mode,
    required this.onChanged,
  });

  final RankingListMode mode;
  final ValueChanged<RankingListMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return NexaSegmentedControl<RankingListMode>(
      segments: const [
        NexaSegment(value: RankingListMode.teams, label: 'Equipes'),
        NexaSegment(value: RankingListMode.athletes, label: 'Atletas'),
      ],
      selected: mode,
      tone: NexaSegmentedTone.neutral,
      onChanged: (next) {
        HapticFeedback.selectionClick();
        onChanged(next);
      },
    );
  }
}
