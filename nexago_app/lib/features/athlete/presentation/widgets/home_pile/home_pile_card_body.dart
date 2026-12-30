import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../home_banners/application/home_banners_providers.dart';
import '../../../../home_banners/domain/home_banner.dart';
import '../../../domain/home_pile/home_pile_actions.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import '../../../domain/home_pile/home_pile_providers.dart';
import '../booking_details/booking_details_team_providers.dart';
import 'home_pile_actions_bar.dart';
import 'home_pile_body_first_steps.dart';
import 'home_pile_body_focus.dart';
import 'home_pile_body_layout.dart';
import 'home_pile_body_now.dart';
import 'home_pile_body_pending.dart';
import 'home_pile_body_plan.dart';
import 'home_pile_body_registration.dart';
import 'home_pile_geometry.dart';
import 'home_pile_palette.dart';

/// O miolo de um cartão da pilha, do cabeçalho para baixo: o assunto e o que
/// dá para fazer com ele. Ocupa exatamente o espaço que recebe e não rola.
///
/// [canDefer]: há outro cartão para vir à frente no lugar deste.
class HomePileCardBody extends ConsumerWidget {
  const HomePileCardBody({
    super.key,
    required this.card,
    required this.canDefer,
  });

  final HomePileCard card;
  final bool canDefer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = this.card;
    final team = card is HomePileBookingCard
        ? ref.watch(bookingDetailsTeamProvider(card.booking.id)).valueOrNull
        : null;
    final initials = _drawsViewer(card) ? homePileViewerInitials(ref) : '';
    final photos = homePilePairPhotos(ref, card);
    final actions = HomePileActionSet.of(
      homePileActions(
        card,
        canInvite: team != null && team.viewerIsOwner && team.openSlots > 0,
      ),
      canDefer: canDefer,
    );
    final palette = homePilePaletteOf(context, card.tone);
    final body = LayoutBuilder(
      builder: (context, constraints) {
        final metrics = HomePileBodyMetrics.of(context, constraints);
        final plan = _planOf(
          card,
          HomePileBodyContext(palette: palette, metrics: metrics),
          team: team,
          viewerInitials: initials,
          photos: photos,
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: metrics.scaler),
          child: _BodyFrame(
            card: card,
            plan: plan,
            actions: actions,
            metrics: metrics,
            palette: palette,
          ),
        );
      },
    );
    return card is HomePileNewsCard
        ? _MarksNewsSeen(card: card, child: body)
        : body;
  }

  static bool _drawsViewer(HomePileCard card) => switch (card) {
    HomePileFirstReserveCard() ||
    HomePileNewsCard() ||
    HomePilePendingCard() => true,
    _ => false,
  };

  static HomePileBodyPlan _planOf(
    HomePileCard card,
    HomePileBodyContext body, {
    required BookingDetailsTeamState? team,
    required String viewerInitials,
    required HomePilePairPhotos photos,
  }) => switch (card) {
    HomePileFocusCard() => homePileFocusPlan(card, body),
    HomePileBookingCard() => homePileBookingPlan(card, body, team: team),
    HomePileTrainingCard() => homePileTrainingPlan(card, body),
    HomePilePendingCard() => homePilePendingPlan(
      card,
      body,
      viewerInitials: viewerInitials,
      photos: photos,
    ),
    HomePileRegistrationCard() => homePileRegistrationPlan(card, body),
    HomePileFirstReserveCard() => homePileFirstReservePlan(
      body,
      viewerInitials: viewerInitials,
    ),
    HomePileFirstTournamentCard() => homePileFirstTournamentPlan(card, body),
    HomePileNewsCard() => homePileNewsPlan(
      card,
      body,
      viewerInitials: viewerInitials,
    ),
  };
}

/// Junta o plano e os botões na altura que há.
class _BodyFrame extends StatelessWidget {
  const _BodyFrame({
    required this.card,
    required this.plan,
    required this.actions,
    required this.metrics,
    required this.palette,
  });

  final HomePileCard card;
  final HomePileBodyPlan plan;
  final HomePileActionSet actions;
  final HomePileBodyMetrics metrics;
  final HomePilePalette palette;

  static const double _contentGap = 8;

  @override
  Widget build(BuildContext context) {
    final isTight = metrics.isTight;
    final layout = actions.layoutFor(card, isTight: isTight);
    final room = metrics.size.height - metrics.bottomInset - _contentGap;
    final barHeight = actions.heightFor(
      layout,
      isTight: isTight,
      spare: room - homePileSlotsHeight(plan.slots) - _contentGap,
    );
    final (backdrop, outline) = (plan.backdrop, plan.outline);
    // A moldura pinta o cabeçalho por cima do miolo: a foto e a borda podem
    // subir até o topo do cartão. No claro o texto do cabeçalho é escuro, e a
    // foto para embaixo dele.
    final photoTop =
        ThemeData.estimateBrightnessForColor(palette.surface) == Brightness.dark
        ? -kHomePileHeaderHeight
        : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (backdrop != null) Positioned.fill(top: photoTop, child: backdrop),
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: HomePileSlots(slots: plan.slots, growth: metrics.growth),
              ),
              const SizedBox(height: _contentGap),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  kHomePileActionInset,
                  0,
                  kHomePileActionInset,
                  metrics.bottomInset,
                ),
                child: SizedBox(
                  height: barHeight,
                  child: HomePileActionsBar(
                    // A espera de um cartão não passa para o que ele vira.
                    key: ValueKey('actions:${card.id}'),
                    card: card,
                    actions: actions,
                    layout: layout,
                    ink: plan.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (outline != null)
          Positioned.fill(top: -kHomePileHeaderHeight, child: outline),
      ],
    );
  }
}

/// Marca a novidade como vista quando ela chega à frente da pilha: o miolo já
/// existe um pouco antes, atrás do cartão da vez.
class _MarksNewsSeen extends ConsumerStatefulWidget {
  const _MarksNewsSeen({required this.card, required this.child});

  final HomePileNewsCard card;
  final Widget child;

  @override
  ConsumerState<_MarksNewsSeen> createState() => _MarksNewsSeenState();
}

class _MarksNewsSeenState extends ConsumerState<_MarksNewsSeen> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(
      homePileProvider.select((pile) => pile.front?.id == widget.card.id),
      (_, isFront) {
        if (!isFront) return;
        // O rastreador grava uma vez só.
        ref
            .read(homeBannerTrackerProvider)
            .mark(widget.card.banner, HomeBannerMark.seen);
      },
      fireImmediately: true,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
