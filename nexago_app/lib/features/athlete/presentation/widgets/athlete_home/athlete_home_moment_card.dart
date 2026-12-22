import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/sports/sport_catalog.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/domain/team_profile/team_cover_art_catalog.dart';
import '../../../domain/athlete_profile_providers.dart';
import '../../../domain/sport_art_catalog.dart';

/// Altura do card de momento sem botões.
const double kAthleteHomeMomentCardHeight = 128;

/// Arte de quem não tem esporte com foto de dupla.
const String _fallbackArt = 'assets/images/team_covers/volei_praia_dupla.webp';

/// O card é sempre escuro (a foto pede): cores fixas em qualquer tema.
const Color _ink = Color(0xFFF5F5F7);
const Color _inkSoft = Color(0xFFC9C9D0);
const Color _accent = Color(0xFFFF8A4A);

/// Foto de dupla do esporte do atleta, para o fundo dos cards de momento.
String athleteHomeMomentArt(String? sport) {
  final code = SportCatalog.profileCodeOf(sport);
  return TeamCoverArtCatalog.assetFor(firestoreCode: code, rosterSize: 2) ??
      SportArtCatalog.assetFor(sport) ??
      _fallbackArt;
}

/// Card de "momento" da Início (retrospectiva, aniversário, nexaGO+): foto
/// de dupla do esporte do atleta com véu escuro da esquerda, pílula, título
/// grande, uma frase e a seta redonda. Com [actions], os botões entram
/// embaixo no lugar da seta e o card cresce.
class AthleteHomeMomentCard extends ConsumerWidget {
  const AthleteHomeMomentCard({
    super.key,
    required this.tapKey,
    required this.pill,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.pillColor,
    this.actions,
  });

  /// Chave do toque no card (os testes e o analytics acham o card por ela).
  final Key tapKey;
  final Widget pill;
  final Widget title;
  final String subtitle;
  final VoidCallback onTap;

  /// Cor da pílula; padrão é o laranja da marca translúcido.
  final Color? pillColor;
  final Widget? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    final art = athleteHomeMomentArt(
      profile?.primarySportFirestoreId ?? profile?.sport,
    );
    final hasActions = actions != null;

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: pillColor ?? AppColors.brand.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DefaultTextStyle.merge(
            style: AppTypography.ui(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _accent,
              height: 1,
            ),
            child: pill,
          ),
        ),
        const SizedBox(height: 8),
        DefaultTextStyle.merge(
          style: AppTypography.soraRegular(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 28 / 22,
            color: _ink,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          child: title,
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.ui(fontSize: 13, color: _inkSoft),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        0,
        AppSpacing.screenH,
        AppSpacing.sectionGap,
      ),
      child: Material(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: tapKey,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kAthleteHomeMomentCardHeight,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    art,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.4),
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xEB050505),
                          Color(0xB3050505),
                          Color(0x33050505),
                        ],
                        stops: [0, 0.55, 1],
                      ),
                    ),
                  ),
                ),
                if (hasActions)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [text, const SizedBox(height: 14), actions!],
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 70, 18),
                    child: text,
                  ),
                  const Positioned(
                    right: 18,
                    bottom: 18,
                    child: _ArrowButton(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: const BoxDecoration(
        color: AppColors.brand,
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.arrow_forward_rounded,
        color: AppColors.black,
        size: 20,
      ),
    );
  }
}
