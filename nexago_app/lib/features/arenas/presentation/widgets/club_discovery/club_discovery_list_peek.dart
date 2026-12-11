import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../domain/arena_club_providers.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/club_sessions_discovery_logic.dart';

const _maxFaces = 3;
const _faceSize = 28.0;
const _faceOverlap = 8.0;

/// "Quem já está na lista" do card no tablet: até 3 rostos e "12/24 atletas
/// na lista". Sem a lista (carregando ou falhou), só o texto.
class ClubDiscoveryListPeek extends ConsumerWidget {
  const ClubDiscoveryListPeek({super.key, required this.session});

  final ArenaClubSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final participants =
        ref.watch(clubSessionParticipantsProvider(session.id)).valueOrNull ??
            const <ClubParticipant>[];
    final faces = clubListFaces(participants, max: _maxFaces);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          if (faces.isNotEmpty) ...[
            SizedBox(
              width:
                  _faceSize + (faces.length - 1) * (_faceSize - _faceOverlap),
              height: _faceSize,
              child: Stack(
                children: [
                  for (var i = 0; i < faces.length; i++)
                    Positioned(
                      left: i * (_faceSize - _faceOverlap),
                      child: _Face(participant: faces[i]),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              clubSessionListLabel(session),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: colors.onSurfaceMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.participant});

  final ClubParticipant participant;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final url = participant.athletePhotoUrl?.trim() ?? '';
    final name = participant.athleteName.trim();
    final initial = Center(
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        ),
      ),
    );
    return Container(
      width: _faceSize,
      height: _faceSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceSheet,
        border: Border.all(color: colors.surfaceRaised, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isEmpty
          ? initial
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorWidget: (_, __, ___) => initial,
            ),
    );
  }
}
