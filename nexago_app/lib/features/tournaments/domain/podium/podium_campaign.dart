import '../kob/kob_labels.dart';
import '../tournament_group_standings_logic.dart';
import '../tournament_match.dart';
import '../tournament_matches_logic.dart';
import 'podium_match_reading.dart';
import 'podium_words.dart';
import 'tournament_podium_view.dart';

/// Etapas que cabem na escadinha da campanha.
const int kPodiumCampaignMaxStages = 4;

const _won = 'venceu';
const _lost = 'perdeu';
const _advanced = 'avançou';
const _stayed = 'não avançou';

/// As partidas encerradas de uma equipe, da primeira à que definiu a
/// colocação.
List<TournamentMatch> podiumMatchesOf(
  List<TournamentMatch> categoryMatches,
  String teamId,
) {
  final played = [
    for (final m in categoryMatches)
      if (wasPlayedBy(m, teamId)) m,
  ];
  return played..sort((a, b) {
    final byPhase = _phaseOrder(a).compareTo(_phaseOrder(b));
    return byPhase != 0 ? byPhase : a.matchNumber.compareTo(b.matchNumber);
  });
}

/// Grupo, mata-mata, decisão: a numeração das partidas pode não acompanhar.
int _phaseOrder(TournamentMatch match) {
  if (isPodiumFinal(match) || isPodiumThirdPlace(match)) return 2;
  return match.isPoolMatch ? 0 : 1;
}

/// A campanha de [teamId] em até [kPodiumCampaignMaxStages] etapas. `null` sem
/// partida encerrada.
PodiumCampaignView? buildPodiumCampaign({
  required List<TournamentMatch> categoryMatches,
  required String teamId,
  required PodiumWords words,
}) {
  final played = podiumMatchesOf(categoryMatches, teamId);
  if (played.isEmpty) return null;

  final builder = _CampaignBuilder(
    categoryMatches: categoryMatches,
    played: played,
    teamId: teamId,
    words: words,
  );
  return PodiumCampaignView(
    summary: builder.summary,
    stages: _withDecisive(_fitStages(builder.stages)),
  );
}

typedef _Stage = ({
  String score,
  String label,
  String outcome,
  String? matchId,

  /// Resumo do grupo: fica mesmo quando as etapas não cabem.
  bool isGroup,

  /// Define a colocação da equipe. Só a final jogada como parceiro não define.
  bool decides,
});

List<_Stage> _fitStages(List<_Stage> stages) {
  if (stages.length <= kPodiumCampaignMaxStages) return stages;
  final keepsGroup = stages.first.isGroup;
  final room = kPodiumCampaignMaxStages - (keepsGroup ? 1 : 0);
  return [
    if (keepsGroup) stages.first,
    ...stages.sublist(stages.length - room),
  ];
}

List<PodiumCampaignStageView> _withDecisive(List<_Stage> stages) {
  final decisive = stages.lastIndexWhere((s) => s.decides);
  return [
    for (final (i, stage) in stages.indexed)
      PodiumCampaignStageView(
        score: stage.score,
        label: stage.label,
        outcome: stage.outcome,
        isDecisive: i == decisive,
        matchId: stage.matchId,
      ),
  ];
}

class _CampaignBuilder {
  _CampaignBuilder({
    required this.categoryMatches,
    required this.played,
    required this.teamId,
    required this.words,
  });

  final List<TournamentMatch> categoryMatches;
  final List<TournamentMatch> played;
  final String teamId;
  final PodiumWords words;

  bool get _isKingOfCourt => played.every((m) => m.isKingOfCourt);

  int _winsIn(List<TournamentMatch> matches) =>
      matches.where((m) => wasWonBy(m, teamId)).length;

  /// "5 jogos, 3 vitórias". A rodada King of the Court não tem vitória: conta
  /// rodadas.
  String get summary {
    final total = played.length;
    if (_isKingOfCourt) return total == 1 ? '1 rodada' : '$total rodadas';
    final wins = _winsIn(played);
    final games = total == 1 ? '1 jogo' : '$total jogos';
    return switch (wins) {
      0 => '$games, nenhuma vitória',
      1 => '$games, 1 vitória',
      _ => '$games, $wins vitórias',
    };
  }

  List<_Stage> get stages {
    if (_isKingOfCourt) return [for (final m in played) _kingOfCourtStage(m)];
    if (played.any((m) => m.isKingOfBeach)) return _kingOfBeachStages();
    final group = [
      for (final m in played)
        if (m.isPoolMatch) m,
    ];
    return [
      if (group.isNotEmpty) _groupStage(group),
      for (final m in played)
        if (!m.isPoolMatch) _matchStage(m),
    ];
  }

  String _record(List<TournamentMatch> matches) {
    final wins = _winsIn(matches);
    return '${wins}V ${matches.length - wins}D';
  }

  _Stage _matchStage(TournamentMatch match) {
    final isPartner = isFinalPartner(match, teamId);
    return (
      score: podiumScoreFor(match, teamId),
      label: podiumPhaseOf(match, categoryMatches).label,
      outcome: isPartner
          ? 'como ${words.partner}'
          : (wasWonBy(match, teamId) ? _won : _lost),
      matchId: match.id,
      isGroup: false,
      decides: !isPartner,
    );
  }

  _Stage _groupStage(List<TournamentMatch> group) {
    final poolIds = {for (final m in group) m.poolId.trim()};
    final isSinglePool = poolIds.length == 1;
    final rank = isSinglePool ? _rankInPool(poolIds.single) : null;
    return (
      score: _record(group),
      label: isSinglePool
          ? podiumPhaseOf(group.first, categoryMatches).label
          : 'Grupos',
      outcome: rank != null
          ? '$rankº do grupo'
          : (_isDrawnAfterGroups ? _advanced : _stayed),
      matchId: null,
      isGroup: true,
      decides: true,
    );
  }

  /// Escalada fora do grupo, mesmo em partida cancelada ou por jogar: quem foi
  /// para o mata-mata se classificou.
  bool get _isDrawnAfterGroups => categoryMatches.any(
    (m) => !m.isPoolMatch && matchInvolvesTeam(m, teamId),
  );

  /// A mesma classificação da tabela de grupos do app. `null` com jogo do
  /// grupo por encerrar: a posição ainda não é um fato.
  int? _rankInPool(String poolId) {
    final pool = [
      for (final m in categoryMatches)
        if (m.isPoolMatch && m.poolId.trim() == poolId) m,
    ];
    // `computePoolStandings` conta que o vencedor é um dos dois lados.
    final isConsistent = pool
        .where((m) => m.isCompleted)
        .every((m) => m.winnerSide != null);
    final teamIds = teamIdsInPool(pool);
    if (!isConsistent || !isPoolRoundRobinComplete(poolId, teamIds, pool)) {
      return null;
    }
    final index = computePoolStandings(poolId, teamIds, pool).indexOf(teamId);
    return index < 0 ? null : index + 1;
  }

  /// Rei/Rainha da Praia: um resumo por fase, porque a dupla muda a cada
  /// rodada e o que classifica é a soma.
  List<_Stage> _kingOfBeachStages() {
    final phases = {
      for (final m in played)
        if (m.kob?.stage case final stage?) stage,
    }.toList()..sort();
    final finals = [
      for (final m in played)
        if (isPodiumFinal(m)) m,
    ];
    return [
      for (final phase in phases)
        (
          score: _record([
            for (final m in played)
              if (m.kob?.stage == phase) m,
          ]),
          label: kobStageName(phase),
          outcome: _isDrawnAfterStage(phase) ? _advanced : _stayed,
          matchId: null,
          isGroup: false,
          decides: true,
        ),
      for (final m in finals) _matchStage(m),
    ];
  }

  /// Escalada numa fase seguinte ou finalista, com o jogo encerrado ou não. O
  /// parceiro da final foi escolhido: isso não é ter avançado.
  bool _isDrawnAfterStage(int stage) => categoryMatches.any((m) {
    final kob = m.kob;
    if (kob == null) return false;
    if (kob.isFinal) return kob.finalistA == teamId || kob.finalistB == teamId;
    return (kob.stage ?? 0) > stage && kob.sideOf(teamId) != null;
  });

  _Stage _kingOfCourtStage(TournamentMatch match) => (
    score: '${match.kocStandingTeamIds.indexOf(teamId) + 1}º',
    label: podiumPhaseOf(match, categoryMatches).label,
    outcome: 'de ${words.entriesLabel(match.kocStandingTeamIds.length)}',
    matchId: match.id,
    isGroup: false,
    decides: true,
  );
}
