import 'package:flutter/material.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete_billing/domain/athlete_billing.dart';

/// Cores da Central que não são token: todas saem das superfícies do tema,
/// então valem no claro e no escuro.
abstract final class AccountCentralStyle {
  /// Bloco sobre a folha: a folha com 5% do texto por cima.
  static Color tile(AppThemeColors c) => Color.alphaBlend(
        c.onSurface.withValues(alpha: 0.05),
        c.surfaceSheet,
      );

  /// O mesmo bloco pressionado ou selecionado.
  static Color tileStrong(AppThemeColors c) => Color.alphaBlend(
        c.onSurface.withValues(alpha: 0.14),
        c.surfaceSheet,
      );

  static Color line(AppThemeColors c) => c.onSurface.withValues(alpha: 0.08);
  static Color soft(AppThemeColors c) => c.onSurface.withValues(alpha: 0.62);
  static Color softer(AppThemeColors c) => c.onSurface.withValues(alpha: 0.72);

  static TextStyle title(AppThemeColors c) => AppTypography.soraRegular(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 20 / 15,
        color: c.onSurface,
      );

  static TextStyle support(AppThemeColors c) => AppTypography.soraRegular(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 16 / 12,
        color: soft(c),
      );
}

/// Toque com cara de app: o bloco encolhe um pouco enquanto o dedo está nele.
class AccountPressable extends StatefulWidget {
  const AccountPressable({
    super.key,
    required this.onTap,
    required this.child,
    this.semanticLabel,
    this.enabled = true,
  });

  final VoidCallback onTap;
  final Widget child;

  /// Com rótulo, o leitor de tela anuncia só ele (e não cada texto de dentro).
  final String? semanticLabel;
  final bool enabled;

  @override
  State<AccountPressable> createState() => _AccountPressableState();
}

class _AccountPressableState extends State<AccountPressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value && mounted) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.enabled ? (_) => _set(true) : null,
        onTapUp: widget.enabled ? (_) => _set(false) : null,
        onTapCancel: widget.enabled ? () => _set(false) : null,
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedScale(
          scale: _down && !still ? 0.97 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: _down ? 0.86 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Pílula de estado (24 de altura): "1 vencida", "Em aberto", "Em dia", "+50 XP".
class AccountPill extends StatelessWidget {
  const AccountPill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 4),
          ],
          // Em espaço apertado (fonte grande) o rótulo encurta; não estoura.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bloco quadrado da grade: ícone em cima (com um apoio à direita), título e
/// linha de apoio embaixo.
class AccountTile extends StatelessWidget {
  const AccountTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return AccountPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
        decoration: BoxDecoration(
          color: AccountCentralStyle.tile(colors),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AccountCentralStyle.line(colors)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 24,
              child: Row(
                children: [
                  Icon(icon, size: 24, color: colors.brandText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailing ?? const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
            // Sobra vira respiro entre o ícone e o texto; nunca menos que 2.
            const SizedBox(height: 2),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AccountCentralStyle.title(colors),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AccountCentralStyle.support(colors),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Linha larga da grade (Meu contrato quando a cobrança está calma, Convidar
/// amigos): ícone, título, apoio opcional e um encaixe à direita.
class AccountWideRow extends StatelessWidget {
  const AccountWideRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.titleTrailing,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  /// Apoio na linha do título, à direita — deixa o subtítulo com a largura
  /// toda (ex.: o nome da arena do contrato).
  final Widget? titleTrailing;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return AccountPressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AccountCentralStyle.tile(colors),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AccountCentralStyle.line(colors)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 24, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AccountCentralStyle.title(colors),
                        ),
                      ),
                      // Encostado à direita, com teto: nome longo encurta.
                      if (titleTrailing != null) ...[
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 148),
                          child: titleTrailing!,
                        ),
                      ],
                    ],
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AccountCentralStyle.support(colors),
                    ),
                  ],
                ],
              ),
            ),
            // Encostado à direita, com teto: nome de arena longo encurta.
            if (trailing != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: trailing!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rótulo em mono caixa alta (ex.: o nome da arena do contrato).
class AccountMonoLabel extends StatelessWidget {
  const AccountMonoLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: AppTypography.mono(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: context.themeColors.onSurfaceMuted,
      ),
    );
  }
}

/// Em que pé estão as cobranças do atleta — é o que decide o tamanho e o tom
/// do bloco.
enum AccountBillingState {
  /// Ainda carregando: bloco calmo, sem selo.
  loading,

  /// Nada em aberto.
  clear,

  /// Há valor em aberto, nada vencido.
  open,

  /// Há pelo menos uma vencida.
  overdue;

  static AccountBillingState of(AthleteChargesSummary? summary) {
    if (summary == null) return AccountBillingState.loading;
    if (summary.isEmpty) return AccountBillingState.clear;
    if (summary.overdueCount > 0) return AccountBillingState.overdue;
    return AccountBillingState.open;
  }

  /// Com pendência o bloco cresce e passa a dominar a grade.
  bool get isProminent =>
      this == AccountBillingState.open || this == AccountBillingState.overdue;
}

/// Selo do bloco de cobranças: "1 vencida" / "3 vencidas" / "Em aberto".
String accountBillingBadge(AthleteChargesSummary summary) {
  if (summary.overdueCount == 1) return '1 vencida';
  if (summary.overdueCount > 1) return '${summary.overdueCount} vencidas';
  return 'Em aberto';
}

/// Bloco de Cobranças com pendência: valor em aberto grande, selo do estado
/// (vermelho vencida, âmbar em aberto) e o botão que leva à lista.
class AccountBillingBlock extends StatelessWidget {
  const AccountBillingBlock({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final AthleteChargesSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final overdue = summary.overdueCount > 0;
    // Tom cru: é fundo translúcido e pílula cheia com texto escuro por cima.
    final tone = overdue ? AppColors.live : AppColors.pending;
    final tile = AccountCentralStyle.tile(colors);
    final amount = formatBRL(summary.total).replaceFirst('R\$', '').trim();
    final badge = accountBillingBadge(summary);
    final caption = overdue ? 'em aberto' : 'a pagar';

    return AccountPressable(
      onTap: onTap,
      semanticLabel: 'Cobranças: $badge, ${formatBRL(summary.total)} $caption',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: tone.withValues(alpha: 0.34)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(tone.withValues(alpha: 0.16), tile),
              Color.alphaBlend(tone.withValues(alpha: 0.04), tile),
              tile,
            ],
            stops: const [0, 0.62, 1],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 2),
              child: Row(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 24,
                    color: colors.onSurface,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: AccountPill(
                        label: badge,
                        background: tone,
                        foreground: AppColors.canvas,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Cobranças', style: AccountCentralStyle.title(colors)),
                  const SizedBox(height: 4),
                  // Valor alto encolhe em vez de quebrar ou cortar.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          'R\$',
                          style: AppTypography.soraRegular(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          amount,
                          style: AppTypography.soraRegular(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.96,
                            height: 36 / 32,
                            color: colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    caption,
                    style: AccountCentralStyle.support(colors).copyWith(
                      color: AccountCentralStyle.softer(colors),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.onSurface,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(
                summary.count > 1 ? 'Ver cobranças' : 'Ver cobrança',
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.surfaceSheet,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uma linha da lista agrupada do rodapé.
class AccountListItem {
  const AccountListItem({
    required this.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Key key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Lista agrupada nativa: um bloco só, linhas de 52 e divisória recuada.
class AccountListGroup extends StatelessWidget {
  const AccountListGroup({super.key, required this.items});

  final List<AccountListItem> items;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: AccountCentralStyle.tile(colors),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Container(
                  height: 1,
                  color: AccountCentralStyle.line(colors),
                ),
              ),
            InkWell(
              key: items[i].key,
              onTap: items[i].onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                  child: Row(
                    children: [
                      Icon(
                        items[i].icon,
                        size: 20,
                        color: colors.onSurfaceMuted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.15,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: colors.onSurface.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Sair da conta": linha própria, separada da lista, no tom de perigo.
class AccountSignOutRow extends StatelessWidget {
  const AccountSignOutRow({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // No escuro o vermelho cru fica em 4,2:1 sobre o bloco; clareado passa.
    final tone = colors.isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.2), colors.live)
        : colors.live;
    return Material(
      color: AccountCentralStyle.tile(colors),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.logout_rounded, size: 20, color: tone),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Sair da conta',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.15,
                      color: tone,
                    ),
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
