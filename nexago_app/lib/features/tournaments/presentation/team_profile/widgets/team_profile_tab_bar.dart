import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/team_profile/team_public_profile_models.dart';
import 'team_profile_palette.dart';

/// O controle segmentado preso no alto da folha.
class TeamProfileTabBar extends StatelessWidget {
  const TeamProfileTabBar({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  static const double height = 44;
  static const double _inset = 3;

  final TeamProfileTab selected;
  final ValueChanged<TeamProfileTab> onSelect;

  static String labelOf(TeamProfileTab tab) => switch (tab) {
    TeamProfileTab.overview => 'Visão geral',
    TeamProfileTab.history => 'Histórico',
    TeamProfileTab.headToHead => 'Confrontos',
  };

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    final tabs = TeamProfileTab.values;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.tabBar,
      label: 'Seções da equipe',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.track,
          borderRadius: BorderRadius.circular(16),
        ),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(_inset),
                  child: AnimatedAlign(
                    alignment: Alignment(selected.index - 1, 0),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: const Cubic(0.2, 1.25, 0.35, 1),
                    child: FractionallySizedBox(
                      widthFactor: 1 / tabs.length,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.thumb,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final tab in tabs)
                    Expanded(
                      child: _Tab(
                        label: labelOf(tab),
                        selected: tab == selected,
                        palette: palette,
                        onTap: () => onSelect(tab),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final TeamProfilePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    role: SemanticsRole.tab,
    selected: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTypography.soraRegular(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: selected ? palette.ink : palette.tabInk,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
