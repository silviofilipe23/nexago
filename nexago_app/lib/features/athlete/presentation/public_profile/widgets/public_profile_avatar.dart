import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../domain/sand_rank/sand_rank_catalog.dart';
import '../../sand_rank/widgets/sand_rank_avatar_frame.dart';
import '../../sand_rank/widgets/sand_rank_emblem.dart';
import '../../widgets/athlete_profile_avatar.dart';
import 'public_profile_identity.dart';
import 'public_profile_palette.dart';

/// Avatar sobre a capa, com a moldura equipada e o emblema do elo.
class PublicProfileAvatar extends StatelessWidget {
  const PublicProfileAvatar({super.key, required this.identity});

  static const double size = 68;
  static const double _gap = 2.5;
  static const double _emblemSize = 50;

  /// O emblema passa da borda do avatar.
  static const Offset _emblemOffset = Offset(36, 34);

  final PublicProfileIdentity identity;

  @override
  Widget build(BuildContext context) {
    final elo = identity.elo;
    final initials = AthleteProfileAvatarInitials(
      initials: identity.initials,
      size: size,
    );
    const ring = _gap + 3.4;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            left: -ring,
            top: -ring,
            right: -ring,
            bottom: -ring,
            child: Center(
              child: SandRankAvatarFrame(
                frameId: identity.sandRankFrameId,
                size: size,
                child: Container(
                  padding: const EdgeInsets.all(_gap),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: PublicProfileStageColors.ground,
                  ),
                  child: ClipOval(
                    child: SizedBox.square(
                      dimension: size,
                      child: switch (identity.avatarUrl) {
                        final url? => CachedNetworkImage(
                            imageUrl: url,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => initials,
                          ),
                        null => initials,
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (elo != null)
            Positioned(
              left: _emblemOffset.dx,
              top: _emblemOffset.dy,
              child: Tooltip(
                message: 'Elo ${sandRankLabel(elo)}',
                child: SizedBox.square(
                  dimension: _emblemSize,
                  child: FittedBox(
                    child: SandRankEmblem(
                      rankCode: elo.rankCode,
                      division: elo.division,
                      size: SandRankEmblemSize.badge,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
