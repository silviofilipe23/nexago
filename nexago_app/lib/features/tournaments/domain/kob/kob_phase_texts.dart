import 'kob_category.dart';
import 'kob_labels.dart';
import 'kob_phases_view.dart';
import 'kob_words.dart';

/// Textos de fase usados em "Fases" e em "Tabela": um só lugar, para as duas
/// abas não discordarem.

/// Até aqui cada segmento ainda comporta "2ª fase" num celular estreito; acima
/// disso fica só o ordinal.
const _maxPhasesWithFullLabel = 4;

/// Com três fases cada segmento tem ~90 px num celular estreito, e
/// "Classificatória" não cabe: os rótulos encurtam. O nome inteiro da fase
/// segue no título logo abaixo.
String kobPhaseSegmentLabel(KobPhaseKey phase, {required int phaseCount}) {
  final number = phase.stage;
  if (number == null) return 'Final';
  if (phaseCount <= 2) return kobStageName(number);
  return phaseCount <= _maxPhasesWithFullLabel ? '$numberª fase' : '$numberª';
}

/// "CLASSIFICATÓRIA · 2 DE 3 JOGOS".
String kobStageHeading(KobStageView stage) {
  final progress =
      stage.complete ? 'ENCERRADA' : '${stage.done} DE ${stage.total} JOGOS';
  return '${kobStageName(stage.stage).toUpperCase()} · $progress';
}

/// O que é preciso para seguir adiante a partir de uma fase.
String kobStageRule(KobConfig config, int stage, KobWords words) {
  if (stage < config.decisiveStage) {
    return 'Passam ${config.qualifiersOf(stage)} para a '
        '${kobStageName(stage + 1).toLowerCase()}.';
  }
  final finalists = words.finalistsSentence(
    decisiveGroups: config.decisiveGroupCount,
  );
  return words.isFemale
      ? '$finalists, cada uma com a parceira que escolher.'
      : '$finalists, cada um com o parceiro que escolher.';
}

/// O aviso de uma fase que ainda é só vagas. A classificatória nunca é.
String kobStageWaiting(KobStageView stage) {
  final name = kobStageName(stage.stage).toLowerCase();
  final previous = kobStageName(stage.stage - 1).toLowerCase();
  final next = stage.hasManyGroups
      ? 'Quem passa entra num novo grupo e joga outro rodízio, todos contra '
          'todos.'
      : 'Quem passa joga um novo rodízio, todos contra todos.';
  return 'A $name é montada quando a $previous termina. $next';
}

/// "Grupo A", ou o nome da fase quando ela é um grupo só.
String kobTableTitle(KobStageView stage, KobTableView table) =>
    stage.stage == 1 || stage.hasManyGroups
        ? 'Grupo ${table.groupId}'
        : kobStageName(stage.stage);

const kobNoMatchesText =
    'Os grupos e os jogos aparecem aqui assim que o organizador fizer o '
    'sorteio.';
