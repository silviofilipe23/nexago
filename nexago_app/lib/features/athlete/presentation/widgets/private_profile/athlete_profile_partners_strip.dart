import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nexago_app/core/text/safe_display_text.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_logic.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_display_helpers.dart';

const double _tileWidth = 72;
const double _tileGap = 6;
const double _avatarSize = 56;

/// Faixa horizontal de parceiros ("Joga com"). Tocar abre o perfil público.
///
/// Sem parceiro carregado (carregando, vazia ou com erro), não ocupa espaço.
class AthleteProfilePartnersStrip extends ConsumerWidget {
  const AthleteProfilePartnersStrip({
    super.key,
    required this.onOpenPartner,
    this.edgePadding = 0,
  });

  /// Recebe o `userId` do parceiro tocado.
  final ValueChanged<String> onOpenPartner;

  /// Recuo do conteúdo dentro da rolagem: alinha a primeira bolinha com a
  /// margem da tela sem cortar a rolagem antes da borda.
  final double edgePadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partnersAsync = ref.watch(currentAthletePlayPartnersProvider);
    final partners = partnersAsync.valueOrNull ?? const [];
    if (partnersAsync.hasError || partners.isEmpty) {
      return const SizedBox.shrink();
    }

    final matchCounts =
        ref.watch(athleteProfilePartnerMatchCountsProvider).valueOrNull ??
        const <String, int>{};

    return _PartnersScroll(
      edgePadding: edgePadding,
      children: [
        for (final partner in partners)
          _PartnerTile(
            partner: partner,
            gamesLabel: formatPartnerGamesLabel(
              matchCounts[partner.userId] ?? 0,
            ),
            onTap: () => onOpenPartner(partner.userId),
          ),
      ],
    );
  }
}

/// Rolagem com altura do conteúdo: uma lista de altura fixa cortaria o texto
/// com a fonte do sistema ampliada.
class _PartnersScroll extends StatelessWidget {
  const _PartnersScroll({required this.edgePadding, required this.children});

  final double edgePadding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: edgePadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: _tileGap,
          children: children,
        ),
      ),
    );
  }
}

class _PartnerTile extends StatelessWidget {
  const _PartnerTile({
    required this.partner,
    required this.gamesLabel,
    required this.onTap,
  });

  final AthletePublicPartnerEntry partner;
  final String gamesLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = _avatarTone(colors, rankingAvatarColor(partner.userId));
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdAll,
        child: Container(
          width: _tileWidth,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              CircleAvatar(
                radius: _avatarSize / 2,
                backgroundColor: tone.background,
                child: Text(
                  partner.initials,
                  maxLines: 1,
                  style: AppTypography.soraRegular(
                    fontSize: 16,
                    color: tone.ink,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                shortPersonLabel(partner.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                gamesLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fundo e tinta da mesma família de [seed]: pastel com tinta escura no claro,
/// fundo escuro com tinta clara no escuro. A cor crua como texto não dá
/// contraste no claro.
({Color background, Color ink}) _avatarTone(AppThemeColors colors, Color seed) {
  final background = Color.alphaBlend(
    seed.withValues(alpha: 0.2),
    colors.surfaceCard,
  );
  final inkShift = colors.isDark ? 0.4 : 0.55;
  return (
    background: background,
    ink: Color.lerp(seed, colors.onSurface, inkShift) ?? colors.onSurface,
  );
}
