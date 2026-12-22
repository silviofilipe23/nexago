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

/// Título simples da barra, do mesmo tamanho do [VotingAppBarTitle].
class VotingAppBarText extends StatelessWidget {
  const VotingAppBarText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.titleS.copyWith(
        color: context.themeColors.onSurface,
        fontWeight: FontWeight.w700,
      ),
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

/// Foto do atleta ou as iniciais.
class VotingAvatar extends StatelessWidget {
  const VotingAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.muted = false,
    this.size = 40,
    this.ringColor,
  });

  /// Avatar de um candidato da lista.
  VotingAvatar.candidate(VotingCandidate candidate,
      {Key? key, bool muted = false})
      : this(
          key: key,
          name: candidate.name,
          photoUrl: candidate.photoUrl,
          muted: muted,
        );

  final String name;
  final String? photoUrl;
  final bool muted;
  final double size;

  /// Contorno; padrão: laranja (ou apagado com [muted]).
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final photo = photoUrl;
    final accent = muted ? colors.onSurfaceMuted : colors.brandText;
    final initials = _Initials(name, accent, size * 0.33);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceRaised,
        border: Border.all(
          color: ringColor ?? accent.withValues(alpha: 0.5),
          width: ringColor == null ? 1 : 2,
        ),
      ),
      child: photo != null && photo.isNotEmpty
          ? Image.network(
              photo,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => initials,
            )
          : initials,
    );
  }
}

/// Avatar com um selo redondo no canto (voto ok, voto guardado, estrela).
class VotingBadgedAvatar extends StatelessWidget {
  const VotingBadgedAvatar({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    this.photoUrl,
    this.size = 48,
  });

  final String name;
  final String? photoUrl;
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final badge = size * 0.4;
    return SizedBox(
      width: size + 4,
      height: size + 4,
      child: Stack(
        children: [
          VotingAvatar(
            name: name,
            photoUrl: photoUrl,
            size: size,
            ringColor: color.withValues(alpha: 0.7),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: badge,
              height: badge,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(
                  color: context.themeColors.surfaceCard,
                  width: 2,
                ),
              ),
              child: Icon(icon, size: badge * 0.62, color: _onBrand),
            ),
          ),
        ],
      ),
    );
  }
}

/// Caixa do meu voto: avatar do escolhido com selo, título e a frase.
class VotingVoteCard extends StatelessWidget {
  const VotingVoteCard({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    required this.body,
    this.photoUrl,
    this.title,
  });

  final String name;
  final String? photoUrl;
  final IconData icon;
  final Color color;
  final String? title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return VotingSurface(
      borderColor: color.withValues(alpha: 0.35),
      child: Row(
        children: [
          VotingBadgedAvatar(
            name: name,
            photoUrl: photoUrl,
            icon: icon,
            color: color,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title,
                    style: AppTypography.titleS.copyWith(
                      color: context.themeColors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                body,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials(this.name, this.color, this.fontSize);

  final String name;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      votingInitials(name),
      style: AppTypography.mono(
        fontSize: fontSize,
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
