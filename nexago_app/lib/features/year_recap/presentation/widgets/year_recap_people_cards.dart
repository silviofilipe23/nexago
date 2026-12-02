import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../arenas/domain/booking_story.dart';
import '../../../athlete/domain/athlete_firestore_codes.dart';
import '../../domain/year_recap.dart';
import '../../domain/year_recap_slides.dart';
import 'year_recap_atoms.dart';

/// 06 · Parceria do ano: quem mais dividiu a quadra com o atleta.
class YearRecapPartnerCard extends StatelessWidget {
  const YearRecapPartnerCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final partner = bundle.recap.partner;
    if (partner == null) return const SizedBox.shrink();
    final palette = YearRecapPalette.of(BookingStoryTheme.sand);
    final person = bundle.personOf(partner.uid);
    const avatar = 104.0;
    const overlap = 26.0;
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        SizedBox(
          width: avatar * 2 - overlap,
          height: avatar,
          child: Stack(
            children: [
              YearRecapAvatar(person: bundle.me, size: avatar),
              Positioned(
                left: avatar - overlap,
                child: YearRecapAvatar(
                  person: person,
                  size: avatar,
                  hueIndex: 1,
                ),
              ),
            ],
          ),
        ),
        YearRecapKicker('PARCERIA DO ANO', color: palette.ink),
        YearRecapHeadline(
          yearRecapStackedName(person.name),
          color: palette.ink,
        ),
        YearRecapBody(
          'Ninguém dividiu mais a quadra com você em ${bundle.recap.year}.',
          color: palette.sub,
        ),
        Container(
          padding: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: YearRecapStat(
                  value: yearRecapNumber(partner.matches),
                  label: 'JOGOS EM DUPLA',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: YearRecapStat(
                  value: yearRecapNumber(partner.wins),
                  label: 'VITÓRIAS',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: YearRecapStat(
                  value: yearRecapNumber(partner.tournaments),
                  label: 'TORNEIOS',
                  palette: palette,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 07 · Rival do ano: quem o atleta mais enfrentou, jogo a jogo.
class YearRecapRivalCard extends StatelessWidget {
  const YearRecapRivalCard({super.key, required this.bundle});

  /// Bolinhas de resultado que cabem na linha; sobrando, ficam as últimas.
  static const int _maxResults = 6;

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final rival = bundle.recap.rival;
    if (rival == null) return const SizedBox.shrink();
    final palette = YearRecapPalette.of(
      BookingStoryTheme.night,
      accent: AppColors.live,
    );
    final person = bundle.personOf(rival.uid);
    final results = rival.results.length > _maxResults
        ? rival.results.sublist(rival.results.length - _maxResults)
        : rival.results;
    final (verdict, verdictColor) = rival.wins > rival.losses
        ? ('VANTAGEM SUA', AppColors.win)
        : rival.wins < rival.losses
            ? ('VANTAGEM DO OUTRO LADO', palette.accent)
            : ('TUDO IGUAL', palette.sub);
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            YearRecapAvatar(person: bundle.me, size: 96),
            Text(
              'VS',
              style: AppTypography.mono(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
                color: palette.accent,
              ),
            ),
            YearRecapAvatar(person: person, size: 96, hueIndex: 2),
          ],
        ),
        YearRecapKicker('RIVAL DO ANO', color: palette.accent),
        YearRecapHeadline(
          yearRecapStackedName(person.name),
          color: palette.ink,
          fontSize: 52,
        ),
        YearRecapBody(
          'Vocês se cruzaram '
          '${yearRecapCount(rival.matches, 'vez', 'vezes')} em '
          '${bundle.recap.year}. Clássico é clássico.',
          color: palette.sub,
        ),
        YearRecapCard(
          palette: palette,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              YearRecapStat(
                value: '${rival.wins}–${rival.losses}',
                label: verdict,
                palette: palette,
                labelColor: verdictColor,
                fontSize: 30,
              ),
              const Spacer(),
              for (var i = 0; i < results.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                _ResultDot(won: results[i], ink: palette.ink),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Vitória cheia em verde, derrota só o contorno: lê sem depender da cor.
class _ResultDot extends StatelessWidget {
  const _ResultDot({required this.won, required this.ink});

  final bool won;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: won ? AppColors.win : Colors.transparent,
        border: Border.all(
          color: won ? AppColors.win : ink.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: Text(
        won ? 'V' : 'D',
        style: AppTypography.mono(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          height: 1,
          color: won ? const Color(0xFF062514) : ink,
        ),
      ),
    );
  }
}

/// 08 · Evolução: ganho de rating no ano, nível, elo e pontos de ranking.
class YearRecapEvolutionCard extends StatelessWidget {
  const YearRecapEvolutionCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final evolution = bundle.recap.evolution;
    if (evolution == null) return const SizedBox.shrink();
    final palette = YearRecapPalette.of(BookingStoryTheme.night);
    final sport = yearRecapSportLabel(evolution.sportCode).toUpperCase();
    final levelFrom = evolution.levelFrom;
    final levelTo = evolution.levelTo;
    final rankFrom = evolution.sandRankFrom;
    final rankTo = evolution.sandRankTo;
    final points = evolution.rankingPoints;
    final rows = <(String, Widget)>[
      if (levelFrom != null && levelTo != null)
        (
          'NÍVEL',
          _Transition(
            from: AthleteFirestoreCodes.levelFirestoreToLabel(levelFrom),
            to: AthleteFirestoreCodes.levelFirestoreToLabel(levelTo),
            palette: palette,
          ),
        ),
      if (rankFrom != null && rankTo != null)
        ('ELO', _Transition(from: rankFrom, to: rankTo, palette: palette)),
      if (points != null)
        (
          'RANKING ${bundle.recap.year}',
          Text(
            '${yearRecapNumber(points)} pts',
            style: yearRecapRowValueStyle(palette.ink),
          ),
        ),
    ];
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        YearRecapKicker(
          sport.isEmpty ? 'SUA EVOLUÇÃO' : 'SUA EVOLUÇÃO · $sport',
          color: palette.accent,
        ),
        YearRecapHero(
          value: yearRecapSigned(evolution.delta),
          color: palette.ink,
          fontSize: 108,
          suffix: Padding(
            padding: const EdgeInsets.only(top: 52),
            child: Text(
              'PONTOS DE\nRATING',
              style: AppTypography.mono(
                fontSize: 9,
                fontWeight: FontWeight.w400,
                letterSpacing: 1.3,
                height: 1.5,
                color: palette.sub,
              ),
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 84,
              width: double.infinity,
              child: CustomPaint(
                painter: _SparklinePainter(
                  series: evolution.series,
                  line: AppColors.brand,
                  ink: palette.ink,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'INÍCIO · ${yearRecapNumber(evolution.ratingStart)}',
                  style: AppTypography.mono(
                    fontSize: 9,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 1.1,
                    color: palette.sub,
                  ),
                ),
                Text(
                  'HOJE · ${yearRecapNumber(evolution.ratingEnd)}',
                  style: AppTypography.mono(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: palette.accent,
                  ),
                ),
              ],
            ),
          ],
        ),
        if (rows.isNotEmpty)
          YearRecapCard(
            palette: palette,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < rows.length; i++)
                  YearRecapRow(
                    label: rows[i].$1,
                    value: rows[i].$2,
                    palette: palette,
                    last: i == rows.length - 1,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "Intermediário → Avançado".
class _Transition extends StatelessWidget {
  const _Transition({
    required this.from,
    required this.to,
    required this.palette,
  });

  final String from;
  final String to;
  final YearRecapPalette palette;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            from,
            style: yearRecapRowValueStyle(palette.sub, strong: false),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 13,
              color: palette.accent,
            ),
          ),
          Text(to, style: yearRecapRowValueStyle(palette.ink)),
        ],
      ),
    );
  }
}

/// Linha do rating ao longo do ano, com área preenchida e os dois extremos.
class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.series,
    required this.line,
    required this.ink,
  });

  static const double _inset = 6;

  final List<int> series;
  final Color line;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.length < 2) return;
    final lowest = series.reduce((a, b) => a < b ? a : b);
    final highest = series.reduce((a, b) => a > b ? a : b);
    final span = highest == lowest ? 1 : highest - lowest;
    final width = size.width - _inset * 2;
    final height = size.height - _inset * 2;
    final points = [
      for (var i = 0; i < series.length; i++)
        Offset(
          _inset + width * i / (series.length - 1),
          _inset + height * (1 - (series[i] - lowest) / span),
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    final area = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas
      ..drawPath(area, Paint()..color = line.withValues(alpha: 0.16))
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    final ring = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas
      ..drawCircle(points.first, 4, Paint()..color = AppColors.canvas)
      ..drawCircle(points.first, 4, ring)
      ..drawCircle(points.last, 5, Paint()..color = line)
      ..drawCircle(points.last, 5, ring);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.series != series || old.line != line || old.ink != ink;
}

/// 09 · Estilo de jogo: o "perfil" do ano e os três traços.
class YearRecapStyleCard extends StatelessWidget {
  const YearRecapStyleCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final palette = YearRecapPalette.of(BookingStoryTheme.ember);
    final style = bundle.recap.style;
    final traits = [
      ('CONSTÂNCIA', style.consistency),
      ('COMPETIÇÃO', style.competition),
      ('RESENHA', style.social),
    ];
    final strongest = traits.fold<int>(0, (a, t) => t.$2 > a ? t.$2 : a);
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        YearRecapKicker('SEU ESTILO EM ${bundle.recap.year}',
            color: palette.ink),
        YearRecapHeadline(
          yearRecapStyleTitle(style.code),
          color: palette.ink,
          fontSize: 66,
        ),
        YearRecapBody(yearRecapStyleBlurb(bundle.recap), color: palette.sub),
        YearRecapCard(
          palette: palette,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < traits.length; i++) ...[
                if (i > 0) const SizedBox(height: 11),
                Row(
                  children: [
                    SizedBox(
                      width: 86,
                      child: Text(
                        traits[i].$1,
                        style: AppTypography.mono(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 1.2,
                          color: palette.sub,
                        ),
                      ),
                    ),
                    Expanded(
                      child: YearRecapMeter(
                        percent: traits[i].$2,
                        color: traits[i].$2 == strongest
                            ? AppColors.brand
                            : palette.ink,
                        track: palette.ink.withValues(alpha: 0.16),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${traits[i].$2}',
                        textAlign: TextAlign.right,
                        style: AppTypography.mono(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 10 · Resumo final: o card único para postar.
class YearRecapSummaryCard extends StatelessWidget {
  const YearRecapSummaryCard({super.key, required this.bundle});

  /// A grade mostra no máximo duas linhas de três números.
  static const int _maxStats = 6;

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final palette = YearRecapPalette.of(BookingStoryTheme.night);
    final recap = bundle.recap;
    final me = bundle.me;
    final arena = recap.arena;
    final partner = recap.partner;
    final tournaments = recap.tournaments;
    final matches = recap.matches;
    final evolution = recap.evolution;
    final tag = [
      yearRecapStyleTag(recap.style.code),
      if (me.city.isNotEmpty) me.city.toUpperCase(),
    ].join(' · ');
    final stats = <(String, String, Color?)>[
      if (recap.time.hours > 0)
        ('${yearRecapNumber(recap.time.hours)}h', 'EM QUADRA', palette.accent),
      if (recap.time.daysPlayed > 0)
        (yearRecapNumber(recap.time.daysPlayed), 'DIAS DE JOGO', null),
      if (tournaments != null)
        (yearRecapNumber(tournaments.count), 'TORNEIOS', null),
      if (matches != null) (yearRecapNumber(matches.wins), 'VITÓRIAS', null),
      if (tournaments != null && tournaments.titles > 0)
        (yearRecapNumber(tournaments.titles), 'TÍTULOS', AppColors.pending),
      if (evolution != null)
        (yearRecapSigned(evolution.delta), 'DE RATING', null),
    ].take(_maxStats).toList();
    final rows = <(String, String)>[
      if (arena != null) ('ARENA DO ANO', arena.name),
      if (partner != null)
        ('PARCERIA DO ANO', bundle.personOf(partner.uid).name),
    ];
    return YearRecapArt(
      year: recap.year,
      palette: palette,
      footerLead: 'VEJA A SUA',
      children: [
        Row(
          children: [
            YearRecapAvatar(person: me, size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    me.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      height: 1.15,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: palette.accent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        YearRecapHeadline(
          'Meu ${recap.year}\nna areia.',
          color: palette.ink,
          fontSize: 40,
        ),
        for (var i = 0; i < stats.length; i += 3)
          Row(
            children: [
              for (var j = i; j < i + 3; j++) ...[
                if (j > i) const SizedBox(width: 8),
                Expanded(
                  child: j < stats.length
                      ? YearRecapCard(
                          palette: palette,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                          child: YearRecapStat(
                            value: stats[j].$1,
                            label: stats[j].$2,
                            palette: palette,
                            valueColor: stats[j].$3,
                            fontSize: 21,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        if (rows.isNotEmpty)
          YearRecapCard(
            palette: palette,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < rows.length; i++)
                  YearRecapRow(
                    label: rows[i].$1,
                    value: Text(
                      rows[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: yearRecapRowValueStyle(palette.ink),
                    ),
                    palette: palette,
                    last: i == rows.length - 1,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
