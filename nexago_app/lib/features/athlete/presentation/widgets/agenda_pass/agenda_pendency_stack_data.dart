import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../arenas/domain/waitlist_providers.dart';
import '../../../../schedule_plans/application/schedule_plans_providers.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/agenda_pendencies.dart';
import '../../../domain/agenda/athlete_agenda_providers.dart';

/// Tudo que a pilha "Precisa de você" mostra, fechada ou aberta. O convite
/// de avaliar a arena não é pendência: tem a própria ilha, logo abaixo.
@immutable
class AgendaPendencyStackData {
  const AgendaPendencyStackData({
    this.pendencies = const [],
    this.scheduleOffer = false,
    this.waitlistOffer = false,
  });

  final List<AgendaPendency> pendencies;

  /// Abriu vaga num plano de horário.
  final bool scheduleOffer;

  /// Abriu vaga numa lista de espera.
  final bool waitlistOffer;

  AgendaPendencySummary? get summary => agendaPendencySummary(
    pendencies,
    scheduleOffer: scheduleOffer,
    waitlistOffer: waitlistOffer,
  );

  /// Cartões do leque.
  int get cardCount =>
      pendencies.length + (scheduleOffer ? 1 : 0) + (waitlistOffer ? 1 : 0);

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
      );
    });
