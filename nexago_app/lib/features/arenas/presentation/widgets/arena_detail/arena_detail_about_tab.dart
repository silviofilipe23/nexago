import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../domain/arena_amenities.dart';
import '../../../domain/arena_amenities_labels.dart';
import '../../../domain/arena_detail_hours_logic.dart';
import 'arena_detail_amenity_chips.dart';
import 'arena_detail_hours.dart';
import 'arena_detail_info_sections.dart';
import 'arena_detail_tabs.dart';

/// Aba "Sobre": comodidades, funcionamento, localização e contato, e o que
/// saber antes de reservar. Cada bloco some quando a arena não informou nada.
class ArenaDetailAboutTab extends StatelessWidget {
  const ArenaDetailAboutTab({
    super.key,
    required this.amenities,
    required this.weekHours,
    required this.todayWeekday,
    required this.address,
    required this.rules,
    this.onDirections,
    this.onWhatsApp,
  });

  final ArenaAmenities amenities;
  final List<ArenaWeekHoursRow> weekHours;
  final int todayWeekday;
  final String? address;
  final List<ArenaDetailRule> rules;
  final VoidCallback? onDirections;
  final VoidCallback? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final location = ArenaDetailLocationSection(
      address: address,
      onDirections: onDirections,
      onWhatsApp: onWhatsApp,
    );
    final sections = [
      if (activeArenaAmenityDisplays(amenities).isNotEmpty)
        ArenaDetailTabSection(
          title: 'Comodidades',
          child: ArenaDetailAmenityChips(amenities: amenities),
        ),
      if (weekHours.isNotEmpty)
        ArenaDetailTabSection(
          title: 'Funcionamento',
          child: ArenaDetailWeekHours(
            rows: weekHours,
            todayWeekday: todayWeekday,
          ),
        ),
      if (location.hasContent) location,
      if (rules.isNotEmpty) ArenaDetailRulesSection(rules: rules),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ArenaDetailTabLayout.side,
        ArenaDetailTabLayout.sectionGap,
        ArenaDetailTabLayout.side,
        ArenaDetailTabLayout.bottomGap,
      ),
      child: sections.isEmpty
          ? Text(
              'A arena ainda não preencheu essas informações.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.themeColors.onSurfaceMuted,
                  ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, section) in sections.indexed) ...[
                  if (i > 0)
                    const SizedBox(height: ArenaDetailTabLayout.sectionGap),
                  section,
                ],
              ],
            ),
    );
  }
}
