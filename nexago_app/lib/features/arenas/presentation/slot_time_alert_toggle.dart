import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/ui/app_snackbar.dart';
import '../domain/slot_vacancy_alert.dart';
import '../domain/slot_vacancy_alerts_provider.dart';
import 'widgets/slots/slots_vacancy_topic_prompt.dart';

/// Liga ou desliga o aviso de vaga do horário [startTime]–[endTime] do [day]:
/// um aviso por quadra de [courtNames] (id → nome), porque vaga em qualquer
/// uma serve. Com aviso já ativo em [dayAlerts], desliga os desse horário
/// nessas quadras. Avisa o resultado num snackbar.
Future<void> toggleSlotTimeAlert(
  BuildContext context,
  WidgetRef ref, {
  required String arenaId,
  required String arenaName,
  required DateTime day,
  required String startTime,
  required String endTime,
  required Map<String, String> courtNames,
  required List<SlotVacancyAlert> dayAlerts,
}) async {
  final user = ref.read(authServiceProvider).currentUser;
  if (user == null) {
    showAppSnackBar(context, 'Entre na conta para ativar alertas.');
    return;
  }
  final service = ref.read(slotVacancyAlertServiceProvider);
  final courtIds = courtNames.keys.toSet();
  final active = activeAlertStartTimes(dayAlerts, courtIds).contains(startTime);
  try {
    if (active) {
      for (final alert in dayAlerts) {
        if (alert.startTime != startTime) continue;
        if (!courtIds.contains(alert.courtId)) continue;
        await service.unsubscribe(
          userId: user.uid,
          key: SlotVacancyAlertKey(
            arenaId: alert.arenaId,
            courtId: alert.courtId,
            date: day,
            startTime: alert.startTime,
          ),
        );
      }
      if (context.mounted) showAppSnackBar(context, 'Aviso desativado.');
      return;
    }
    await promptAvailableSlotsTopicIfOff(context, ref);
    final keys = timeAlertKeys(
      arenaId: arenaId,
      courtIds: courtIds,
      day: day,
      startTime: startTime,
      endTime: endTime,
    );
    for (final key in keys) {
      await service.subscribe(
        userId: user.uid,
        key: key,
        arenaName: arenaName,
        courtName: courtNames[key.courtId] ?? 'Quadra',
      );
    }
    if (context.mounted) {
      showAppSnackBar(context, 'Avisamos você se abrir vaga às $startTime.');
    }
  } on Exception {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Não foi possível salvar o aviso. Tente de novo.',
        isError: true,
      );
    }
  }
}
