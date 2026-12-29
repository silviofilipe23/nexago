import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_text_scaler.dart';
import '../../../domain/agenda/agenda_review_island_logic.dart';
import '../../../domain/arena_review.dart';
import '../../../domain/arena_review_providers.dart';
import '../agenda_pass/agenda_pass_card_face.dart' show AgendaPassTextScale;
import '../arena_review_pulso/pulso_look.dart';
import 'agenda_review_invite.dart';
import 'agenda_review_island_controller.dart';
import 'agenda_review_look.dart';
import 'agenda_review_notices.dart';

/// As medidas da ilha numa coluna de [width], com a fonte que o atleta usa. Os
/// tamanhos do desenho são os finais: os 90% gerais do app não entram.
AgendaReviewIslandMetrics agendaReviewIslandMetricsOf(
  BuildContext context, {
  required double width,
  required bool belowPendencies,
}) {
  const probe = 16.0;
  final scaler = MediaQuery.textScalerOf(context);
  final system = scaler is AppTextScaler ? scaler.system : scaler;
  return AgendaReviewIslandMetrics(
    width: width,
    textFactor: system.scale(probe) / probe,
    belowPendencies: belowPendencies,
  );
}

/// Quanto a página reserva para a ilha agora, com os vãos.
double agendaReviewIslandExtent(
  AgendaReviewIslandController controller,
  AgendaReviewIslandMetrics metrics,
) => controller.visible
    ? metrics.slotHeight(switch (controller.phase) {
        AgendaReviewIslandPhase.dismissed => metrics.dismissedHeight,
        AgendaReviewIslandPhase.sent => metrics.sentHeight,
        _ => metrics.height,
      })
    : 0;

/// A reserva com a capa da arena, e se ela ainda está sendo procurada.
({PendingArenaReview review, bool loading}) agendaReviewWithCover(
  PendingArenaReview review,
  AsyncValue<String?> Function(String arenaId) coverOf,
) {
  final arenaId = review.arenaId.trim();
  if (review.coverUrl != null || arenaId.isEmpty) {
    return (review: review, loading: false);
  }
  final cover = coverOf(arenaId);
  return (
    review: review.withCover(cover.valueOrNull),
    loading: cover.isLoading && !cover.hasValue,
  );
}

/// "Como foi jogar na arena?": a cápsula que fica entre o topo da Agenda e o
/// passe enquanto há uma reserva para avaliar. A altura do lugar, que é a
/// página que dá ([agendaReviewIslandExtent]), acompanha o que ela mostra.
class AgendaReviewIsland extends ConsumerWidget {
  const AgendaReviewIsland({
    super.key,
    required this.controller,
    required this.metrics,
    required this.now,
    required this.capsuleKey,
    required this.wink,
    required this.allowSwipeUp,
    required this.onRate,
  });

  final AgendaReviewIslandController controller;
  final AgendaReviewIslandMetrics metrics;
  final DateTime now;

  /// Onde a cápsula está na tela: é dali que a tela de avaliar se abre.
  final GlobalKey capsuleKey;

  /// A Agenda está à vista: as estrelas podem acenar.
  final bool wink;
  final bool allowSwipeUp;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OverflowBox(
    alignment: Alignment.topCenter,
    minHeight: 0,
    maxHeight: double.infinity,
    child: Padding(
      padding: EdgeInsets.only(top: metrics.gapAbove),
      child: AgendaPassTextScale(
        child: AnimatedSwitcher(
          duration: PulsoMotion.of(context, AgendaReviewLook.leave),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [...previous, ?current],
          ),
          child: _face(ref),
        ),
      ),
    ),
  );

  Widget _face(WidgetRef ref) {
    final review = controller.review;
    if (review == null || !controller.visible) return const SizedBox.shrink();
    return switch (controller.phase) {
      AgendaReviewIslandPhase.dismissed => AgendaReviewDismissedNotice(
        key: const ValueKey('agenda-review-dismissed'),
        metrics: metrics,
        window: AgendaReviewIslandController.undoWindow,
        onUndo: controller.undo,
      ),
      AgendaReviewIslandPhase.sent => AgendaReviewSentNotice(
        key: const ValueKey('agenda-review-sent'),
        metrics: metrics,
      ),
      _ => _invite(ref, review),
    };
  }

  Widget _invite(WidgetRef ref, PendingArenaReview review) {
    final withCover = agendaReviewWithCover(
      review,
      (arenaId) => ref.watch(arenaReviewCoverProvider(arenaId)),
    );
    return KeyedSubtree(
      key: ValueKey('agenda-review-${review.bookingId}'),
      child: SizedBox(
        key: capsuleKey,
        child: AgendaReviewInvite(
          review: withCover.review,
          coverLoading: withCover.loading,
          rating: controller.rating,
          metrics: metrics,
          now: now,
          wink: wink,
          allowSwipeUp: allowSwipeUp,
          onRate: onRate,
          onDismiss: controller.dismiss,
        ),
      ),
    );
  }
}
