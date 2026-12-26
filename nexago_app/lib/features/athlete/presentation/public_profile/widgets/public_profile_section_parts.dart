import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import 'public_profile_palette.dart';

/// Margem dos cartões da folha; o texto solto usa [AppSpacing.screenH].
const double kPublicProfileCardMargin = AppSpacing.lg;
const double kPublicProfileCardRadius = 22;
const double kPublicProfileSectionGap = AppSpacing.xxxl;

/// Título de seção da folha (18/800), com algo colado à direita dele.
class PublicProfileSectionTitle extends StatelessWidget {
  const PublicProfileSectionTitle(this.title, {super.key, this.note});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Semantics(
              header: true,
              child: Text(title, style: styleOf(context)),
            ),
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(note, style: PublicProfileSupportText.styleOf(context)),
          ],
        ],
      ),
    );
  }

  static TextStyle styleOf(BuildContext context) => AppTypography.soraRegular(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        height: 24 / 18,
        color: PublicProfilePalette.of(context).ink,
      );
}

/// Texto de apoio sob um número (13/600).
class PublicProfileSupportText extends StatelessWidget {
  const PublicProfileSupportText(this.text, {super.key});

  final String text;

  static TextStyle styleOf(BuildContext context) => AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
        color: PublicProfilePalette.of(context).muted,
      );

  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, style: styleOf(context));
}

/// Aba sem nada para mostrar, ou que não carregou.
class PublicProfileMessage extends StatelessWidget {
  const PublicProfileMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xxxl),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTypography.soraRegular(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.4,
            color: PublicProfilePalette.of(context).muted,
          ),
        ),
      );
}

class PublicProfileLoading extends StatelessWidget {
  const PublicProfileLoading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.brand),
        ),
      );
}

/// Linha tocável da folha: algo à esquerda, o miolo e a seta.
class PublicProfileRow extends StatelessWidget {
  const PublicProfileRow({
    super.key,
    required this.leading,
    required this.child,
    required this.semanticLabel,
    required this.onTap,
    this.minHeight = 62,
  });

  final Widget leading;
  final Widget child;
  final String semanticLabel;
  final VoidCallback? onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) => PosterPressable(
        semanticLabel: semanticLabel,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenH,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 13),
                Expanded(child: child),
                if (onTap != null) const PublicProfileChevron(),
              ],
            ),
          ),
        ),
      );
}

class PublicProfileChevron extends StatelessWidget {
  const PublicProfileChevron({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: AppSpacing.sm),
        child: Icon(
          Icons.arrow_forward_ios_rounded,
          size: 14,
          color: PublicProfilePalette.of(context).muted,
        ),
      );
}

/// Disco de 44 à esquerda de uma linha.
class PublicProfileDisc extends StatelessWidget {
  const PublicProfileDisc({super.key, required this.color, required this.child});

  static const double size = 44;

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: child,
      );
}
