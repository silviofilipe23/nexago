import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import 'public_profile_palette.dart';

enum PublicProfileTab {
  overview('Visão geral'),
  matches('Partidas'),
  tournaments('Torneios'),
  peladas('Peladas'),
  achievements('Conquistas');

  const PublicProfileTab(this.label);

  final String label;

  Key get key => Key('public-profile-tab-$name');

  /// As abas que existem para este perfil, na ordem.
  ///
  /// [showPeladas]: só com pelada confirmada no ano (spec 00d).
  /// [showTournaments]: por ora só na visão do professor.
  static List<PublicProfileTab> visible({
    required bool showPeladas,
    required bool showTournaments,
  }) =>
      [
        for (final tab in values)
          if (switch (tab) {
            peladas => showPeladas,
            tournaments => showTournaments,
            _ => true,
          })
            tab,
      ];
}

/// O controle segmentado preso no alto da folha, com o polegar que desliza.
class PublicProfileTabBar extends StatelessWidget {
  const PublicProfileTabBar({
    super.key,
    required this.selected,
    required this.onChanged,
    this.showPeladas = false,
    this.showTournaments = false,
  });

  static const double height = 44;
  static const double _inset = 3;

  final PublicProfileTab selected;
  final ValueChanged<PublicProfileTab> onChanged;
  final bool showPeladas;
  final bool showTournaments;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final tabs = PublicProfileTab.visible(
      showPeladas: showPeladas,
      showTournaments: showTournaments,
    );
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.slow;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.tabBar,
      label: 'Seções do perfil',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.track,
          borderRadius: AppRadii.pillAll,
        ),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(_inset),
                  child: AnimatedAlign(
                    alignment: Alignment(
                      tabs.indexOf(selected) * 2 / (tabs.length - 1) - 1,
                      0,
                    ),
                    duration: duration,
                    curve: const Cubic(0.2, 1.1, 0.35, 1),
                    child: AnimatedFractionallySizedBox(
                      duration: duration,
                      curve: AppMotion.curve,
                      widthFactor: 1 / tabs.length,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.thumb,
                          borderRadius: AppRadii.pillAll,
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
                        key: tab.key,
                        label: tab.label,
                        selected: tab == selected,
                        palette: palette,
                        onTap: () => onChanged(tab),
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
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final PublicProfilePalette palette;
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
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTypography.soraRegular(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.35,
                    color: selected ? palette.ink : palette.tileMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
