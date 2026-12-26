import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_bracket_rounds.dart';
import '../../../domain/tournament_bracket_tracks.dart';
import 'bracket_rounds_rail.dart';

/// Troca entre a chave principal e a repescagem da dupla eliminação.
///
/// Abas de texto com um traço embaixo, e não outra pílula: logo acima fica o
/// segmentado laranja da página e logo abaixo o título grande da fase; isto é
/// só o meio do caminho entre os dois.
class BracketRoundsTrackTabs extends StatelessWidget {
  const BracketRoundsTrackTabs({
    super.key,
    required this.rounds,
    required this.selected,
    required this.onSelect,
  });

  /// O conjunto da categoria, com as duas sequências.
  final BracketRounds rounds;
  final BracketTrack? selected;
  final ValueChanged<BracketTrack> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final athleteMatch = rounds.athleteMatchId;
    final athleteTrack =
        athleteMatch == null ? null : rounds.trackOfMatch(athleteMatch);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.onSurface.withValues(alpha: 0.12)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        // Encolhe em vez de estourar com texto muito ampliado.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              for (final track in BracketTrack.values) ...[
                if (track != BracketTrack.values.first)
                  const SizedBox(width: 24),
                _TrackTab(
                  key: ValueKey('bracket-track-${track.name}'),
                  track: track,
                  isSelected: track == selected,
                  isLive: _isLive(track),
                  hasAthlete: track == athleteTrack,
                  onTap: () => onSelect(track),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Só as rodadas da própria chave: semifinais e decisão são das duas.
  bool _isLive(BracketTrack track) =>
      rounds.tracks[track]?.phases.any(
        (p) => p.track == track && p.status == BracketRoundsPhaseStatus.live,
      ) ??
      false;
}

class _TrackTab extends StatelessWidget {
  const _TrackTab({
    super.key,
    required this.track,
    required this.isSelected,
    required this.isLive,
    required this.hasAthlete,
    required this.onTap,
  });

  final BracketTrack track;
  final bool isSelected;
  final bool isLive;
  final bool hasAthlete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.base;
    return Semantics(
      button: true,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      label: [
        track == BracketTrack.winners ? 'Chave principal' : track.label,
        if (isLive) 'jogo ao vivo',
        if (hasAthlete) 'seu jogo está aqui',
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: duration,
          curve: AppMotion.curve,
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: colors.onSurface.withValues(alpha: isSelected ? 1 : 0),
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                track.label,
                maxLines: 1,
                softWrap: false,
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  height: 1.3,
                  // Peso fixo: mudar de peso empurraria a aba vizinha.
                  fontWeight: FontWeight.w600,
                  color: isSelected ? colors.onSurface : colors.onSurfaceMuted,
                ),
              ),
              if (hasAthlete) ...[
                const SizedBox(width: 5),
                // Uma pessoa, e não outro ponto: ao lado do vermelho, um ponto
                // laranja só se distinguiria pela cor.
                Icon(Icons.person_rounded, size: 16, color: colors.brandText),
              ],
              if (isLive) ...[
                const SizedBox(width: 4),
                BracketRoundsLiveDot(color: colors.live),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
