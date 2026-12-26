import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../professor_links/domain/arena_professor_link.dart';
import '../../../../professor_links/domain/professor_link_rules.dart';
import '../../../../ranking/presentation/widgets/ranking_pressable.dart';
import '../../../domain/public_professor.dart';
import 'professor_profile_style.dart';

/// Uma arena de "Onde dá aula": a distância é o dado principal; ao lado, o
/// vínculo e quem cobra. Sem distância, a cidade ocupa o lugar dela; sem as
/// duas, a coluna some.
class ProfessorProfileArenaRow extends StatelessWidget {
  const ProfessorProfileArenaRow({
    super.key,
    required this.arena,
    required this.onTap,
  });

  final PublicProfessorArena arena;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final km = arena.distanceKm;
    final link = professorLinkTypeLabel(
      arena.independent
          ? ArenaProfessorLinkType.independent
          : ArenaProfessorLinkType.arenaStaff,
    );
    final (what, who) = arena.independent
        ? ('Particulares', 'cobradas pelo professor')
        : ('Turmas', 'cobradas pela arena');
    final hasLead = km != null || arena.city.isNotEmpty;
    // Com letra bem grande as duas colunas não cabem: a distância sobe.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: RankingPressable(
        semanticLabel: [
          arena.arenaName,
          if (arena.city.isNotEmpty) arena.city,
          if (km != null) 'a ${professorDistanceLabel(km)}',
          '$link: $what $who',
        ].join(', '),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 5, 10),
          child: Row(
            children: [
              if (hasLead && !stacked) ...[
                SizedBox(width: 108, child: _Lead(arena: arena)),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasLead && stacked) ...[
                      _Lead(arena: arena),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      arena.arenaName,
                      maxLines: stacked ? 4 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: ProfessorProfileStyle.text(
                        16,
                        line: 20,
                        weight: FontWeight.w700,
                        spacing: -0.4,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _LinkTag(label: link, independent: arena.independent),
                    const SizedBox(height: 5),
                    Text(
                      '$what\n$who',
                      style: ProfessorProfileStyle.text(
                        12.5,
                        line: 17,
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Icon(
                Icons.chevron_right_rounded,
                size: 26,
                color: colors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Lead extends StatelessWidget {
  const _Lead({required this.arena});

  final PublicProfessorArena arena;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final km = arena.distanceKm;
    if (km == null) {
      // Palavra comprida desce um corpo para não quebrar no meio.
      final long = arena.city.split(' ').any((w) => w.length > 13);
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: Text(
          arena.city,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: ProfessorProfileStyle.text(
            long ? 11.5 : 14,
            line: 18,
            weight: FontWeight.w700,
            spacing: -0.3,
            color: colors.onSurface,
          ),
        ),
      );
    }
    final distance = professorDistanceParts(km);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              ProfessorProfileNumber(distance.value, size: 42, line: 42),
              const SizedBox(width: 6),
              Text(
                distance.unit,
                style: ProfessorProfileStyle.number(
                  17,
                  line: 17,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ),
        if (arena.city.isNotEmpty) ...[
          const SizedBox(height: 13),
          Text(
            arena.city,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ProfessorProfileStyle.text(
              12,
              line: 16,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ],
    );
  }
}

/// Selo do vínculo: azul para independente, laranja para a equipe da arena.
class _LinkTag extends StatelessWidget {
  const _LinkTag({required this.label, required this.independent});

  final String label;
  final bool independent;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = independent ? AppColors.invite : AppColors.brandHover;
    final ink = independent
        ? colors.invite
        : (colors.isDark ? AppColors.brandHover : colors.brandText);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        color: tone.withValues(alpha: 0.15),
        shape: const StadiumBorder(),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label.toUpperCase(),
          maxLines: 1,
          style: ProfessorProfileStyle.text(
            12,
            line: 17,
            weight: FontWeight.w800,
            spacing: 0.2,
            color: ink,
          ),
        ),
      ),
    );
  }
}
