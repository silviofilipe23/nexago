import 'kob_match_info.dart';

const _stageNames = [
  'Classificatória',
  'Segunda fase',
  'Terceira fase',
  'Quarta fase',
  'Quinta fase',
];

/// Nome de uma fase de grupos: 1 = "Classificatória", 2 = "Segunda fase"…
String kobStageName(int stage) => stage >= 1 && stage <= _stageNames.length
    ? _stageNames[stage - 1]
    : '$stageª fase';

/// Nome da fase, sem grupo nem rodada.
String kobPhaseLabel(KobMatchInfo info) =>
    info.isFinal ? 'Final' : kobStageName(info.stage ?? 1);

/// "Grupo A", ou `null` quando a fase é um grupo só (que leva o número dela no
/// lugar da letra) e na final.
String? kobGroupLabel(KobMatchInfo info) {
  final groupId = info.groupId;
  final isOnlyGroup = groupId == '${info.stage}';
  if (info.isFinal || groupId.isEmpty || isOnlyGroup) return null;
  return 'Grupo $groupId';
}

/// "Classificatória · Grupo A · Rodada 2", "Segunda fase · Rodada 3", "Final".
String kobRoundLabel(KobMatchInfo info, int round) {
  if (info.isFinal) return kobPhaseLabel(info);
  return [
    kobPhaseLabel(info),
    if (kobGroupLabel(info) case final group?) group,
    if (round > 0) 'Rodada $round',
  ].join(' · ');
}

/// "Classificatória · Rodada 2": o selo do pôster não comporta fase, grupo e
/// rodada juntos. Mesmo texto do pôster do portal.
String kobPosterLabel(KobMatchInfo info, int round) => info.isFinal
    ? kobPhaseLabel(info)
    : '${kobPhaseLabel(info)} · Rodada $round';
