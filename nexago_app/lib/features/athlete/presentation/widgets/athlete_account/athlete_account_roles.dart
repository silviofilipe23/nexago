import 'package:flutter/material.dart';

import '../../../../../core/auth/app_mobile_role.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'athlete_account_tiles.dart';

/// Nome curto do papel, para caber no cartão e no botão "Entrar como …".
String accountRoleLabel(AppMobileRole role) => switch (role) {
      AppMobileRole.athlete => 'Atleta',
      AppMobileRole.professor => 'Professor',
      AppMobileRole.arena => 'Gestor de arena',
      AppMobileRole.organizer => 'Organizador',
      AppMobileRole.center => 'Centro de treinamento',
    };

IconData _roleIcon(AppMobileRole role) => switch (role) {
      AppMobileRole.athlete => Icons.sports_volleyball_outlined,
      AppMobileRole.professor => Icons.school_outlined,
      AppMobileRole.arena => Icons.stadium_outlined,
      AppMobileRole.organizer => Icons.emoji_events_outlined,
      AppMobileRole.center => Icons.sports_rounded,
    };

/// "Entrar como": os papéis do usuário em grade de duas colunas.
///
/// Tocar num papel só SELECIONA; quem troca é o botão de confirmação da
/// Central — trocar de papel muda o app inteiro, e um toque sem querer não
/// pode fazer isso. "Ativo" e "Selecionado" diferem por rótulo e marca, não só
/// por cor.
class AccountRolesSection extends StatelessWidget {
  const AccountRolesSection({
    super.key,
    required this.roles,
    required this.active,
    required this.selected,
    required this.onPick,
    this.enabled = true,
  });

  final List<AppMobileRole> roles;
  final AppMobileRole active;

  /// Papel escolhido e ainda não confirmado; `null` sem escolha.
  final AppMobileRole? selected;
  final ValueChanged<AppMobileRole> onPick;
  final bool enabled;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Entrar como',
                style: AppTypography.soraRegular(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.32,
                  height: 20 / 16,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Toque para trocar de papel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            // Três papéis cabem numa linha só; aí o cartão fica estreito e
            // a marca vai sem a palavra. De resto, duas colunas.
            final columns = roles.length == 3 ? 3 : 2;
            final width =
                (constraints.maxWidth - _gap * (columns - 1)) / columns;
            return Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                for (final role in roles)
                  SizedBox(
                    width: width,
                    child: _RoleCard(
                      key: Key('athlete-account-role-${role.name}'),
                      role: role,
                      active: role == active,
                      selected: role == selected,
                      compact: columns == 3,
                      onTap: enabled ? () => onPick(role) : null,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    super.key,
    required this.role,
    required this.active,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final AppMobileRole role;
  final bool active;
  final bool selected;

  /// Cartão estreito: só a marca, sem "Ativo"/"Selecionado" por extenso.
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final label = accountRoleLabel(role);

    final Color border;
    final Color background;
    final Color ink;
    if (selected) {
      border = colors.onSurface;
      background = AccountCentralStyle.tileStrong(colors);
      ink = colors.onSurface;
    } else if (active) {
      border = AppColors.brand;
      background = Color.alphaBlend(
        AppColors.brand.withValues(alpha: 0.14),
        AccountCentralStyle.tile(colors),
      );
      ink = colors.brandText;
    } else {
      border = AccountCentralStyle.line(colors);
      background = AccountCentralStyle.tile(colors);
      ink = colors.onSurfaceMuted;
    }

    return AccountPressable(
      onTap: onTap ?? () {},
      enabled: onTap != null,
      semanticLabel: active
          ? '$label, papel ativo'
          : selected
              ? '$label, selecionado'
              : 'Entrar como $label',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        constraints: const BoxConstraints(minHeight: 80),
        // A borda engrossa por dentro: o conteúdo não sai do lugar.
        padding: EdgeInsets.all(selected ? 11 : 12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: selected ? 2.5 : 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
              height: 22,
              child: Row(
                children: [
                  Icon(_roleIcon(role), size: 22, color: ink),
                  const SizedBox(width: 8),
                  if (active)
                    _RoleMark(
                      label: compact ? null : 'Ativo',
                      color: colors.brandText,
                      mark: Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          color: AppColors.brand,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: AppColors.canvas,
                        ),
                      ),
                    )
                  else if (selected)
                    _RoleMark(
                      label: compact ? null : 'Selecionado',
                      color: colors.onSurface,
                      mark: Container(
                        width: 20,
                        height: 20,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.onSurface, width: 2),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.onSurface,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.26,
                height: 16 / 13,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleMark extends StatelessWidget {
  const _RoleMark({
    required this.label,
    required this.color,
    required this.mark,
  });

  final String? label;
  final Color color;
  final Widget mark;

  @override
  Widget build(BuildContext context) {
    // Ocupa o resto da linha, encostado à direita; com fonte grande o
    // rótulo encurta e a marca continua inteira.
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (label != null) ...[
            Flexible(
              child: Text(
                label!,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          mark,
        ],
      ),
    );
  }
}
