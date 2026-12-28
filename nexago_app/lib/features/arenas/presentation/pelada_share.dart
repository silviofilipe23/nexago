import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/booking_result_record.dart';
import 'booking_result_page.dart';
import 'pelada_analytics.dart';

/// "Compartilhar resultado": abre a arte do pós-jogo com o placar salvo. A
/// mesma ação no detalhe da pelada e na súmula aberta da lista.
void sharePeladaResult(
  BuildContext context,
  WidgetRef ref,
  SavedBookingResult saved,
) {
  logPelada(ref, (a) => a.logPeladaShared());
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => BookingResultPage(
        args: saved.toStoryArgs(),
        presetResult: saved.result,
        presetSport: saved.sport,
      ),
    ),
  );
}
