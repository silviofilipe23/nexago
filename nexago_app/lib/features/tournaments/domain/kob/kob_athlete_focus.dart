import '../tournament_match.dart';
import '../tournament_match_status.dart';
import '../tournament_matches_logic.dart';
import 'kob_category.dart';
import 'kob_phases_view.dart';
import 'kob_standings.dart';

/// Em que ponto da campanha o atleta do Rei/Rainha da Praia está.
enum KobCampaignStatus {
  /// Ainda sem grupo.
  notDrawn,

  /// Tem jogo marcado.
  playing,

  /// Jogou tudo desta fase, mas o grupo dos outros continua.
  waiting,

  /// Empatado em tudo na linha de corte: o organizador decide.
  tied,

  /// Passou; a fase seguinte ainda não foi montada.
  advanced,

  /// Está na final e falta registrar o parceiro.
  finalist,

  /// Fora do corte: não há mais jogo.
  out,

  /// Jogou a final como parceiro escolhido: sem título nem vice.
  finalPartner,
  champion,
  runnerUp,
  third,
}

/// A linha do atleta na tabela da fase mais adiantada que ele alcançou.
class KobAthleteStanding {
  const KobAthleteStanding({
    required this.stage,
    required this.groupId,
    required this.hasManyGroups,
    required this.groupCount,
    required this.place,
    required this.row,
    required this.started,
    required this.complete,
    required this.gamesLeft,
    required this.pendingRests,
  });

  /// 1 = classificatória.
  final int stage;
  final String groupId;
  final bool hasManyGroups;
  final int groupCount;

  /// Colocação no grupo, a partir de 1.
  final int place;
  final KobRow row;

  /// O grupo já teve algum jogo: antes disso a colocação é só a semeadura.
  final bool started;

  /// Todos os grupos da fase terminaram.
  final bool complete;

  /// Jogos da fase que ainda faltam, somando todos os grupos.
  final int gamesLeft;

  /// Rodadas ainda por jogar em que ele folga.
  final List<int> pendingRests;
}

class KobAthleteFocus {
  const KobAthleteFocus({
    required this.status,
    required this.config,
    this.standing,
    this.podium,
    this.finalPartnerId,
    this.isPartnerChoiceOpen = false,
  });

  final KobCampaignStatus status;
  final KobConfig config;

  /// `null` antes do sorteio dos grupos.
  final KobAthleteStanding? standing;
  final KobPodiumView? podium;

  /// Com quem ele jogou (ou joga) a final; `null` fora dela.
  final String? finalPartnerId;

  /// A final ainda não tem elenco: quem parou antes pode ser escolhido parceiro.
  final bool isPartnerChoiceOpen;
}

/// A situação do atleta, lida da mesma visão de fases que desenha as tabelas.
KobAthleteFocus kobAthleteFocusOf({
  required KobCategoryState state,
  required List<TournamentMatch> categoryMatches,
  required Set<String> myTeamIds,
}) {
  final view = buildKobPhasesView(
    state: state,
    categoryMatches: categoryMatches,
    myTeamIds: myTeamIds,
  );
  final standing = _standingOf(view);
  final finalMatch = view.finalView?.match;
  final teamId =
      finalMatch == null ? null : athleteTeamIdInMatch(finalMatch, myTeamIds);

  return KobAthleteFocus(
    status: _statusOf(
      view: view,
      standing: standing,
      hasPendingMatch: _hasPendingMatch(categoryMatches, myTeamIds),
      playedFinal: teamId != null,
      thirdId: state.finalSnapshot?.third,
      myTeamIds: myTeamIds,
    ),
    config: view.config,
    standing: standing,
    podium: view.podium,
    finalPartnerId: teamId == null ? null : finalMatch?.kob?.partnerOf(teamId),
    isPartnerChoiceOpen: !(view.finalView?.built ?? false),
  );
}

/// A campanha acabou sem pódio. É a regra que o "Agora" e o fundo da tela usam
/// juntos.
bool kobCampaignEnded({
  required KobCategoryState state,
  required List<TournamentMatch> categoryMatches,
  required Set<String> myTeamIds,
}) =>
    kobAthleteFocusOf(
      state: state,
      categoryMatches: categoryMatches,
      myTeamIds: myTeamIds,
    ).status ==
    KobCampaignStatus.out;

bool _isPending(TournamentMatch match) =>
    !TournamentMatchStatus.isCompleted(match.status) &&
    !TournamentMatchStatus.isCanceled(match.status);

bool _hasPendingMatch(List<TournamentMatch> matches, Set<String> myTeamIds) =>
    matches.any(
      (m) => _isPending(m) && matchSideOfAnyTeam(m, myTeamIds) != null,
    );

KobAthleteStanding? _standingOf(KobPhasesView view) {
  for (final stage in view.stages.reversed) {
    for (final table in stage.tables) {
      final mine = table.rows.where((row) => row.isMine).firstOrNull;
      if (mine == null) continue;
      return KobAthleteStanding(
        stage: stage.stage,
        groupId: table.groupId,
        hasManyGroups: stage.hasManyGroups,
        groupCount: stage.tables.length,
        place: mine.place,
        row: mine.row,
        started: table.rows.any((row) => row.row.played > 0),
        complete: stage.complete,
        gamesLeft: stage.total - stage.done,
        pendingRests: [
          for (final round in stage.rounds)
            if (round.mySitsOut && round.matches.any(_isPending)) round.round,
        ],
      );
    }
  }
  return null;
}

/// Empate total entre alguém de dentro e alguém de fora do corte, com o atleta
/// no meio.
bool _isTiedAtCut(KobPhasesView view, KobAthleteStanding standing) {
  final table = view.stages[standing.stage - 1].tables
      .firstWhere((t) => t.groupId == standing.groupId);
  final cluster = kobTiedClusters([for (final row in table.rows) row.row])
      .where((ids) => ids.contains(standing.row.teamId))
      .firstOrNull;
  if (cluster == null || cluster.length < 2) return false;
  final passing = table.rows
      .where((row) => cluster.contains(row.teamId) && row.qualifying)
      .length;
  return passing > 0 && passing < cluster.length;
}

KobCampaignStatus _statusOf({
  required KobPhasesView view,
  required KobAthleteStanding? standing,
  required bool hasPendingMatch,
  required bool playedFinal,
  required String? thirdId,
  required Set<String> myTeamIds,
}) {
  if (hasPendingMatch) return KobCampaignStatus.playing;

  final podium = view.podium;
  if (myTeamIds.contains(podium?.champion)) return KobCampaignStatus.champion;
  if (myTeamIds.contains(podium?.runnerUp)) return KobCampaignStatus.runnerUp;
  if (myTeamIds.contains(podium?.third ?? thirdId)) {
    return KobCampaignStatus.third;
  }
  if (playedFinal) return KobCampaignStatus.finalPartner;
  if (standing == null) return KobCampaignStatus.notDrawn;

  final isDecisive = standing.stage == view.config.decisiveStage;
  final nextIsBuilt = isDecisive
      ? view.finalView?.built ?? false
      : view.stages[standing.stage].built;
  if (nextIsBuilt) return KobCampaignStatus.out;
  if (!standing.complete) return KobCampaignStatus.waiting;
  if (_isTiedAtCut(view, standing)) return KobCampaignStatus.tied;

  final qualifies = view.stages[standing.stage - 1].tables
      .expand((table) => table.rows)
      .any((row) => row.isMine && row.qualifying);
  if (!qualifies) return KobCampaignStatus.out;
  return isDecisive ? KobCampaignStatus.finalist : KobCampaignStatus.advanced;
}
