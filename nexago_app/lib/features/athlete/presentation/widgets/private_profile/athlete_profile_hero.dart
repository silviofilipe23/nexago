import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/sports/sport_catalog.dart';
import 'package:nexago_app/core/theme/app_borders.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/athlete/domain/athlete_display_name.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_catalog.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';

import 'athlete_profile_hero_cover.dart';
import 'athlete_profile_hero_identity.dart';

/// Topo do perfil privado: capa, avatar no anel de XP, identidade e ações.
///
/// Ocupa a largura toda por causa da capa, então cuida da própria margem
/// lateral no conteúdo de baixo.
class AthleteProfileHero extends ConsumerWidget {
  const AthleteProfileHero({
    super.key,
    required this.profile,
    required this.xp,
    required this.embedded,
    required this.readOnly,
    required this.showSettingsBadge,
    required this.onShare,
    required this.onEdit,
    this.onBack,
    this.onOpenSettings,
    this.onOpenLevels,
    this.onInvite,
    this.onOpenElo,
  });

  /// Quanto o bloco do avatar sobe na capa: o centro dele fica 30 pt acima
  /// do pé.
  static const _avatarOverlap = 96.0;
  static const _contentMaxWidth = 420.0;

  final AthleteProfile profile;
  final int xp;

  /// Dentro da aba Perfil, sem botão de voltar.
  final bool embedded;
  final bool readOnly;
  final bool showSettingsBadge;
  final VoidCallback onShare;
  final VoidCallback onEdit;
  final VoidCallback? onBack;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenLevels;
  final VoidCallback? onInvite;
  final VoidCallback? onOpenElo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eloEnabled = ref.watch(sandRankEnabledProvider).valueOrNull ?? false;
    final frameId = eloEnabled
        ? ref.watch(sandRankCosmeticsProvider).valueOrNull?.frameId
        : null;
    final progress = eloEnabled ? sandRankProgressFromXp(xp) : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final coverHeight = AthleteProfileHeroCover.heightFor(
          constraints.maxWidth,
        );
        return Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: AthleteProfileHeroCover(
                coverPhotoUrl: profile.coverPhotoUrl,
                sportFirestoreId: profile.primarySportFirestoreId,
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                coverHeight - _avatarOverlap,
                AppSpacing.screenH,
                0,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
                  child: _content(progress, frameId),
                ),
              ),
            ),
            Positioned(top: 0, left: 0, right: 0, child: _topBar()),
          ],
        );
      },
    );
  }

  Widget _topBar() {
    final back = onBack;
    final settings = onOpenSettings;
    final share = AthleteProfileHeroGlassButton(
      icon: Icons.ios_share_rounded,
      tooltip: 'Compartilhar perfil',
      onTap: onShare,
    );
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.sm,
          AppSpacing.screenH,
          0,
        ),
        child: Row(
          children: [
            if (!embedded && back != null)
              AthleteProfileHeroGlassButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Voltar',
                onTap: back,
              ),
            if (embedded && !readOnly) share,
            const Spacer(),
            if (!embedded && !readOnly) share,
            if (!readOnly && settings != null) ...[
              const SizedBox(width: AppSpacing.sm),
              AthleteProfileHeroGlassButton(
                icon: Icons.settings_outlined,
                tooltip: 'Ajustes',
                onTap: settings,
                showDot: showSettingsBadge,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _content(SandRankProgress? progress, String? frameId) {
    final openElo = readOnly ? null : onOpenElo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AvatarWithElo(
          avatar: AthleteProfileHeroAvatar(
            profile: profile,
            progress: progress?.progress,
            frameId: frameId,
          ),
          chip: progress == null
              ? null
              : AthleteProfileHeroEloChip(
                  step: progress.current,
                  onTap: openElo,
                ),
        ),
        // O alvo de toque do chip já sobra abaixo dele.
        SizedBox(
          height:
              14 - (progress == null ? 0 : AthleteProfileHeroEloChip.tapSlop),
        ),
        _NameBlock(profile: profile),
        AthleteProfileHeroXpLine(xp: xp, progress: progress, onTap: openElo),
        if (!readOnly) ...[
          // A linha de XP tocável tem 44 pt de altura e já traz respiro.
          SizedBox(height: openElo == null ? 22 : AppSpacing.sm),
          _HeroActions(
            onEdit: onEdit,
            onOpenLevels: onOpenLevels,
            onInvite: onInvite,
          ),
        ],
      ],
    );
  }
}

/// Chip do elo apoiado no pé do avatar, 16 pt para dentro.
class _AvatarWithElo extends StatelessWidget {
  const _AvatarWithElo({required this.avatar, required this.chip});

  static const _chipOverlap = 16.0;

  final Widget avatar;
  final Widget? chip;

  @override
  Widget build(BuildContext context) {
    final chip = this.chip;
    if (chip == null) return avatar;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        avatar,
        Padding(
          padding: const EdgeInsets.only(
            top:
                AthleteProfileHeroAvatar.size -
                _chipOverlap -
                AthleteProfileHeroEloChip.tapSlop,
          ),
          child: chip,
        ),
      ],
    );
  }
}

class _NameBlock extends StatelessWidget {
  const _NameBlock({required this.profile});

  final AthleteProfile profile;

  /// Sem cidade, só o esporte: a UF sozinha não diz onde a pessoa joga.
  String get _contextLine {
    final sport = profile.sport.trim();
    final sportLabel = sport.isEmpty ? kSportUnknownLabel : sport;
    if (profile.city.trim().isEmpty) return sportLabel;
    return '${profile.locationLabel} · $sportLabel';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final secondary = athleteSecondaryLine(profile);
    final muted = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: colors.onSurfaceMuted,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            athleteDisplayName(profile),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.soraRegular(
              fontSize: 24,
              letterSpacing: -0.5,
              height: 1.25,
              color: colors.onSurface,
            ),
          ),
        ),
        if (secondary != null)
          Text(
            secondary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _contextLine,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: muted,
        ),
      ],
    );
  }
}

class _HeroActions extends StatelessWidget {
  const _HeroActions({required this.onEdit, this.onOpenLevels, this.onInvite});

  final VoidCallback onEdit;
  final VoidCallback? onOpenLevels;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final levels = onOpenLevels;
    final invite = onInvite;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.md,
      children: [
        _HeroAction(
          icon: Icons.edit_outlined,
          label: 'Editar',
          onTap: onEdit,
          primary: true,
        ),
        if (levels != null)
          _HeroAction(
            icon: Icons.layers_outlined,
            label: 'Níveis',
            onTap: levels,
          ),
        if (invite != null)
          _HeroAction(
            icon: Icons.card_giftcard_rounded,
            label: 'Convidar',
            onTap: invite,
          ),
      ],
    );
  }
}

/// Círculo + rótulo num alvo só.
class _HeroAction extends StatelessWidget {
  const _HeroAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  static const _width = 84.0;
  static const _circleSize = 52.0;

  /// Ícone sobre o laranja: escuro nos dois temas.
  static const _onBrand = Color(0xFF1A0D05);

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Flexible(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadii.lgAll,
            child: SizedBox(
              width: _width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Ink(
                    width: _circleSize,
                    height: _circleSize,
                    decoration: BoxDecoration(
                      color: primary ? AppColors.brand : colors.surfaceCard,
                      shape: BoxShape.circle,
                      border: primary ? null : AppBorders.base(colors),
                    ),
                    child: Icon(
                      icon,
                      size: 22,
                      color: primary ? _onBrand : colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
