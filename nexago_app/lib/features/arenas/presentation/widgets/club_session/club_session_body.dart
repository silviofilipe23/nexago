import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/club_session_board.dart';
import 'club_session_about.dart';
import 'club_session_board.dart';
import 'club_session_canceled_banner.dart';
import 'club_session_cover.dart';
import 'club_session_dock.dart';
import 'club_session_facts.dart';
import 'club_session_header.dart';
import 'club_session_landmark.dart';
import 'club_session_list_head.dart';
import 'club_session_metrics.dart';
import 'club_session_palette.dart';
import 'club_session_sheet_surface.dart';

/// A sessão aberta: capa no alto, folha com o tabuleiro e a cápsula embaixo.
class ClubSessionBody extends StatefulWidget {
  const ClubSessionBody({
    super.key,
    required this.session,
    required this.participants,
    required this.me,
    required this.myId,
    required this.isReady,
    required this.isCoverLoading,
    required this.coverUrl,
    required this.isLeaving,
    required this.clock,
    required this.onBack,
    required this.onJoin,
    required this.onLeave,
  });

  final ArenaClubSession session;

  /// Nulo enquanto a lista de nomes carrega.
  final List<ClubParticipant>? participants;
  final ClubParticipant? me;
  final String? myId;

  /// A lista de nomes e a minha vaga já responderam.
  final bool isReady;
  final bool isCoverLoading;
  final String? coverUrl;
  final bool isLeaving;
  final DateTime Function() clock;
  final VoidCallback onBack;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  State<ClubSessionBody> createState() => _ClubSessionBodyState();
}

class _ClubSessionBodyState extends State<ClubSessionBody> {
  final _scroll = ScrollController();
  final _sheetMark = ClubSessionLandmark();
  final _headMark = ClubSessionLandmark();

  // Os fatos somem antes de encostar no título que condensa.
  static const double _factsFadeStart = 20;
  static const double _factsFadeLength = 40;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NexaReadableInset(
        builder: (context, inset) {
          final palette = ClubSessionPalette.of(context);
          final metrics = ClubSessionMetrics.of(context, inset: inset);
          final session = widget.session;
          final action = clubSessionActionFor(session, widget.me);
          final confirmed = clubConfirmedCount(session, widget.participants);
          return Stack(
            children: [
              // Puxada além do começo ou do fim, a tela continua a capa em cima
              // e a folha embaixo.
              Positioned.fill(
                child: Column(
                  children: [
                    const Expanded(
                      child: ColoredBox(
                        color: ClubSessionStageColors.ground,
                        child: SizedBox.expand(),
                      ),
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: palette.sheetBottom,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, viewport) => SingleChildScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _hero(metrics),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: viewport.maxHeight - metrics.factsTop,
                          ),
                          child: _sheet(metrics, action, confirmed),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: ClubSessionHeader(
                  metrics: metrics,
                  scroll: _scroll,
                  sheet: _sheetMark,
                  listHead: _headMark,
                  arenaName: session.arenaName,
                  clubName: session.clubName,
                  confirmed: confirmed,
                  capacity: session.capacity,
                  onBack: widget.onBack,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClubSessionDock(
                  metrics: metrics,
                  session: session,
                  me: widget.me,
                  action: action,
                  isLeaving: widget.isLeaving,
                  onJoin: widget.onJoin,
                  onLeave: widget.onLeave,
                ),
              ),
            ],
          );
        },
      );

  Widget _hero(ClubSessionMetrics metrics) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -ClubSessionMetrics.coverUnderSheet,
            child: ClubSessionCover(
              scroll: _scroll,
              coverUrl: widget.coverUrl,
              isLoading: widget.isCoverLoading,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenH + metrics.inset,
              metrics.factsTop,
              AppSpacing.screenH + metrics.inset,
              14,
            ),
            child: _FadeOnScroll(
              scroll: _scroll,
              hidden: () =>
                  (_scroll.offset - _factsFadeStart) / _factsFadeLength,
              child: ClubSessionFacts(
                session: widget.session,
                clock: widget.clock,
              ),
            ),
          ),
        ],
      );

  Widget _sheet(
    ClubSessionMetrics metrics,
    ClubSessionAction action,
    int confirmed,
  ) {
    final session = widget.session;
    final isInList = widget.me?.isConfirmed ?? false;
    final canJoin = action == ClubSessionAction.join;
    final slots = buildClubSlots(
      session: session,
      participants: widget.participants,
      myId: widget.myId,
      // Antes disso a "Sua vaga" pode ser de quem já está na lista.
      canJoin: canJoin && widget.isReady,
    );
    return ClubSessionSheetSurface(
      key: _sheetMark.key,
      glow: switch (action) {
        ClubSessionAction.inList => ClubSessionGlow.inList,
        ClubSessionAction.closed => ClubSessionGlow.none,
        ClubSessionAction.full => ClubSessionGlow.full,
        ClubSessionAction.join || ClubSessionAction.pay => ClubSessionGlow.join,
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14 + metrics.inset,
          AppSpacing.lg,
          14 + metrics.inset,
          metrics.contentFoot,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (session.isCanceled) ...[
              const ClubSessionCanceledBanner(),
              const SizedBox(height: AppSpacing.lg),
            ],
            Padding(
              key: _headMark.key,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _FadeOnScroll(
                scroll: _scroll,
                hidden: () => ClubSessionHeader.countHandoff(
                  _headMark,
                  metrics.barBottom,
                ),
                child: ClubSessionListHead(
                  session: session,
                  confirmed: confirmed,
                  isInList: isInList,
                ),
              ),
            ),
            if (confirmed == 0) _EmptyList(canJoin: canJoin),
            const SizedBox(height: 14),
            RepaintBoundary(
              child: ClubSessionBoard(
                slots: slots,
                isReady: widget.isReady,
                isFull: session.isFull,
                scroll: _scroll,
                onJoin: canJoin || action == ClubSessionAction.pay
                    ? widget.onJoin
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, AppSpacing.xxl, 6, 0),
              child: ClubSessionAbout(session: session),
            ),
          ],
        ),
      ),
    );
  }
}

/// Some com a rolagem. [hidden] vai de 0 (inteiro) a 1.
class _FadeOnScroll extends StatelessWidget {
  const _FadeOnScroll({
    required this.scroll,
    required this.hidden,
    required this.child,
  });

  final ScrollController scroll;
  final double Function() hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: scroll,
        child: child,
        builder: (_, child) => Opacity(
          opacity:
              scroll.hasClients ? (1 - hidden()).clamp(0.0, 1.0) : 1,
          child: child,
        ),
      );
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.canJoin});

  final bool canJoin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, AppSpacing.sm, 6, 0),
        child: Text(
          canJoin
              ? 'Ninguém confirmado ainda. Seja o primeiro a entrar!'
              : 'Ninguém confirmado ainda.',
          style: AppTypography.soraRegular(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.4,
            color: ClubSessionPalette.of(context).muted,
          ),
        ),
      );
}
