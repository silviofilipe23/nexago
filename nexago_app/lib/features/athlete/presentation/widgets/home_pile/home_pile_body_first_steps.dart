import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/sports/sport_catalog.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../home_banners/domain/home_banner.dart';
import '../../../../home_banners/presentation/home_banner_navigation.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_body_court.dart';
import 'home_pile_body_layout.dart';
import 'home_pile_body_pending.dart';
import 'home_pile_body_photo.dart';
import 'home_pile_body_plan.dart';
import 'home_pile_body_style.dart';

/// Miolos da conta nova: a primeira reserva, o primeiro torneio e a novidade.

HomePileBodyPlan homePileFirstReservePlan(
  HomePileBodyContext body, {
  required String viewerInitials,
}) {
  final ink = body.ink;
  return HomePileBodyPlan(
    ink: ink,
    slots: [
      body.title(
        'Reserve sua primeira quadra',
        color: ink.text,
        height: 90,
        minHeight: 44,
        maxHeight: 96,
      ),
      body.paragraph(
        'Escolha a arena, o dia e a hora.',
        15,
        ink.muted,
        maxLines: 1,
        gap: 6,
        drop: 2,
      ),
      HomePileSlot(
        height: 104,
        minHeight: 76,
        maxHeight: 132,
        gap: 10,
        drop: 1,
        inset: kHomePileActionInset + 2,
        child: HomePileCourt(
          spots: [
            HomePileCourtSpot.viewer(viewerInitials),
            const HomePileCourtSpot.open(),
            const HomePileCourtSpot.open(),
            const HomePileCourtSpot.open(),
          ],
          lineColor: ink.text,
          playerColor: AppColors.win,
          viewerColor: ink.text,
        ),
      ),
    ],
  );
}

HomePileBodyPlan homePileFirstTournamentPlan(
  HomePileFirstTournamentCard card,
  HomePileBodyContext body,
) {
  final tournament = card.tournament;
  final ink = HomePileInk.onPhoto(AppColors.brand);
  final when = tournament == null
      ? 'Veja os torneios e escolha o seu primeiro.'
      : homePileJoined([
          SportCatalog.labelOf(tournament.sport),
          tournament.dateLabel,
        ]);
  return HomePileBodyPlan(
    ink: ink,
    backdrop: HomePilePhoto(
      asset: HomePilePhotoAsset.trophy,
      coverUrl: tournament?.imageUrl,
      surface: body.palette.surface,
      base: const Color(0xFF0E0806),
      solidFrom: 0.6,
      alignment: const Alignment(0, -0.6),
    ),
    slots: [
      homePilePhotoWindow,
      body.title(
        tournament?.name ?? 'Jogue seu primeiro torneio',
        color: ink.text,
        height: 74,
        minHeight: 32,
        maxHeight: 84,
        maxSize: 34,
      ),
      body.paragraph(when, 15, ink.muted, maxLines: 1, gap: 4, drop: 3),
      if (tournament != null)
        body.line(
          'Inscrições abertas',
          14,
          HomePileInk.lighten(AppColors.win),
          gap: 2,
          drop: 2,
        ),
    ],
  );
}

HomePileBodyPlan homePileNewsPlan(
  HomePileNewsCard card,
  HomePileBodyContext body, {
  required String viewerInitials,
}) {
  final ink = body.ink;
  final banner = card.banner;
  return HomePileBodyPlan(
    ink: ink,
    slots: [
      HomePileSlot(
        height: 140,
        minHeight: 64,
        maxHeight: 176,
        drop: 1,
        inset: kHomePileActionInset + 2,
        child: _NewsArt(
          banner: banner,
          viewerInitials: viewerInitials,
          ink: ink,
          color: body.palette.accent,
        ),
      ),
      body.title(
        banner.title,
        color: ink.text,
        height: 40,
        minHeight: 32,
        maxHeight: 72,
        maxSize: 30,
        gap: 8,
      ),
      body.paragraph(banner.description, 15, ink.muted, gap: 4, drop: 2),
    ],
  );
}

/// A imagem do backoffice ou, sem ela, você no meio de quem está por perto.
class _NewsArt extends StatelessWidget {
  const _NewsArt({
    required this.banner,
    required this.viewerInitials,
    required this.ink,
    required this.color,
  });

  final HomeBanner banner;
  final String viewerInitials;
  final HomePileInk ink;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final url = banner.imageUrl?.trim() ?? '';
    if (url.isEmpty) return _drawing();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          width: double.infinity,
          memCacheWidth: 900,
          placeholder: (_, _) => ColoredBox(color: ink.faint(0.08)),
          errorWidget: (_, _, _) => _drawing(),
        ),
      ),
    );
  }

  Widget _drawing() => ExcludeSemantics(
    child: CustomPaint(
      painter: _RipplesPainter(color: color, line: ink.faint(0.22)),
      child: Center(
        child: FractionallySizedBox(
          heightFactor: 0.33,
          child: AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ink.text,
                shape: BoxShape.circle,
              ),
              child: FractionallySizedBox(
                widthFactor: 0.56,
                heightFactor: 0.56,
                child: FittedBox(child: _center()),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _center() {
    final foreground = homePileOn(ink.text);
    // Só o Bora Jogar fala de gente por perto; as outras mostram o assunto.
    final showsViewer =
        banner.destination == HomeBannerDestination.boraJogar &&
        viewerInitials.isNotEmpty;
    return showsViewer
        ? Text(
            viewerInitials,
            textScaler: TextScaler.noScaling,
            style: homePileText(15, foreground, weight: FontWeight.w800),
          )
        : Icon(homeBannerIcon(banner.destination), size: 24, color: foreground);
  }
}

class _RipplesPainter extends CustomPainter {
  const _RipplesPainter({required this.color, required this.line});

  final Color color;
  final Color line;

  /// (volta, ângulo em graus, raio) dos pontos em volta.
  static const _dots = [
    (0.52, -150.0, 7.0),
    (0.52, 20.0, 9.0),
    (0.86, -28.0, 6.0),
    (0.86, 158.0, 10.0),
    (1.3, -166.0, 7.0),
    (1.3, 10.0, 8.0),
  ];

  /// Meia altura do desenho aprovado, para os raios.
  static const _drawnUnit = 75.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = size.height / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = line;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    for (final turn in const [0.52, 0.86, 1.3]) {
      canvas.drawCircle(center, unit * turn, ring);
    }
    for (final (turn, degrees, radius) in _dots) {
      final angle = degrees * math.pi / 180;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * unit * turn,
        radius * unit / _drawnUnit,
        Paint()..color = color,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RipplesPainter old) =>
      old.color != color || old.line != line;
}
