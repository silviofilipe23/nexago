import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../application/professor_links_providers.dart';
import '../../domain/arena_professor_link.dart';
import '../../domain/professor_link_rules.dart';
import 'professor_links_ui.dart';

/// Seção de professores da página da arena: vínculos ativos com "Aparecer no
/// perfil da arena" (espelho público `publicProfessors`), em cartões lado a
/// lado (foto, nome curto e modalidades). Com mais de três, a fileira rola.
/// Não renderiza nada quando a arena não exibe ninguém.
class ArenaPublicProfessorsSection extends ConsumerWidget {
  const ArenaPublicProfessorsSection({
    super.key,
    required this.arenaId,
    this.title = 'Professores',
    this.topSpacing = 28,
  });

  final String arenaId;

  /// A aba Jogar do perfil chama a seção de "Aulas".
  final String title;

  /// Espaço acima do título; a aba do perfil usa o vão dela.
  final double topSpacing;

  static const int _perRow = 3;
  static const double _gap = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final professors =
        ref.watch(arenaPublicProfessorsProvider(arenaId)).valueOrNull ??
            const <PublicArenaProfessor>[];
    if (professors.isEmpty) return const SizedBox.shrink();

    return Column(
      key: const Key('arena-public-professors'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: topSpacing),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: context.themeColors.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final width =
                (constraints.maxWidth - _gap * (_perRow - 1)) / _perRow;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < professors.length; i++) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      SizedBox(
                        width: width,
                        child: _ProfessorCard(professor: professors[i]),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ProfessorCard extends StatelessWidget {
  const _ProfessorCard({required this.professor});

  final PublicArenaProfessor professor;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final modalities = professor.modalities.isEmpty
        ? 'Professor'
        : professor.modalities.join(' · ');
    return Semantics(
      button: true,
      label: '${professor.name}, $modalities',
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outline.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // Perfil público do atleta: o professor é a mesma conta global.
          onTap: () => context.pushNamed(
            AppRouteNames.athleteProfile,
            queryParameters: {'userId': professor.professorUserId},
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              children: [
                _ProfessorAvatar(professor: professor),
                const SizedBox(height: 6),
                Text(
                  professorShortName(professor.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  modalities,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfessorAvatar extends StatelessWidget {
  const _ProfessorAvatar({required this.professor});

  final PublicArenaProfessor professor;

  @override
  Widget build(BuildContext context) {
    final parts = professor.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? 'P'
        : (parts.length == 1
                ? String.fromCharCode(parts.first.runes.first)
                : String.fromCharCode(parts.first.runes.first) +
                    String.fromCharCode(parts.last.runes.first))
            .toUpperCase();
    final fallback = ColoredBox(
      color: AppColors.brand.withValues(alpha: 0.14),
      child: Center(
        child: Text(
          initials,
          style: ProfessorLinksStyle.display(
            15,
            weight: FontWeight.w800,
            color: AppColors.brand,
          ),
        ),
      ),
    );
    final url = professor.photoUrl;
    return ClipOval(
      child: SizedBox.square(
        dimension: 44,
        child: url == null
            ? fallback
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}
