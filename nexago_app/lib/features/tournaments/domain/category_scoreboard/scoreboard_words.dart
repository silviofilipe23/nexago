/// As palavras da tela Placar: dia, hora, nome da dupla e "jogo N".
///
/// Dia e hora são sempre os do fuso do evento. Os nomes dos dias ficam em
/// tabela própria para não depender de `initializeDateFormatting`.
library;

import 'package:characters/characters.dart';

import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

const scoreboardNoTime = '--:--';
const scoreboardNoCourt = 'Quadra a definir';

/// Acima disto o nome não cabe na linha apertada.
const _maxTightNameLength = 22;

/// A partir daqui o elenco vira "Nina, Carol e mais 3".
const _teamRosterSize = 4;
const _namedInTeam = 2;

/// Como o enriquecimento junta os nomes da dupla.
const _pairSeparator = ' / ';

/// Não servem de inicial: "Maria da Silva" é "Maria S.".
const _nameParticles = {'da', 'das', 'de', 'do', 'dos', 'e'};

// Na ordem de `DateTime.weekday` (segunda = 1).
const _weekdays = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];
const _shortWeekdays = ['seg.', 'ter.', 'qua.', 'qui.', 'sex.', 'sáb.', 'dom.'];

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// "15:40"; sem horário, "--:--".
String scoreboardTime(DateTime? instant) {
  if (instant == null) return scoreboardNoTime;
  final local = toNexagoEventLocal(instant);
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
}

/// "14/03".
String scoreboardDate(DateTime instant) {
  final local = toNexagoEventLocal(instant);
  return '${_twoDigits(local.day)}/${_twoDigits(local.month)}';
}

String _weekday(DateTime instant) =>
    _weekdays[toNexagoEventLocal(instant).weekday - 1];

/// "domingo, 14/03".
String scoreboardLongDay(DateTime instant) =>
    '${_weekday(instant)}, ${scoreboardDate(instant)}';

/// "dom.".
String scoreboardShortDay(DateTime instant) =>
    _shortWeekdays[toNexagoEventLocal(instant).weekday - 1];

/// "no sábado", "na segunda".
String scoreboardOnDay(DateTime instant) {
  final weekday = toNexagoEventLocal(instant).weekday;
  final isMasculine =
      weekday == DateTime.saturday || weekday == DateTime.sunday;
  return '${isMasculine ? 'no' : 'na'} ${_weekday(instant)}';
}

/// "1 jogo", "5 jogos".
String scoreboardCount(int count, String one, String many) =>
    '$count ${count == 1 ? one : many}';

/// Nome curto para linha apertada. Nome próprio de equipe ("Areia Movediça")
/// fica como está: foi a equipe que escolheu.
String scoreboardShortName(TournamentMatchCardTeamViewModel team) {
  final name = team.displayName;
  final roster = [
    for (final athlete in team.rosterNames)
      if (athlete.trim().isNotEmpty) athlete.trim(),
  ];
  final isRosterName = name
      .split(_pairSeparator)
      .every((part) => roster.contains(part.trim()));
  if (name.length <= _maxTightNameLength || !isRosterName) return name;

  final short = roster.map(_shortAthleteName).toList();
  if (short.length < _teamRosterSize) return short.join(_pairSeparator);
  final others = short.length - _namedInTeam;
  return '${short.take(_namedInTeam).join(', ')} e mais $others';
}

/// "Maria Eduarda" vira "Maria E.".
String _shortAthleteName(String name) {
  final words = name.split(RegExp(r'\s+'));
  final next = words
      .skip(1)
      .where((word) => !_nameParticles.contains(word.toLowerCase()))
      .firstOrNull;
  return next == null ? name : '${words.first} ${next.characters.first}.';
}

/// O leitor de tela não deve dizer "barra" entre os nomes.
String scoreboardSpokenName(String name) =>
    name.replaceAll(_pairSeparator, ' e ');
