import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_live_board.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../focus_palette.dart';
import 'focus_duo.dart';
import 'focus_glyph.dart';
import 'focus_pass.dart';

/// O passe em quadra: o placar da partida do atleta, com ele em cima.
class FocusLivePass extends StatefulWidget {
  const FocusLivePass({
    super.key,
    required this.view,
    required this.card,
    required this.board,
    required this.kicker,
    required this.minHeight,
    required this.onOpenMatch,
    this.partnerName,
    this.leadIn,
  });

  final NextMatchView view;
  final TournamentMatchCardViewModel? card;

  /// `null` quando a partida começou mas ninguém marcou ponto ainda.
  final FocusLiveBoard? board;
  final String kicker;
  final double minHeight;
  final VoidCallback onOpenMatch;
  final String? partnerName;

  /// O que está em jogo ("Ainda dá título…"), embaixo do placar.
  final String? leadIn;

  @override
  State<FocusLivePass> createState() => _FocusLivePassState();
}

class _FocusLivePassState extends State<FocusLivePass> {
  @override
  void didUpdateWidget(FocusLivePass oldWidget) {
    super.didUpdateWidget(oldWidget);
    _announceScore(oldWidget.board?.line);
  }

  /// Quem usa leitor de tela não via o placar da própria partida mudar: anuncia
  /// cada ponto. Só aqui, na partida DO atleta: anunciar todos os cards ao vivo
  /// da Arena faria o leitor falar sem parar.
  void _announceScore(String? previous) {
    final line = widget.board?.line;
    if (line == null || line == previous) return;
    if (!MediaQuery.accessibleNavigationOf(context)) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      'Placar: ${spokenScoreLine(line)}',
      Directionality.of(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final board = widget.board;
    final sideAIsMine = !view.sideB.isMe;
    final mine = sideAIsMine ? view.sideA : view.sideB;
    final rival = sideAIsMine ? view.sideB : view.sideA;
    final myTeam = sideAIsMine ? widget.card?.teamA : widget.card?.teamB;
    final rivalTeam = sideAIsMine ? widget.card?.teamB : widget.card?.teamA;

    return _FlipIn(
      matchId: view.matchId,
      child: FocusHalo(
        period: const Duration(milliseconds: 2400),
        child: FocusPass(
          semanticLabel: 'Em quadra, ao vivo',
          minHeight: widget.minHeight,
          color: AppColors.surfaceCard,
          stubColor: null,
          borderColor: AppColors.live,
          dashColor: FocusPalette.dash,
          stubPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          bodyPadding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          stub: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const _LiveBadge(),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _MatchLink(
                      label: view.courtLabel ?? 'Ver partida',
                      onTap: widget.onOpenMatch,
                    ),
                  ),
                ],
              ),
              _columns(
                left: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    board == null
                        ? 'Em quadra'
                        : board.superTiebreak
                        ? 'Super tie-break'
                        : '${board.setNumber}º set',
                    maxLines: 1,
                    style: AppTypography.titleL.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
                sets: const FocusPassLabel('SETS', textAlign: TextAlign.center),
                points: const FocusPassLabel(
                  'PONTOS',
                  textAlign: TextAlign.end,
                ),
              ),
              Expanded(
                child: Semantics(
                  label: board == null
                      ? 'Ainda sem pontos'
                      : 'Placar: ${spokenScoreLine(board.line)}',
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _side(
                        duo: mine,
                        players: myTeam?.players ?? const [],
                        partnerName: widget.partnerName,
                        color: AppColors.onSurface,
                        sets: board?.mySets,
                        points: board?.myPoints,
                        serving: board?.iServe == true,
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: FocusPalette.divider,
                      ),
                      _side(
                        duo: rival,
                        players: rivalTeam?.players ?? const [],
                        color: AppColors.onSurfaceMuted,
                        sets: board?.theirSets,
                        points: board?.theirPoints,
                        serving: board?.iServe == false,
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.leadIn case final text?) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  text,
                  style: AppTypography.bodyS.copyWith(
                    color: AppColors.onSurfaceMuted,
                  ),
                ),
              ],
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, set) in _rows(board).indexed)
                _SetRow(
                  label: set.inProgress && (board?.superTiebreak ?? false)
                      ? 'Tie-break'
                      : '${index + 1}º set',
                  set: set,
                ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  FocusPassLabel(widget.kicker, maxLines: 2),
                  if (view.checkedIn)
                    const FocusPassLabel(
                      'CHECK-IN LIBERADO',
                      color: AppColors.win,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// `matchDisplaySets` omite o set em 0-0; aqui ele aparece, porque é o que
  /// está sendo jogado.
  static List<FocusLiveSet> _rows(FocusLiveBoard? board) {
    if (board == null) return const [];
    final current = board.myGames ?? int.tryParse(board.myPoints ?? '');
    final theirs = board.theirGames ?? int.tryParse(board.theirPoints ?? '');
    return [
      ...board.sets,
      if (!board.sets.any((s) => s.inProgress) &&
          current != null &&
          theirs != null)
        FocusLiveSet(mine: current, theirs: theirs, inProgress: true),
    ];
  }

  /// As três colunas do placar, em proporção: em 320 px o nome e o número
  /// encolhem juntos.
  static Widget _columns({
    required Widget left,
    required Widget sets,
    required Widget points,
  }) => Row(
    children: [
      Expanded(flex: 42, child: left),
      Expanded(flex: 15, child: sets),
      Expanded(flex: 43, child: points),
    ],
  );

  static Widget _side({
    required DuoView duo,
    required List<TournamentMatchCardPlayerViewModel> players,
    required Color color,
    required int? sets,
    required String? points,
    required bool serving,
    String? partnerName,
  }) => _columns(
    left: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FocusDuo(
          players: players,
          name: duo.name,
          isMe: duo.isMe,
          partnerName: partnerName,
          fontSize: 16,
          color: color,
          surface: AppColors.surfaceCard,
        ),
        if (serving) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const ExcludeSemantics(
                child: FocusGlyphIcon(
                  FocusGlyph.ball,
                  size: 16,
                  color: AppColors.pending,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  'sacando',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    color: AppColors.pending,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
    sets: ExcludeSemantics(
      child: FocusBigNumber(
        '${sets ?? 0}',
        height: 40,
        alignment: Alignment.center,
        style: AppTypography.mono(fontSize: 32, color: AppColors.onSurface),
      ),
    ),
    points: ExcludeSemantics(
      child: FocusBigNumber(
        points ?? '–',
        height: 112,
        alignment: Alignment.centerRight,
        style: AppTypography.mono(
          fontSize: 112,
          fontWeight: FontWeight.w800,
          letterSpacing: -8,
          height: 1,
          color: color,
        ),
      ),
    ),
  );
}

/// O cartão "vira" ao entrar: o passe laranja vira placar.
///
/// Uma vez por partida. A lista da seção descarta o passe quando ele sai da
/// tela, então quem lembra que ele já virou é o [PageStorage] da rota.
class _FlipIn extends StatefulWidget {
  const _FlipIn({required this.matchId, required this.child});

  final String matchId;
  final Widget child;

  @override
  State<_FlipIn> createState() => _FlipInState();
}

class _FlipInState extends State<_FlipIn> {
  late final bool _alreadyIn;

  @override
  void initState() {
    super.initState();
    final storage = PageStorage.maybeOf(context);
    final id = ('focus-live-flip', widget.matchId);
    _alreadyIn = storage?.readState(context, identifier: id) == true;
    storage?.writeState(context, true, identifier: id);
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (_alreadyIn || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 50 * math.pi / 180, end: 0),
      duration: AppMotion.slow,
      curve: AppMotion.curve,
      child: child,
      builder: (context, angle, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 1 / 900)
          ..rotateY(angle),
        child: child,
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.live,
        borderRadius: AppRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.canvas,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(dimension: 8),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'AO VIVO',
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.48,
                color: AppColors.canvas,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Quadra 3 ›": abre a partida.
class _MatchLink extends StatelessWidget {
  const _MatchLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label == 'Ver partida' ? label : '$label. Ver partida',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: const Key('focus-live-open-match'),
        onTap: onTap,
        borderRadius: AppRadii.mdAll,
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleS.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({required this.label, required this.set});

  final String label;
  final FocusLiveSet set;

  @override
  Widget build(BuildContext context) {
    final (note, color) = set.inProgress
        ? ('em andamento', FocusPalette.liveText)
        : set.mine > set.theirs
        ? ('seu', AppColors.win)
        : ('deles', FocusPalette.lossText);

    return Semantics(
      label: '$label, $note, ${set.mine} a ${set.theirs}',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            // Rótulo e nota encolhem na coluna deles; o placar não, para os
            // sets ficarem do mesmo tamanho um embaixo do outro.
            Expanded(
              flex: 4,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 5,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  note,
                  maxLines: 1,
                  style: AppTypography.soraRegular(fontSize: 13, color: color),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Text(
              '${set.mine}–${set.theirs}',
              textScaler: TextScaler.noScaling,
              style: AppTypography.mono(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
