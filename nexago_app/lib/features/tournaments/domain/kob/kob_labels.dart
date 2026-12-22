import 'kob_match_info.dart';

/// Nome da fase, sem grupo nem rodada.
String kobPhaseLabel(KobMatchInfo info) {
  if (info.isFinal) return 'Final';
  return info.stage == 2 ? 'Segunda fase' : 'Classificatória';
}

/// "Classificatória · Grupo A · Rodada 2", "Segunda fase · Rodada 3", "Final".
String kobRoundLabel(KobMatchInfo info, int round) {
  final phase = kobPhaseLabel(info);
  if (info.isFinal) return phase;
  final group = info.stage != 2 && info.groupId.isNotEmpty
      ? ' · Grupo ${info.groupId}'
      : '';
  return round > 0 ? '$phase$group · Rodada $round' : '$phase$group';
}

/// Ordem da fase: classificatória, segunda fase, final.
int kobPhaseOrder(KobMatchInfo info) {
  if (info.isFinal) return 3;
  return info.stage == 2 ? 2 : 1;
}
