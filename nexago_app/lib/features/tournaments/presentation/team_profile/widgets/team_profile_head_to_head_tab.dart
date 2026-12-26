import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/time/nexago_event_timezone.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import '../../../domain/team_profile/team_public_profile_models.dart';
import 'team_profile_palette.dart';
import 'team_profile_section_parts.dart';

/// Confrontos: contra quantos a equipe leva vantagem e o placar com cada um.
class TeamProfileHeadToHeadTab extends StatelessWidget {
  const TeamProfileHeadToHeadTab({super.key, required this.history});

  final TeamProfileHistoryView history;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      kTeamProfileGutter,
      14,
      kTeamProfileGutter,
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _sections(),
    ),
  );

  List<Widget> _sections() {
    if (history.isLoading) {
      return const [TeamProfileRowsSkeleton(count: 5)];
    }
    if (!history.isReady) {
      return const [TeamProfileNote(TeamProfileNote.historyFailed)];
    }
    final entries = history.headToHead;
    if (entries.isEmpty) {
      return const [TeamProfileNote('Ainda não há confrontos registrados.')];
    }
    final balance = buildTeamHeadToHeadBalance(entries);
    return [
      TeamProfileSectionTitle(
        balance.opponents == 1
            ? 'Saldo contra 1 adversário'
            : 'Saldo contra ${balance.opponents} adversários',
      ),
      const SizedBox(height: 8),
      _BalanceBar(balance: balance),
      const SizedBox(height: 14),
      for (final (i, entry) in entries.indexed)
        _OpponentRow(entry: entry, isFirst: i == 0),
    ];
  }
}

/// Na frente, empatados e atrás, cada um com a largura da sua parte.
class _BalanceBar extends StatelessWidget {
  const _BalanceBar({required this.balance});

  static const double _gap = 6;

  /// Cabe "empatados" mesmo quando a parte é pequena.
  static const double _minWidth = 78;

  final TeamHeadToHeadBalance balance;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    final parts = [
      (count: balance.ahead, label: 'na frente', color: palette.win),
      (
        count: balance.tied,
        label: balance.tied == 1 ? 'empatado' : 'empatados',
        color: palette.softInk,
      ),
      (count: balance.behind, label: 'atrás', color: palette.loss),
    ].where((part) => part.count > 0).toList();

    return LayoutBuilder(
      builder: (_, constraints) {
        final widths = _widths([
          for (final part in parts) part.count,
        ], constraints.maxWidth - _gap * (parts.length - 1));
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, part) in parts.indexed) ...[
              if (i > 0) const SizedBox(width: _gap),
              SizedBox(
                width: widths[i],
                child: Semantics(
                  container: true,
                  label: '${part.count} ${part.label}',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${part.count}',
                        style: AppTypography.mono(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2,
                          height: 46 / 40,
                          color: part.color,
                        ),
                      ),
                      SizedBox(
                        height: 8,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: part.color,
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      TeamProfileSupportText(part.label, maxLines: 1),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  /// Proporcional à contagem, com um mínimo: quem fica abaixo dele leva o
  /// mínimo e os outros dividem o que sobra.
  static List<double> _widths(List<int> counts, double available) {
    final pinned = <int>{};
    while (true) {
      final free = available - pinned.length * _minWidth;
      final total = [
        for (final (i, count) in counts.indexed)
          if (!pinned.contains(i)) count,
      ].fold(0, (sum, count) => sum + count);
      double share(int i) => free * counts[i] / total;
      final narrow = [
        for (var i = 0; i < counts.length; i++)
          if (!pinned.contains(i) && share(i) < _minWidth) i,
      ];
      if (narrow.isEmpty || pinned.length + narrow.length == counts.length) {
        return [
          for (var i = 0; i < counts.length; i++)
            pinned.contains(i) ? _minWidth : math.max(0, share(i)),
        ];
      }
      pinned.addAll(narrow);
    }
  }
}

class _OpponentRow extends StatelessWidget {
  const _OpponentRow({required this.entry, required this.isFirst});

  final TeamHeadToHeadEntry entry;

  /// A primeira linha explica o que é a data; as outras só a repetem.
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    final total = entry.totalMatches;
    final playedAt = entry.lastPlayedAt;
    final date = playedAt == null
        ? null
        : DateFormat(
            'dd/MM/yyyy',
            'pt_BR',
          ).format(toNexagoEventLocal(playedAt));
    final count = total == 1 ? '1 confronto' : '$total confrontos';

    return Semantics(
      container: true,
      label: [
        entry.opponentLabel,
        count,
        if (date != null) 'último em $date',
        '${entry.wins} vitórias e ${entry.losses} derrotas',
      ].join(', '),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.opponentLabel,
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
                  const SizedBox(height: 2),
                  TeamProfileSupportText(
                    [
                      count,
                      if (date != null) isFirst ? 'último $date' : date,
                    ].join(' · '),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _tally('${entry.wins}V', entry.wins, palette.win, palette),
                    const SizedBox(width: 10),
                    _tally(
                      '${entry.losses}D',
                      entry.losses,
                      palette.loss,
                      palette,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _Pips(wins: entry.wins, losses: entry.losses),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Widget _tally(
    String text,
    int count,
    Color color,
    TeamProfilePalette palette,
  ) => Text(
    text,
    style: AppTypography.mono(
      fontSize: 21,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
      height: 24 / 21,
      color: count > 0 ? color : palette.muted,
    ),
  );
}

/// Um tracinho por jogo; com muitos jogos, uma barra dividida.
class _Pips extends StatelessWidget {
  const _Pips({required this.wins, required this.losses});

  static const int _maxPips = 6;
  static const double _pip = 14;
  static const double _gap = 3;

  final int wins;
  final int losses;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    final total = wins + losses;
    if (total == 0) return const SizedBox(height: 4);
    final segments = total <= _maxPips
        ? [
            for (var i = 0; i < total; i++)
              (width: _pip, color: i < wins ? palette.win : palette.loss),
          ]
        : [
            for (final (count, color) in [
              (wins, palette.win),
              (losses, palette.loss),
            ])
              if (count > 0)
                (width: _maxPips * _pip * count / total, color: color),
          ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, segment) in segments.indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          SizedBox(
            width: segment.width,
            height: 4,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: segment.color,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
