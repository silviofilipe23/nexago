import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_page_logic.dart';
import 'tournament_voting_card_parts.dart';

/// Peças comuns das telas da votação (A2–A5, R1).

const Color _onBrand = Color(0xFF0A0A0A);
const double _buttonHeight = 50;
const double _buttonRadius = 14;

/// Título da barra: rótulo em caixa alta e o título da tela.
class VotingAppBarTitle extends StatelessWidget {
  const VotingAppBarTitle(
      {super.key, required this.kicker, required this.title});

  final String kicker;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VotingKicker(kicker),
        const SizedBox(height: 2),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.titleS.copyWith(
            color: context.themeColors.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Botão laranja de largura total (ou compacto com [small]).
class VotingPrimaryButton extends StatelessWidget {
  const VotingPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      backgroundColor: AppColors.brand,
      foregroundColor: _onBrand,
      minimumSize:
          Size(small ? 0 : double.infinity, small ? 42 : _buttonHeight),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_buttonRadius),
      ),
    );
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: AppTypography.labelL.copyWith(fontWeight: FontWeight.w700),
    );
    if (icon == null) {
      return FilledButton(onPressed: onPressed, style: style, child: text);
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Icon(icon, size: 18),
      label: text,
    );
  }
}

/// Botão de contorno de largura total ("Trocar meu voto", "Ver o perfil").
class VotingGhostButton extends StatelessWidget {
  const VotingGhostButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.onSurface,
        minimumSize: const Size(double.infinity, _buttonHeight),
        side: BorderSide(color: colors.onSurface.withValues(alpha: 0.18)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_buttonRadius),
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: AppTypography.labelL.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Ícone redondo das caixas (voto ok, placar escondido, estrela).
class VotingIconBadge extends StatelessWidget {
  const VotingIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.14),
      ),
      child: Icon(icon, size: size / 2, color: color),
    );
  }
}

/// Texto apagado das explicações.
TextStyle votingMutedStyle(BuildContext context) => AppTypography.bodyS
    .copyWith(color: context.themeColors.onSurfaceMuted, height: 1.45);

/// Frase com um trecho em negrito: "Você votou em **Rafael**. …".
class VotingBoldSentence extends StatelessWidget {
  const VotingBoldSentence({
    super.key,
    required this.before,
    required this.bold,
    required this.after,
    this.textAlign,
  });

  final String before;
  final String bold;
  final String after;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: before),
          TextSpan(
            text: bold,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: context.themeColors.onSurface,
            ),
          ),
          TextSpan(text: after),
        ],
      ),
      textAlign: textAlign,
      style: votingMutedStyle(context),
    );
  }
}

/// Letra miúda centralizada abaixo dos botões.
class VotingFinePrint extends StatelessWidget {
  const VotingFinePrint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: votingMutedStyle(context),
    );
  }
}

/// Erro ou aviso do voto.
class VotingNotice extends StatelessWidget {
  const VotingNotice(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTypography.bodyS.copyWith(
          color: context.themeColors.live,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Caixa com ícone à esquerda, título e texto (voto registrado, placar
/// escondido).
class VotingIconCard extends StatelessWidget {
  const VotingIconCard({
    super.key,
    required this.badge,
    required this.title,
    required this.body,
    this.borderColor,
  });

  final Widget badge;
  final String title;
  final Widget body;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return VotingSurface(
      borderColor: borderColor,
      child: Row(
        children: [
          badge,
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleS.copyWith(
                    color: context.themeColors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                body,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto do candidato ou as iniciais.
class VotingAvatar extends StatelessWidget {
  const VotingAvatar({super.key, required this.candidate, this.muted = false});

  final VotingCandidate candidate;
  final bool muted;

  static const double _size = 40;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final photo = candidate.photoUrl;
    final accent = muted ? colors.onSurfaceMuted : colors.brandText;
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceRaised,
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: photo != null && photo.isNotEmpty
          ? Image.network(
              photo,
              width: _size,
              height: _size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _Initials(candidate.name, accent),
            )
          : _Initials(candidate.name, accent),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      votingInitials(name),
      style: AppTypography.mono(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
  }
}

/// Barras da parcial ou do "Como ficou".
class VotingBars extends StatelessWidget {
  const VotingBars({super.key, required this.rows});

  final List<VotingBarRow> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      children: [
        for (final row in rows)
          VotingMiniBar(
            name: row.name,
            pct: row.pct,
            barColor: row.highlight
                ? colors.pending
                : row.aggregate
                    ? colors.onSurface.withValues(alpha: 0.45)
                    : null,
          ),
      ],
    );
  }
}

/// Conteúdo rolável com um rodapé fixo (os botões do canvas ficam embaixo).
class VotingScrollWithFooter extends StatelessWidget {
  const VotingScrollWithFooter({
    super.key,
    required this.children,
    this.footer,
  });

  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              AppSpacing.md,
              AppSpacing.screenH,
              AppSpacing.xxl,
            ),
            children: children,
          ),
        ),
        if (footer != null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.sm,
                AppSpacing.screenH,
                AppSpacing.md,
              ),
              child: footer,
            ),
          ),
      ],
    );
  }
}
