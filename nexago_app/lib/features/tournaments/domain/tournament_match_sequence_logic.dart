import 'tournament_match.dart';
import 'tournament_match_status.dart';

/// Ordem de jogo das listas de partidas do atleta. Módulo puro, sem Flutter.
///
/// A sequência é o relógio: horário agendado e, sem ele, o início ou o fim
/// real — a mesa às vezes limpa o `scheduleTime` na refila e a partida JOGADA
/// precisa continuar no seu lugar. Sem âncora de tempo nenhuma, a partida vai
/// para o fim. O desempate é o `matchNumber` (é por ele que o organizador
/// chama o jogo na quadra), o que também deixa a ordem determinística: o
/// `sort` do Dart não é estável.
int compareMatchSequence(TournamentMatch a, TournamentMatch b) {
  final at = _sequenceTime(a);
  final bt = _sequenceTime(b);
  if (at != null && bt != null) {
    final byTime = at.compareTo(bt);
    if (byTime != 0) return byTime;
  } else if (at != null) {
    return -1;
  } else if (bt != null) {
    return 1;
  }
  return a.matchNumber.compareTo(b.matchNumber);
}

DateTime? _sequenceTime(TournamentMatch match) =>
    match.scheduleTime ?? match.matchStartedAt ?? match.matchEndedAt;

/// Índice do "ponto atual" numa lista já em [compareMatchSequence]: é ali que
/// a lista abre, para o atleta não rolar desde o jogo 1 quando o torneio já
/// está no jogo 30.
///
/// A primeira partida em quadra (ou chamada para a quadra) ganha da primeira
/// em aberto: um jogo antigo que a mesa esqueceu de encerrar não pode prender
/// a lista no começo enquanto o torneio corre lá na frente. Sem nada em
/// quadra, vale a primeira ainda por jogar. Tudo encerrado → `null`: não há
/// ponto atual, a lista abre no topo.
int? currentMatchSequenceIndex(List<TournamentMatch> ordered) {
  final onCourt = ordered.indexWhere(_isOnCourt);
  if (onCourt >= 0) return onCourt;
  final open = ordered.indexWhere(_isOpen);
  return open >= 0 ? open : null;
}

const _queueStatusOnCourt = 'on_court';

bool _isOpen(TournamentMatch match) =>
    !TournamentMatchStatus.isCompleted(match.status) &&
    !TournamentMatchStatus.isCanceled(match.status);

bool _isOnCourt(TournamentMatch match) =>
    _isOpen(match) &&
    (TournamentMatchStatus.isInProgress(match.status) ||
        match.queueStatus.trim() == _queueStatusOnCourt);
