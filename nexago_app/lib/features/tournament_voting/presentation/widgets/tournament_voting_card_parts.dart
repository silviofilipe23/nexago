import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Tom das etiquetas da votação.
enum VotingTagTone { open, weight, waiting, hidden, done }

/// Etiqueta em pílula ("Votação aberta", "Seu voto vale 3", "Em breve"…).
class VotingTag extends StatelessWidget {
  const VotingTag({super.key, required this.label, required this.tone});

  final String label;
  final VotingTagTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final color = switch (tone) {
      VotingTagTone.open => colors.win,
      VotingTagTone.weight => colors.brandText,
      VotingTagTone.waiting => colors.onSurfaceMuted,
      VotingTagTone.hidden => colors.pending,
      VotingTagTone.done => colors.pending,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.mono(
          fontSize: 11,
          letterSpacing: 0.4,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Rótulo de seção em mono caixa alta (o `kick` do canvas).
class VotingKicker extends StatelessWidget {
  const VotingKicker(this.text, {super.key, this.color});

  final String text;

  /// Padrão: texto apagado do tema.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: AppTypography.mono(
        fontSize: 10,
        letterSpacing: 1.6,
        color: color ?? context.themeColors.onSurfaceMuted,
      ),
    );
  }
}

/// Linha da parcial: nome, barra e %.
class VotingMiniBar extends StatelessWidget {
  const VotingMiniBar({
    super.key,
    required this.name,
    required this.pct,
    this.barColor,
  });

  final String name;
  final int pct;

  /// Padrão: laranja da marca.
  final Color? barColor;

  static const double _nameWidth = 116;
  static const double _pctWidth = 40;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fraction = (pct.clamp(0, 100)) / 100;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: _nameWidth,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyS.copyWith(color: colors.onSurface),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 6,
                color: barColor ?? AppColors.brand,
                backgroundColor: colors.onSurface.withValues(alpha: 0.08),
              ),
            ),
          ),
          SizedBox(
            width: _pctWidth,
            child: Text(
              '$pct%',
              textAlign: TextAlign.right,
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Superfície das caixas secundárias do card (outras categorias, regra).
class VotingSurface extends StatelessWidget {
  const VotingSurface({super.key, required this.child, this.borderColor});

  final Widget child;

  /// Padrão: contorno discreto do tema.
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor ?? colors.onSurface.withValues(alpha: 0.08),
        ),
      ),
      child: child,
    );
  }
}

const _rules = [
  'Um destaque por categoria: a pessoa, não a dupla ou equipe.',
  'Quem joga na categoria vale 3 votos nela. Nas outras, vale 1, como o '
      'público.',
  'Não dá para votar em si mesmo nem no parceiro.',
  'Um voto por categoria. Dá para trocar até a votação fechar. O voto é '
      'secreto.',
  'Contas criadas depois que a votação abriu confirmam o celular por SMS: '
      'um voto por celular.',
  'Fecha quando a final da categoria terminar. Persistindo o empate, o '
      'prêmio é dividido.',
  'O prêmio é entregue na premiação.',
];

/// "Ver a regra": a regra da votação numa folha. Rola quando não cabe (letra
/// grande em celular pequeno).
Future<void> showVotingRulesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final colors = context.themeColors;
      return SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              0,
              AppSpacing.screenH,
              AppSpacing.xxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Como funciona a votação',
                  style: AppTypography.titleM.copyWith(color: colors.onSurface),
                ),
                const SizedBox(height: AppSpacing.md),
                for (final rule in _rules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 7),
                          child: Icon(
                            Icons.circle,
                            size: 6,
                            color: colors.brandText,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            rule,
                            style: AppTypography.bodyS.copyWith(
                              color: colors.onSurfaceMuted,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
