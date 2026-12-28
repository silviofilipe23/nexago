import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

/// Um destino da busca do Hub: cada um abre a tela que já tem o campo de busca.
class CompeteHubSearchTarget {
  const CompeteHubSearchTarget({
    required this.icon,
    required this.label,
    required this.hint,
    required this.routeName,
    this.queryParameters = const {},
  });

  final IconData icon;
  final String label;
  final String hint;
  final String routeName;
  final Map<String, String> queryParameters;
}

/// O Hub reúne torneios, atletas, equipes e organizadores; a lupa não pode
/// levar só para torneios.
const List<CompeteHubSearchTarget> competeHubSearchTargets = [
  CompeteHubSearchTarget(
    icon: Icons.emoji_events_outlined,
    label: 'Torneios e ligas',
    hint: 'Por nome do torneio ou da liga',
    routeName: AppRouteNames.tournamentDiscoveryList,
    queryParameters: {'search': '1'},
  ),
  CompeteHubSearchTarget(
    icon: Icons.person_search_outlined,
    label: 'Atletas',
    hint: 'Por nome ou @apelido',
    routeName: AppRouteNames.athleteDiscover,
  ),
  CompeteHubSearchTarget(
    icon: Icons.groups_outlined,
    label: 'Equipes',
    hint: 'Por nome da equipe ou atletas',
    routeName: AppRouteNames.teamDiscover,
  ),
  CompeteHubSearchTarget(
    icon: Icons.storefront_outlined,
    label: 'Organizadores',
    hint: 'Por nome ou cidade',
    routeName: AppRouteNames.organizersDirectory,
  ),
];

/// Pergunta o que buscar e abre a tela certa.
Future<void> showCompeteHubSearchSheet(BuildContext context) async {
  final target = await showModalBottomSheet<CompeteHubSearchTarget>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: context.themeColors.surfaceSheet,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const CompeteHubSearchSheet(),
  );
  if (target == null || !context.mounted) return;
  context.pushNamed(
    target.routeName,
    queryParameters: target.queryParameters,
  );
}

/// Conteúdo da folha — exposto para testes de widget.
class CompeteHubSearchSheet extends StatelessWidget {
  const CompeteHubSearchSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SheetHandle(),
              const _SheetTitle(),
              for (final target in competeHubSearchTargets)
                _TargetRow(target: target),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 5,
        decoration: BoxDecoration(
          color: context.themeColors.onSurfaceMuted.withValues(alpha: 0.5),
          borderRadius: AppRadii.pillAll,
        ),
      ),
    );
  }
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        0,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'O que você procura?',
                style: AppTypography.titleM.copyWith(
                  fontSize: 20,
                  letterSpacing: -0.6,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Fechar',
            onPressed: () => Navigator.of(context).pop(),
            icon: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetRow extends StatelessWidget {
  const _TargetRow({required this.target});

  final CompeteHubSearchTarget target;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // Mesmos acentos das peças: competição em laranja, gente em azul.
    final accent = target.routeName == AppRouteNames.tournamentDiscoveryList
        ? colors.brandText
        : colors.invite;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      minTileHeight: 68,
      horizontalTitleGap: 14,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.lgAll),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.07),
          shape: BoxShape.circle,
        ),
        child: Icon(target.icon, size: 22, color: accent),
      ),
      title: Text(
        target.label,
        style: AppTypography.soraRegular(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.35,
          color: colors.onSurface,
        ),
      ),
      subtitle: Text(
        target.hint,
        style: AppTypography.soraRegular(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
          color: colors.onSurfaceMuted,
        ),
      ),
      onTap: () => Navigator.of(context).pop(target),
    );
  }
}
