import '../tournament_match.dart';
import '../tournament_team.dart';

/// As duas duplas de um jogo do Rei/Rainha da Praia como [TournamentTeam] em
/// memória, indexadas pela chave de lado da partida (`teamAId`/`teamBId`).
///
/// A chave não tem doc em `teams`. Montando a dupla pelo elenco, as telas que
/// já sabem desenhar uma dupla (fotos, iniciais, nomes) servem sem saber do
/// formato. Ela vale só para este jogo: não é equipe, não tem página nem link.
///
/// Vazio em qualquer outro formato e nas vagas. Lado com atleta que não
/// carregou também fica de fora: a descrição gravada traz os dois nomes.
Map<String, TournamentTeam> kobSideTeams(
  TournamentMatch match,
  Map<String, TournamentTeam> soloTeams,
) {
  final info = match.kob;
  if (info == null || info.isVacant) return const {};

  TournamentTeam? pairOf(String key, List<String> soloIds) {
    final athletes = [
      for (final id in soloIds)
        if (soloTeams[id]?.memberIds.firstOrNull case final uid?) uid,
    ];
    if (key.isEmpty || athletes.length != soloIds.length) return null;
    return TournamentTeam(
      id: key,
      player1Id: athletes[0],
      player2Id: athletes[1],
    );
  }

  final keyA = match.teamAId.trim();
  final keyB = match.teamBId.trim();
  return {
    if (pairOf(keyA, info.sideA) case final pair?) keyA: pair,
    if (pairOf(keyB, info.sideB) case final pair?) keyB: pair,
  };
}
