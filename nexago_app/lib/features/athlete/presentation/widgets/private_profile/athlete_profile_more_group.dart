import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_borders.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';
import 'package:nexago_app/features/squad/application/squad_providers.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';
import 'package:nexago_app/features/squad/presentation/widgets/squad_ui.dart';

const double _rowMinHeight = 56;
const double _iconBoxSize = 32;

/// Lista agrupada: linha do NexaGO Squad (se houver) + linha "Ajustes".
///
/// A linha do Squad segue a regra do `SquadEntryCard`: só para embaixador ou
/// convite em aberto. Carregando ou com erro, não existe.
class AthleteProfileMoreGroup extends ConsumerWidget {
  const AthleteProfileMoreGroup({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final squadRow = _squadRow(context, ref.watch(squadEntryProvider));
    final openSettings = onOpenSettings;
    final rows = [
      if (squadRow != null) squadRow,
      if (openSettings != null)
        _MoreRow(
          key: const Key('profile-settings-row'),
          icon: Icons.settings_outlined,
          iconColor: colors.onSurface,
          iconBackground: colors.onSurface.withValues(alpha: 0.06),
          title: 'Ajustes',
          subtitle: 'Conta, privacidade, aparência',
          onTap: openSettings,
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();

    return NexaCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: AppBorders.subtleSide(colors).color,
              ),
            row,
          ],
        ],
      ),
    );
  }

  Widget? _squadRow(BuildContext context, MySquad squad) {
    final member = squad.member;
    if (member != null) {
      return _buildSquadRow(
        context,
        icon: Icons.bolt_rounded,
        title: 'NexaGO Squad',
        subtitle:
            '${formatBRLFromCents(member.earnings.totalCents)} '
            '${member.isPilot ? 'no piloto' : 'no ciclo'} · '
            'código ${member.code}',
        badge: SquadTierBadge(member.tier, small: true),
        onTap: () => context.pushNamed(AppRouteNames.squad),
      );
    }
    final invite = squad.invite;
    if (invite == null) return null;
    return _buildSquadRow(
      context,
      icon: Icons.mail_outline_rounded,
      title: 'Você foi convidado pro NexaGO Squad',
      subtitle: 'Veja o convite de ${invite.tier.label} e escolha seu código',
      onTap: () => context.pushNamed(
        AppRouteNames.squadInvite,
        pathParameters: {'inviteId': invite.id},
      ),
    );
  }

  Widget _buildSquadRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? badge,
  }) {
    final squadColor = context.themeColors.squad;
    return _MoreRow(
      key: const Key('profile-squad-row'),
      icon: icon,
      iconColor: squadColor,
      iconBackground: squadColor.withValues(alpha: 0.14),
      title: title,
      subtitle: subtitle,
      subtitleMaxLines: 3,
      badge: badge,
      onTap: onTap,
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.subtitleMaxLines = 1,
    this.badge,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int subtitleMaxLines;

  /// Selo ao lado do título.
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: _rowMinHeight),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Container(
                width: _iconBoxSize,
                height: _iconBoxSize,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: AppRadii.smAll,
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _labels(context.themeColors)),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: context.themeColors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _labels(AppThemeColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      // Wrap: sem largura para os dois, o selo desce em vez de quebrar o
      // título no meio da palavra.
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: colors.onSurface,
            ),
          ),
          if (badge case final badge?) badge,
        ],
      ),
      const SizedBox(height: 2),
      Text(
        subtitle,
        maxLines: subtitleMaxLines,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          height: 16 / 12,
          color: colors.onSurfaceMuted,
        ),
      ),
    ],
  );
}
