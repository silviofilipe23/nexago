import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/text/safe_display_text.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/domain/athlete_display_name.dart';
import '../../../../athlete/domain/athlete_public_profile_models.dart';
import '../../../../athlete/domain/athlete_public_profile_providers.dart';
import '../../../../athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import '../../../domain/team_profile/team_public_profile_models.dart';
import '../../widgets/tournament_poster/poster_atoms.dart';
import 'team_profile_palette.dart';
import 'team_profile_section_parts.dart';

/// O elenco em linhas: tocar na foto amplia, tocar no resto abre o perfil.
class TeamProfileAthletesSection extends StatelessWidget {
  const TeamProfileAthletesSection({super.key, required this.profile});

  final TeamPublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final members = profile.members;
    if (members.isEmpty) return const SizedBox.shrink();

    // Uma galeria só para o elenco: tocar numa foto abre a daquele atleta e o
    // deslize segue para os companheiros. Quem não tem foto fica de fora, e por
    // isso a posição na galeria não é a posição no elenco.
    final photos = [for (final member in members) ?_photoOf(member)];
    var photoIndex = 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kTeamProfileGutter),
          child: _Title(summary: teamProfileRosterSummary(profile)),
        ),
        const SizedBox(height: 2),
        for (final (i, member) in members.indexed)
          _AthleteRow(
            member: member,
            index: i,
            // Na dupla os dois são iguais: capitão só diz algo de trio pra cima.
            isCaptain: profile.isLargeRoster && member.isCaptain,
            onOpenPhoto: _photoOf(member) == null
                ? null
                : _photoOpener(context, photos, photoIndex++),
          ),
      ],
    );
  }

  static VoidCallback _photoOpener(
    BuildContext context,
    List<String> photos,
    int index,
  ) =>
      () => openProfilePhotoViewer(
        context,
        photoUrls: photos,
        initialIndex: index,
      );
}

String? _photoOf(TeamMemberEntry member) {
  final url = member.profile?.avatarUrl?.trim() ?? '';
  return url.isEmpty ? null : url;
}

class _Title extends StatelessWidget {
  const _Title({required this.summary});

  final String summary;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Semantics(
        header: true,
        child: Text(
          'Atletas',
          style: AppTypography.soraRegular(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            height: 24 / 18,
            color: TeamProfilePalette.of(context).ink,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(child: TeamProfileSupportText(summary, maxLines: 1)),
      const SizedBox(width: 8),
      const TeamProfileSupportText('Ranking'),
      // Alinha com os números, antes da seta das linhas.
      const SizedBox(width: _AthleteRow.chevronSpace),
    ],
  );
}

class _AthleteRow extends ConsumerWidget {
  const _AthleteRow({
    required this.member,
    required this.index,
    required this.isCaptain,
    required this.onOpenPhoto,
  });

  static const double _height = 60;
  static const double _avatar = 44;
  static const double _chevron = 18;
  static const double chevronSpace = _chevron + 8;

  final TeamMemberEntry member;
  final int index;
  final bool isCaptain;

  /// Nulo quando não há foto: avatar de iniciais não tem o que ampliar.
  final VoidCallback? onOpenPhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = TeamProfilePalette.of(context);
    final profile = member.profile;
    final ranking = ref
        .watch(athletePublicRankingProvider(member.uid))
        .valueOrNull;
    final rank = ranking != null && ranking.hasRank ? ranking.rank : null;
    final name = profile != null ? athleteDisplayName(profile) : 'Atleta';
    final age = teamProfileSentenceCase(
      athleteAgeCategoryLabel(profile?.birthDate),
    );
    final onOpenPhoto = this.onOpenPhoto;

    final row = PosterPressable(
      semanticLabel: [
        'Abrir perfil de $name',
        if (age.isNotEmpty) age,
        if (isCaptain) 'capitão',
        rank == null ? 'sem ranking' : 'ranking individual #$rank',
      ].join(', '),
      onTap: () => unawaited(
        context.pushNamed(
          AppRouteNames.athleteProfile,
          queryParameters: {'userId': member.uid},
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _height),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kTeamProfileGutter,
            vertical: 4,
          ),
          child: Row(
            children: [
              if (onOpenPhoto == null)
                _Avatar(member: member, index: index)
              else
                const SizedBox(width: _avatar),
              const SizedBox(width: 12),
              Expanded(
                child: _Texts(name: name, age: age, isCaptain: isCaptain),
              ),
              const SizedBox(width: 8),
              Text(
                rank == null ? '—' : '#$rank',
                style: AppTypography.mono(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: rank == null ? palette.muted : palette.ink,
                ),
              ),
              const SizedBox(width: chevronSpace - _chevron),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: _chevron - 4,
                color: palette.muted,
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
    if (onOpenPhoto == null) return row;

    // Por cima da linha, e não dentro: são dois botões para o leitor de tela.
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(left: kTeamProfileGutter),
          child: PosterPressable(
            semanticLabel: 'Ampliar foto de $name',
            onTap: onOpenPhoto,
            child: _Avatar(member: member, index: index),
          ),
        ),
      ],
    );
  }
}

class _Texts extends StatelessWidget {
  const _Texts({
    required this.name,
    required this.age,
    required this.isCaptain,
  });

  final String name;
  final String age;
  final bool isCaptain;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 21 / 16,
            color: palette.ink,
          ),
        ),
        if (age.isNotEmpty || isCaptain)
          Text.rich(
            TextSpan(
              text: age,
              children: [
                if (isCaptain)
                  TextSpan(
                    text: age.isEmpty ? 'Capitão' : ' · Capitão',
                    style: TextStyle(color: palette.accent),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TeamProfileSupportText.styleOf(context),
          ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.member, required this.index});

  final TeamMemberEntry member;
  final int index;

  @override
  Widget build(BuildContext context) {
    const size = _AthleteRow._avatar;
    final tone = TeamProfilePalette.of(context).initials(index);
    final profile = member.profile;
    final photo = _photoOf(member);
    final initials = ColoredBox(
      color: tone.fill,
      child: Center(
        child: Text(
          sanitizeUtf16(profile != null ? athleteInitials(profile) : '?'),
          textScaler: TextScaler.noScaling,
          style: AppTypography.soraRegular(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: tone.ink,
          ),
        ),
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: photo == null
            ? initials
            : CachedNetworkImage(
                imageUrl: photo,
                fit: BoxFit.cover,
                placeholder: (_, _) => initials,
                errorWidget: (_, _, _) => initials,
              ),
      ),
    );
  }
}
