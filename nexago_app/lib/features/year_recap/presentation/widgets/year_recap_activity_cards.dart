import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../arenas/domain/booking_story.dart';
import '../../domain/year_recap.dart';
import '../../domain/year_recap_slides.dart';
import 'year_recap_atoms.dart';

const Color _gold = AppColors.pending;
const Color _silver = Color(0xFFD9DCE1);
const Color _bronze = Color(0xFFD08A4E);

/// 01 · Abertura: foto, nome e "Seu ano na areia."
class YearRecapOpeningCard extends StatelessWidget {
  const YearRecapOpeningCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final palette = YearRecapPalette.of(BookingStoryTheme.ember);
    final me = bundle.me;
    final identity = [
      me.name.toUpperCase(),
      if (me.city.isNotEmpty) me.city.toUpperCase(),
    ].join(' · ');
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        YearRecapAvatar(person: me, size: 88),
        YearRecapKicker(identity, color: palette.ink),
        YearRecapHeadline(
          'Seu ${bundle.recap.year}\nna areia.',
          color: palette.ink,
          fontSize: 62,
        ),
        YearRecapBody(
          'Um ano inteiro de quadra, contado em números. Vem ver o que você '
          'fez.',
          color: palette.sub,
        ),
      ],
    );
  }
}

/// 02 · Tempo em quadra: horas no ano e barras por mês.
class YearRecapTimeCard extends StatelessWidget {
  const YearRecapTimeCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final palette = YearRecapPalette.of(BookingStoryTheme.night);
    final time = bundle.recap.time;
    final peak = time.peakMonth;
    // Sem reserva no ano (só torneio), o herói passa a ser os dias de jogo.
    final byHours = time.hours > 0;
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        YearRecapKicker(
          byHours ? 'TEMPO EM QUADRA' : 'DIAS DE JOGO',
          color: palette.accent,
        ),
        YearRecapHero(
          value: yearRecapNumber(byHours ? time.hours : time.daysPlayed),
          color: palette.ink,
          suffix: byHours
              ? Text(
                  'h',
                  style: AppTypography.soraRegular(
                    fontSize: 56,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: AppColors.brand,
                  ),
                )
              : null,
        ),
        YearRecapBody(
          byHours
              ? 'de areia no pé, em '
                  '${yearRecapCount(time.daysPlayed, 'dia', 'dias')} de jogo.'
              : 'em quadra ao longo de ${bundle.recap.year}.',
          color: palette.sub,
        ),
        if (byHours)
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: palette.divider)),
            ),
            child: YearRecapBars(
              values: time.hoursByMonth,
              labels: kYearRecapMonthInitials,
              palette: palette,
            ),
          ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (time.bookings > 0)
              YearRecapChip(
                yearRecapCount(time.bookings, 'RESERVA', 'RESERVAS'),
                color: palette.ink,
              ),
            if (time.peladas > 0)
              YearRecapChip(
                yearRecapCount(time.peladas, 'PELADA', 'PELADAS'),
                color: palette.ink,
              ),
            if (time.classes > 0)
              YearRecapChip(
                yearRecapCount(time.classes, 'AULA', 'AULAS'),
                color: palette.ink,
              ),
            if (peak != null)
              YearRecapChip(
                '${yearRecapMonthName(peak)} FOI O AUGE',
                color: palette.accent,
              ),
          ],
        ),
      ],
    );
  }
}

/// 03 · Arena do ano: a mais visitada, dia e horário favoritos.
class YearRecapArenaCard extends StatelessWidget {
  const YearRecapArenaCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final arena = bundle.recap.arena;
    if (arena == null) return const SizedBox.shrink();
    final palette = YearRecapPalette.of(BookingStoryTheme.sand);
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        YearRecapKicker('SUA ARENA DO ANO', color: palette.ink),
        YearRecapHeadline(arena.name, color: palette.ink, fontSize: 48),
        Row(
          children: [
            Icon(Icons.place_outlined, size: 14, color: palette.sub),
            const SizedBox(width: 6),
            Text(
              yearRecapCount(arena.visits, 'visita', 'visitas'),
              style: yearRecapRowValueStyle(palette.ink),
            ),
          ],
        ),
        YearRecapCard(
          palette: palette,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              YearRecapBars(
                values: arena.weekdayCounts,
                labels: kYearRecapWeekdayShort,
                palette: palette,
                barHeight: 40,
                gap: 6,
              ),
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: palette.divider)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: YearRecapStat(
                        value: yearRecapWeekdayName(arena.topWeekday),
                        label: 'SEU DIA DE JOGO',
                        palette: palette,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: YearRecapStat(
                        value: '${arena.topHour}h',
                        label: 'SEU HORÁRIO',
                        palette: palette,
                        fontSize: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (arena.otherArenas > 0)
          YearRecapBody(
            'Você também jogou em '
            '${yearRecapCount(arena.otherArenas, 'outra arena', 'outras arenas')}'
            ' este ano.',
            color: palette.sub,
          ),
      ],
    );
  }
}

/// 04 · Torneios: total, cidades, títulos, pódios e os destaques.
class YearRecapTournamentsCard extends StatelessWidget {
  const YearRecapTournamentsCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  static Color _medal(int? placement, Color fallback) => switch (placement) {
        1 => _gold,
        2 => _silver,
        3 => _bronze,
        _ => fallback,
      };

  @override
  Widget build(BuildContext context) {
    final tournaments = bundle.recap.tournaments;
    if (tournaments == null) return const SizedBox.shrink();
    final palette = YearRecapPalette.of(BookingStoryTheme.ember);
    final sports = tournaments.sportCodes
        .map(yearRecapSportLabel)
        .where((label) => label.isNotEmpty)
        .map((label) => label.toUpperCase())
        .join(' · ');
    final highlights = tournaments.highlights;
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        YearRecapKicker('TORNEIOS DISPUTADOS', color: palette.ink),
        YearRecapHero(
          value: yearRecapNumber(tournaments.count),
          color: palette.ink,
          fontSize: 150,
          suffix: tournaments.cities > 0
              ? Padding(
                  padding: const EdgeInsets.only(top: 70),
                  child: Text(
                    'em ${yearRecapCount(tournaments.cities, 'cidade', 'cidades')}',
                    style: AppTypography.soraRegular(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: palette.ink,
                    ),
                  ),
                )
              : null,
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (tournaments.titles > 0)
              YearRecapChip(
                yearRecapCount(tournaments.titles, 'TÍTULO', 'TÍTULOS'),
                color: _gold,
                filled: true,
              ),
            if (tournaments.podiums > 0)
              YearRecapChip(
                yearRecapCount(tournaments.podiums, 'PÓDIO', 'PÓDIOS'),
                color: _silver,
                filled: true,
              ),
            if (sports.isNotEmpty) YearRecapChip(sports, color: palette.ink),
          ],
        ),
        if (highlights.isNotEmpty)
          YearRecapCard(
            palette: palette,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < highlights.length; i++)
                  _HighlightRow(
                    highlight: highlights[i],
                    palette: palette,
                    medal: _medal(highlights[i].placement, palette.sub),
                    last: i == highlights.length - 1,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({
    required this.highlight,
    required this.palette,
    required this.medal,
    required this.last,
  });

  final YearRecapTournamentHighlight highlight;
  final YearRecapPalette palette;
  final Color medal;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final placement = highlight.placement;
    final month = highlight.month;
    final where = [
      if (highlight.city.isNotEmpty) highlight.city.toUpperCase(),
      if (month != null) yearRecapMonthShort(month),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border:
            last ? null : Border(bottom: BorderSide(color: palette.cardBorder)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              placement == null ? '·' : '$placementº',
              style: AppTypography.mono(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: medal,
              ),
            ),
          ),
          Expanded(
            child: Text(
              highlight.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: yearRecapRowValueStyle(palette.ink),
            ),
          ),
          if (where.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              where,
              style: AppTypography.mono(
                fontSize: 8.5,
                fontWeight: FontWeight.w400,
                letterSpacing: 1.1,
                color: palette.sub,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 05 · Partidas: vitórias, aproveitamento, sequência, sets e pontos.
class YearRecapMatchesCard extends StatelessWidget {
  const YearRecapMatchesCard({super.key, required this.bundle});

  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    final matches = bundle.recap.matches;
    if (matches == null) return const SizedBox.shrink();
    final palette = YearRecapPalette.of(
      BookingStoryTheme.night,
      accent: AppColors.win,
    );
    final set = matches.tightestSet;
    final stats = [
      (yearRecapNumber(matches.bestStreak), 'VITÓRIAS SEGUIDAS'),
      if (matches.setsWon > 0)
        (yearRecapNumber(matches.setsWon), 'SETS VENCIDOS'),
      if (matches.pointsFor > 0)
        (yearRecapNumber(matches.pointsFor), 'PONTOS MARCADOS'),
      if (set != null) ('${set.mine}–${set.theirs}', 'SET MAIS SUADO'),
    ];
    return YearRecapArt(
      year: bundle.recap.year,
      palette: palette,
      children: [
        YearRecapKicker('PARTIDAS DE TORNEIO', color: palette.accent),
        YearRecapHero(
          value: yearRecapNumber(matches.wins),
          color: palette.ink,
          suffix: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              matches.wins == 1 ? 'vitória' : 'vitórias',
              style: AppTypography.soraRegular(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: palette.accent,
              ),
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            YearRecapMeter(
              percent: matches.winRate,
              color: palette.accent,
              track: palette.track,
              height: 10,
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${matches.wins} V · ${matches.winRate}%',
                  style: AppTypography.mono(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: palette.accent,
                  ),
                ),
                Text(
                  '${matches.losses} D',
                  style: AppTypography.mono(
                    fontSize: 9,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 1.2,
                    color: palette.sub,
                  ),
                ),
              ],
            ),
          ],
        ),
        // Grade de duas colunas: sem GridView, a arte não rola nem mede sozinha.
        for (var i = 0; i < stats.length; i += 2)
          Row(
            children: [
              for (var j = i; j < i + 2; j++) ...[
                if (j > i) const SizedBox(width: 8),
                Expanded(
                  child: j < stats.length
                      ? YearRecapCard(
                          palette: palette,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: YearRecapStat(
                            value: stats[j].$1,
                            label: stats[j].$2,
                            palette: palette,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
      ],
    );
  }
}
