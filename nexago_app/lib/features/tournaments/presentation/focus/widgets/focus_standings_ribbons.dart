import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_group_view.dart';
import '../../../domain/tournament_group_standings_logic.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../focus_bottom_clearance.dart';
import '../focus_palette.dart';
import 'focus_duo.dart';
import 'focus_pass.dart';

/// A classificação do grupo como uma pilha de fitas, com a do atleta puxada
/// para fora em laranja e o picote onde a vaga acaba.
///
/// Tocar numa fita a abre no lugar, com o que não cabe nela fechada.
///
/// Os números são os de [buildPoolStandingsGroups], o mesmo motor da tabela do
/// detalhe do torneio: o Focus não pode discordar do que se vê fora dele.
class FocusStandingsRibbons extends StatelessWidget {
  const FocusStandingsRibbons({
    super.key,
    required this.group,
    required this.playersOf,
    required this.cuts,
    required this.onToggle,
    this.openTeamId,
    this.nextRivalId,
  });

  final TournamentPoolStandingsGroup group;
  final List<TournamentMatchCardPlayerViewModel> Function(String teamId)
  playersOf;
  final List<FocusGroupCut> cuts;

  /// A dupla com o detalhe aberto; `null` = todas fechadas.
  final String? openTeamId;
  final ValueChanged<String> onToggle;

  /// Quem o atleta enfrenta a seguir: a única dupla, fora a dele, com avatares
  /// coloridos.
  final String? nextRivalId;

  @override
  Widget build(BuildContext context) {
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
              confirmed: focusGroupSlotConfirmed(group, row, cuts),
              open: row.teamId == openTeamId,
              onTap: () => onToggle(row.teamId),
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

class _Ribbon extends StatefulWidget {
  const _Ribbon({
    super.key,
    required this.row,
    required this.players,
    required this.isGames,
    required this.confirmed,
    required this.open,
    required this.onTap,
    required this.tone,
  });

  final TournamentPoolStandingsRow row;
  final List<TournamentMatchCardPlayerViewModel> players;
  final bool isGames;
  final bool confirmed;
  final bool open;
  final VoidCallback onTap;
  final FocusDuoTone tone;

  @override
  State<_Ribbon> createState() => _RibbonState();
}

class _RibbonState extends State<_Ribbon> {
  /// O toque pediu para ver o detalhe. A fita aberta também muda de altura com
  /// placar novo, e aí a lista não pode andar sozinha.
  bool _revealOnEnd = false;

  TournamentPoolStandingsRow get row => widget.row;
  bool get isGames => widget.isGames;
  bool get confirmed => widget.confirmed;
  bool get open => widget.open;

  static const double _rankWidth = 38;

  /// Abaixo desta largura os avatares saem: o nome vale mais.
  static const double _compactBelow = 310;

  @override
  Widget build(BuildContext context) {
    final mine = row.isAthleteTeam;
    final surface = mine ? AppColors.brand : AppColors.surfaceRaised;
    final foreground = mine ? AppColors.canvas : AppColors.onSurface;
    final muted = mine ? AppColors.canvas : AppColors.onSurfaceMuted;
    final names = _names();
    final sets = '${row.setsWon}–${row.setsLost}';
    final diff = row.pointsDiff;
    final still = MediaQuery.disableAnimationsOf(context);
    void toggle() {
      widget.onTap();
      _revealOnEnd = !still && !open;
      // Sem animação a fita já nasce do tamanho final no próximo frame.
      if (still && !open) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(context));
      }
    }

    return Semantics(
      container: true,
      button: true,
      expanded: open,
      label: _spoken(names),
      onTap: toggle,
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: mine ? 12 : 28),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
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
            child: _grow(
              still: still,
              onEnd: () {
                if (_revealOnEnd && open) _reveal(context);
                _revealOnEnd = false;
              },
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(minHeight: mine ? 72 : 64),
                      child: Padding(
                        // A fita do atleta sai 16 px para cada lado; por dentro, as
                        // colunas continuam alinhadas com as das outras.
                        padding: EdgeInsets.only(
                          left: mine ? 28 : 12,
                          right: 8,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: _rankWidth,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  FocusBigNumber(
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
                                  if (confirmed)
                                    Positioned(
                                      right: -4,
                                      bottom: 4,
                                      child: _ConfirmedMark(mine: mine),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            if (constraints.maxWidth >= _compactBelow) ...[
                              FocusDuoAvatars(
                                players: widget.players,
                                tone: widget.tone,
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
                                    // Aberta, a fita mostra o nome inteiro.
                                    if (open)
                                      for (final line in names.lines)
                                        Text(
                                          // O "&" não fica sozinho numa linha.
                                          line.replaceAll(' &', '\u00A0&'),
                                          style: _nameStyle(
                                            names.lines.length == 1 ? 15 : 13,
                                            foreground,
                                          ),
                                        )
                                    else if (names.lines.length == 1)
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
                            const SizedBox(width: 2),
                            AnimatedRotation(
                              turns: open ? 0.5 : 0,
                              duration: still ? Duration.zero : AppMotion.base,
                              curve: AppMotion.curve,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (open)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          (mine ? 28 : 12) + _rankWidth + AppSpacing.md,
                          0,
                          AppSpacing.lg,
                          AppSpacing.md,
                        ),
                        child: _detail(foreground, muted),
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

  /// Rola até a fita aberta sair de trás da pílula e do dock: sem isso, tocar na
  /// última fita visível parece não fazer nada.
  static void _reveal(BuildContext context) {
    if (!context.mounted) return;
    final scrollable = Scrollable.maybeOf(context);
    final box = context.findRenderObject();
    final viewport = scrollable?.context.findRenderObject();
    if (scrollable == null || box is! RenderBox || viewport is! RenderBox) {
      return;
    }
    final position = scrollable.position;
    final bottom = box
        .localToGlobal(Offset(0, box.size.height), ancestor: viewport)
        .dy;
    final hidden =
        bottom - (viewport.size.height - focusBottomClearance(context));
    if (hidden <= 0) return;
    final target = (position.pixels + hidden).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      position.animateTo(
        target,
        duration: AppMotion.base,
        curve: AppMotion.curve,
      );
    }
  }

  /// O que a tabela do detalhe do torneio tem e a fita fechada não mostra.
  Widget _detail(Color foreground, Color muted) {
    Widget item(String label, String value) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: TextStyle(color: muted, fontWeight: FontWeight.w500),
          ),
          TextSpan(text: value),
        ],
      ),
      style: AppTypography.mono(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        height: 1.4,
        color: foreground,
      ),
    );
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        item(isGames ? 'GAMES' : 'PONTOS', '${row.gamesWon}–${row.gamesLost}'),
        item('PTS', '${row.points}'),
      ],
    );
  }

  static Widget _grow({
    required bool still,
    required VoidCallback onEnd,
    required Widget child,
  }) => still
      ? child
      : AnimatedSize(
          duration: AppMotion.base,
          curve: AppMotion.curve,
          alignment: Alignment.topCenter,
          onEnd: onEnd,
          child: child,
        );

  static TextStyle _nameStyle(double size, Color color) =>
      AppTypography.soraRegular(fontSize: size, height: 1.25, color: color);

  /// O elenco quando é uma dupla; em equipe de quatro (ou sem elenco), o nome
  /// que a classificação resolveu. Nomes longos ficam um por linha.
  ({List<String> lines, String spoken}) _names() {
    final roster = [
      for (final p in widget.players)
        if (p.name.trim().isNotEmpty) p.name.trim(),
    ];
    final names = roster.length == 2 ? roster : row.displayName.split(' / ');
    if (names.length != 2) {
      // Nome de equipe: sem dois atletas para separar, encolhe numa linha.
      return (lines: [row.displayName], spoken: row.displayName);
    }
    final [a, b] = names;
    return (
      // Na fita aberta o nome quebra; um inseparável o partiria no meio.
      lines: [
        for (final line in focusNameLines(a, b)) line.replaceAll('\u00A0', ' '),
      ],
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
      '${count(row.points, 'ponto', 'pontos')} na classificação',
      if (confirmed) 'classificada',
    ].join(', ');
  }
}

/// O check da vaga confirmada, no canto do número: a cor sozinha não diz nada a
/// quem não a distingue, e na fita laranja nem aparece.
class _ConfirmedMark extends StatelessWidget {
  const _ConfirmedMark({required this.mine});

  final bool mine;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: mine ? AppColors.canvas : AppColors.win,
      shape: BoxShape.circle,
      border: Border.all(
        color: mine ? AppColors.brand : AppColors.surfaceRaised,
        width: 2,
        strokeAlign: BorderSide.strokeAlignOutside,
      ),
    ),
    child: SizedBox.square(
      dimension: 16,
      child: Icon(
        Icons.check_rounded,
        size: 12,
        color: mine ? AppColors.brand : AppColors.canvas,
      ),
    ),
  );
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
