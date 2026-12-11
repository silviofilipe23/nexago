import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/arena_detail_play_logic.dart';
import '../../../domain/club_sessions_discovery_logic.dart';
import 'club_discovery_list_peek.dart';

const _fallbackArt = 'assets/images/sports/beach_tennis.webp';
const _scrim = Color(0xFF0E0E11);
const _onScrim = Color(0xFFF4F4F6);

/// Card de um clubinho na tela "Clubinhos abertos": foto da arena com vagas e
/// nome, quando, quadras, preço e "Entrar na lista". [roomy] é o do tablet:
/// foto mais alta, duração do jogo e quem já está na lista.
class ClubDiscoveryCard extends StatelessWidget {
  const ClubDiscoveryCard({
    super.key,
    required this.session,
    required this.now,
    this.coverUrl,
    this.joined = false,
    this.roomy = false,
  });

  final ArenaClubSession session;
  final DateTime now;
  final String? coverUrl;

  /// O atleta já está na lista (confirmado ou pagando).
  final bool joined;
  final bool roomy;

  void _open(BuildContext context) => context.pushNamed(
        AppRouteNames.clubSession,
        pathParameters: {'sessionId': session.id},
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final radius = BorderRadius.circular(20);
    return Material(
      key: Key('club-card-${session.id}'),
      color: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.onSurface.withValues(alpha: 0.1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Cover(session: session, coverUrl: coverUrl, roomy: roomy),
            _flexIf(
              roomy,
              Padding(
                padding: EdgeInsets.all(roomy ? 16 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Info(session: session, now: now, roomy: roomy),
                    if (roomy) ...[
                      const SizedBox(height: 12),
                      ClubDiscoveryListPeek(session: session),
                    ],
                    const SizedBox(height: 12),
                    _Footer(
                      session: session,
                      joined: joined,
                      roomy: roomy,
                      onOpen: () => _open(context),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// No tablet o corpo estica até a altura do par, com o rodapé embaixo.
Widget _flexIf(bool flex, Widget child) =>
    flex ? Expanded(child: child) : child;

class _Cover extends StatelessWidget {
  const _Cover({
    required this.session,
    required this.coverUrl,
    required this.roomy,
  });

  final ArenaClubSession session;
  final String? coverUrl;
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final url = coverUrl?.trim() ?? '';
    final fallback = Image.asset(_fallbackArt, fit: BoxFit.cover);
    final inset = roomy ? 12.0 : 10.0;
    return SizedBox(
      height: roomy ? 128 : 112,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (url.isEmpty)
            fallback
          else
            CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, __) => fallback,
              errorWidget: (_, __, ___) => fallback,
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  colors.surfaceCard,
                  _scrim.withValues(alpha: 0.4),
                  _scrim.withValues(alpha: 0.3),
                ],
              ),
            ),
          ),
          Positioned(
            top: inset,
            right: inset,
            child: _SpotsBadge(session: session, roomy: roomy),
          ),
          Positioned(
            left: roomy ? 16 : 12,
            right: roomy ? 16 : 12,
            bottom: roomy ? 10 : 8,
            child: Text(
              '${session.clubName} · ${session.arenaName}'.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.eyebrow.copyWith(
                fontSize: roomy ? 12 : 11,
                color: colors.brandText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotsBadge extends StatelessWidget {
  const _SpotsBadge({required this.session, required this.roomy});

  final ArenaClubSession session;
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final full = session.isFull;
    final few = clubSessionHasFewSpots(session);
    final (Color background, Color foreground) = full
        ? (_scrim.withValues(alpha: 0.8), _onScrim)
        : few
            ? (AppColors.brand, AppColors.black)
            : (const Color(0xFF064E3B), const Color(0xFFA7F3D0));
    final showDot = roomy && !full && !few;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.win,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            clubSessionSpotsLabel(session),
            style: AppTypography.monoMeta.copyWith(
              fontSize: 11,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: foreground,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.session, required this.now, required this.roomy});

  final ArenaClubSession session;
  final DateTime now;
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final muted =
        TextStyle(fontSize: 13, height: 1.35, color: colors.onSurfaceMuted);
    final courts = clubSessionCourtsLabel(session);
    final duration = clubSessionDurationLabel(session);
    final phoneLine = [
      if (courts != null) courts,
      clubSessionEnrolledLabel(session),
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          clubDiscoveryWhenLabel(session, now: now),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            height: 1.3,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
            color: colors.onSurface,
          ),
        ),
        SizedBox(height: roomy ? 8 : 4),
        if (!roomy)
          Text(phoneLine,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)
        else if (courts != null || duration != null)
          Row(
            children: [
              if (courts != null) ...[
                Icon(Icons.stadium_outlined,
                    size: 16, color: colors.onSurfaceMuted),
                const SizedBox(width: 4),
                Flexible(child: Text(courts, style: muted)),
              ],
              if (courts != null && duration != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child:
                      Text('•', style: muted.copyWith(color: colors.outline)),
                ),
              if (duration != null)
                Flexible(child: Text(duration, style: muted)),
            ],
          ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.session,
    required this.joined,
    required this.roomy,
    required this.onOpen,
  });

  final ArenaClubSession session;
  final bool joined;
  final bool roomy;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final price = Text(
      formatBRL(session.priceReais),
      style: AppTypography.monoMeta.copyWith(
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final perAthleteStyle =
        TextStyle(fontSize: 13, color: colors.onSurfaceMuted);

    return Container(
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(
            top: BorderSide(color: colors.outline.withValues(alpha: 0.3))),
      ),
      child: Row(
        children: [
          Expanded(
            child: roomy
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      price,
                      Text('por atleta', style: perAthleteStyle),
                    ],
                  )
                // Encolhe em vez de estourar com fonte grande na tela estreita.
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        price,
                        const SizedBox(width: 4),
                        Text('/ atleta', style: perAthleteStyle),
                      ],
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          _JoinButton(
              session: session, joined: joined, roomy: roomy, onOpen: onOpen),
        ],
      ),
    );
  }
}

class _JoinButton extends StatelessWidget {
  const _JoinButton({
    required this.session,
    required this.joined,
    required this.roomy,
    required this.onOpen,
  });

  final ArenaClubSession session;
  final bool joined;
  final bool roomy;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (String label, Color background, Color foreground) = joined
        ? ('Na lista ✓', const Color(0xFF064E3B), const Color(0xFFA7F3D0))
        : session.isFull
            ? ('Ver lista', colors.surfaceRaised, colors.onSurface)
            : ('Entrar na lista', AppColors.brand, AppColors.black);
    return FilledButton(
      onPressed: onOpen,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        elevation: 0,
        minimumSize: Size(0, roomy ? 40 : 36),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: const StadiumBorder(),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: roomy ? 14 : 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
