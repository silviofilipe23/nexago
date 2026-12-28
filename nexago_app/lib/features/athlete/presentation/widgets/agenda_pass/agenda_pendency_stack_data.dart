import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../arenas/domain/waitlist_providers.dart';
import '../../../../schedule_plans/application/schedule_plans_providers.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/agenda_pendencies.dart';
import '../../../domain/agenda/athlete_agenda_providers.dart';
import '../../../domain/arena_review.dart';
import '../../../domain/arena_review_providers.dart';

/// Tudo que a pilha "Precisa de você" mostra, fechada ou aberta.
@immutable
class AgendaPendencyStackData {
  const AgendaPendencyStackData({
    this.pendencies = const [],
    this.scheduleOffer = false,
    this.waitlistOffer = false,
    this.review,
  });

  final List<AgendaPendency> pendencies;

  /// Abriu vaga num plano de horário.
  final bool scheduleOffer;

  /// Abriu vaga numa lista de espera.
  final bool waitlistOffer;

  /// Reserva concluída sem avaliação. É convite, não pendência: aparece na
  /// pilha, mas fica fora da contagem.
  final PendingArenaReview? review;

  AgendaPendencySummary? get summary => agendaPendencySummary(
    pendencies,
    scheduleOffer: scheduleOffer,
    waitlistOffer: waitlistOffer,
  );

  /// Cartões do leque, avaliação incluída.
  int get cardCount =>
      pendencies.length +
      (scheduleOffer ? 1 : 0) +
      (waitlistOffer ? 1 : 0) +
      (review == null ? 0 : 1);

  bool get isEmpty => cardCount == 0;
}

final agendaPendencyStackProvider =
    Provider.autoDispose<AgendaPendencyStackData>((ref) {
      return AgendaPendencyStackData(
        pendencies: ref.watch(athleteAgendaPendenciesProvider),
        scheduleOffer:
            (ref.watch(myScheduleOffersCountProvider).valueOrNull ?? 0) > 0,
        waitlistOffer: ref.watch(
          myWaitlistViewProvider.select((view) => view.hasOffer),
        ),
        review: ref.watch(pendingReviewProvider).valueOrNull,
      );
    });

/// "Como foi jogar na Arena Litoral?"
String agendaPendencyReviewQuestion(PendingArenaReview review) {
  final arena = review.arenaName.trim();
  return 'Como foi jogar na ${arena.isEmpty ? 'arena' : arena}?';
}
