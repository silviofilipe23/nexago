import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_group_view.dart';
import '../../../domain/tournament_group_standings_logic.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../focus_palette.dart';
import 'focus_duo.dart';
import 'focus_pass.dart';

/// A classificação do grupo como uma pilha de fitas, com a do atleta puxada
/// para fora em laranja e o picote onde a vaga acaba.
///
/// Os números são os de [buildPoolStandingsGroups], o mesmo motor da tabela do
/// detalhe do torneio: o Focus não pode discordar do que se vê fora dele.
class FocusStandingsRibbons extends StatelessWidget {
  const FocusStandingsRibbons({
    super.key,
    required this.group,
    required this.playersOf,
    required this.cuts,
    this.nextRivalId,
  });

  final TournamentPoolStandingsGroup group;
  final List<TournamentMatchCardPlayerViewModel> Function(String teamId)
  playersOf;
  final List<FocusGroupCut> cuts;

  /// Quem o atleta enfrenta a seguir: a única dupla, fora a dele, com avatares
  /// coloridos.
  final String? nextRivalId;

  @override
  Widget build(BuildContext context) {
    // Vaga que a posição no grupo não explica (veio da comparação com os outros
    // grupos) ou que já está fechada: o número acende em verde.
    bool confirmed(TournamentPoolStandingsRow row) {
      if (!row.qualifies) return false;
      if (group.isComplete || cuts.isEmpty) return true;
      return cuts.any((c) => c.disputed && c.after == row.rank);
    }

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Classificação do ${group.poolLabel}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, row) in group.rows.indexed) ...[
            if (index > 0 && !cuts.any((c) => c.after == index))
              const SizedBox(height: 6),
            _Ribbon(
              key: ValueKey('focus-standing-${row.teamId}'),
              row: row,
              players: playersOf(row.teamId),
              isGames: group.isGames,
              confirmed: confirmed(row),
              tone: row.isAthleteTeam
                  ? FocusDuoTone.me
                  : row.teamId == nextRivalId
                  ? FocusDuoTone.rival
                  : FocusDuoTone.neutral,
            ),
            for (final cut in cuts)
              if (cut.after == index + 1) _Cut(cut: cut),
          ],
        ],
      ),
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({
    super.key,
    required this.row,
    required this.players,
    required this.isGames,
    required this.confirmed,
    required this.tone,
  });

  final TournamentPoolStandingsRow row;
  final List<TournamentMatchCardPlayerViewModel> players;
  final bool isGames;
  final bool confirmed;
  final FocusDuoTone tone;

  static const double _rankWidth = 38;

  /// Abaixo desta largura os avatares saem: o nome vale mais.
  static const double _compactBelow = 310;

  /// Até aqui "A & B" cabe numa linha da fita.
  static const int _oneLineMax = 15;

  @override
  Widget build(BuildContext context) {
    final mine = row.isAthleteTeam;
    final surface = mine ? AppColors.brand : AppColors.surfaceRaised;
    final foreground = mine ? AppColors.canvas : AppColors.onSurface;
    final muted = mine ? AppColors.canvas : AppColors.onSurfaceMuted;
    final names = _names();
    final sets = '${row.setsWon}–${row.setsLost}';
    final diff = row.pointsDiff;

    return Semantics(
      container: true,
      label: _spoken(names),
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: mine ? 12 : 28),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadii.lgAll,
            boxShadow: mine
                ? [
                    BoxShadow(
                      color: AppColors.canvas.withValues(alpha: 0.7),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) => ConstrainedBox(
              constraints: BoxConstraints(minHeight: mine ? 72 : 64),
              child: Padding(
                // A fita do atleta sai 16 px para cada lado; por dentro, as
                // colunas continuam alinhadas com as das outras.
                padding: EdgeInsets.only(left: mine ? 28 : 12, right: 16),
                child: Row(
                  children: [
                    SizedBox(
                      width: _rankWidth,
                      child: FocusBigNumber(
                        '${row.rank}',
                        height: 64,
                        style: TextStyle(
                          fontFamily: AppTypography.monoFontFamily,
                          fontSize: 60,
                          fontWeight: FontWeight.w800,
                          height: 64 / 60,
                          foreground: Paint()
                            ..style = PaintingStyle.stroke
                            ..strokeWidth = 1.5
                            ..color = confirmed && !mine
                                ? AppColors.win
                                : muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    if (constraints.maxWidth >= _compactBelow) ...[
                      FocusDuoAvatars(
                        players: players,
                        tone: tone,
                        surface: surface,
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Curto, encolhe um pouco com a letra grande do
                            // sistema; longo, um atleta por linha.
                            if (names.lines.length == 1)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  names.lines.single,
                                  maxLines: 1,
                                  style: _nameStyle(15, foreground),
                                ),
                              )
                            else
                              for (final line in names.lines)
                                Text(
                                  line,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _nameStyle(13, foreground),
                                ),
                            const SizedBox(height: 2),
                            Text(
                              mine ? 'você · sets $sets' : 'sets $sets',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.soraRegular(
                                fontSize: 12,
                                fontWeight: mine
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                height: 1.25,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          diff > 0
                              ? '+$diff'
                              : diff < 0
                              ? '\u2212${-diff}'
                              : '0',
                          maxLines: 1,
                          style: AppTypography.mono(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: foreground,
                          ),
                        ),
                        Text(
                          '${row.wins}V ${row.losses}D',
                          maxLines: 1,
                          style: AppTypography.mono(
                            fontSize: 12,
                            height: 1.3,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static TextStyle _nameStyle(double size, Color color) =>
      AppTypography.soraRegular(fontSize: size, height: 1.25, color: color);

  /// O elenco quando é uma dupla; em equipe de quatro (ou sem elenco), o nome
  /// que a classificação resolveu. Nomes longos ficam um por linha.
  ({List<String> lines, String spoken}) _names() {
    final roster = [
      for (final p in players)
        if (p.name.trim().isNotEmpty) p.name.trim(),
    ];
    final names = roster.length == 2 ? roster : row.displayName.split(' / ');
    if (names.length != 2) {
      // Nome de equipe: sem dois atletas para separar, encolhe numa linha.
      return (lines: [row.displayName], spoken: row.displayName);
    }
    final [a, b] = names;
    final joined = '$a & $b';
    return (
      lines: joined.length <= _oneLineMax ? [joined] : ['$a &', b],
      spoken: '$a e $b',
    );
  }

  String _spoken(({List<String> lines, String spoken}) names) {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    final unit = isGames ? 'games' : 'pontos';
    return [
      '${row.rank}º, ${names.spoken}${row.isAthleteTeam ? ', você' : ''}',
      count(row.wins, 'vitória', 'vitórias'),
      count(row.losses, 'derrota', 'derrotas'),
      'sets ${row.setsWon} a ${row.setsLost}',
      'saldo de $unit ${row.pointsDiff}, '
          '${row.gamesWon} feitos e ${row.gamesLost} tomados',
      if (confirmed) 'classificada',
    ].join(', ');
  }
}

/// O picote da vaga, de borda a borda: "- - avançam 2 - -".
class _Cut extends StatelessWidget {
  const _Cut({required this.cut});

  final FocusGroupCut cut;

  @override
  Widget build(BuildContext context) {
    const dash = Expanded(
      child: CustomPaint(
        size: Size(double.infinity, 2),
        painter: _DashLinePainter(),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 20),
        child: Row(
          children: [
            dash,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(
                cut.label,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  color: cut.disputed ? AppColors.pending : AppColors.win,
                ),
              ),
            ),
            dash,
          ],
        ),
      ),
    );
  }
}

class _DashLinePainter extends CustomPainter {
  const _DashLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 6.0;
    const gap = 4.0;
    final paint = Paint()
      ..color = FocusPalette.dash
      ..strokeWidth = 2;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      final end = x + dash;
      canvas.drawLine(
        Offset(x, y),
        Offset(end > size.width ? size.width : end, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashLinePainter old) => false;
}
