import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../../../../core/time/nexago_event_timezone.dart';
import '../../../athlete/domain/athlete_public_profile_models.dart';
import '../tournament_match.dart';
import '../tournament_match_display.dart';
import '../tournament_match_status.dart';
import 'team_public_profile_logic.dart';
import 'team_public_profile_models.dart';

/// Leituras do histórico para a tela do perfil da equipe: a fase atual, o
/// gráfico "Até onde chegou", as campanhas por ano e o saldo de confrontos.
/// Só contas sobre o que `TeamMatchHistoryBundle` já traz; nada consulta.

/// "ADULTO" → "Adulto", "SUB 23" → "Sub 23".
String teamProfileSentenceCase(String label) {
  final text = label.trim();
  if (text.isEmpty) return '';
  return text[0].toUpperCase() + text.substring(1).toLowerCase();
}

/// "Avançado · Brasília · DF": a segunda linha da capa. Idade e gênero ficam
/// em [teamProfileRosterSummary], ao lado do título "Atletas".
String teamProfileStageTags(TeamPublicProfile profile) {
  final category = [profile.player1, profile.player2]
      .map((player) => player?.category?.trim() ?? '')
      .firstWhere((category) => category.isNotEmpty, orElse: () => '');
  final location = teamProfileLocationLabel(profile.player1, profile.player2);
  return [category, location].where((part) => part.isNotEmpty).join(' · ');
}

/// "2 · Adulto · Masculino".
String teamProfileRosterSummary(TeamPublicProfile profile) {
  final age = athleteAgeCategoryLabel(
    profile.player1?.birthDate ?? profile.player2?.birthDate,
  );
  final gender = teamProfileGenderLabel(profile.loadedProfiles);
  return [
    '${profile.members.length}',
    teamProfileSentenceCase(age),
    teamProfileSentenceCase(gender),
  ].where((part) => part.isNotEmpty).join(' · ');
}

/// Os últimos jogos decididos e o embalo da equipe.
class TeamRecentForm {
  const TeamRecentForm({
    this.lastResults = const [],
    this.streak = 0,
    this.wins = 0,
    this.losses = 0,
  });

  /// Do mais recente ao mais antigo; `true` = vitória.
  final List<bool> lastResults;

  /// Resultados iguais em sequência, contando do último jogo.
  final int streak;

  /// Do histórico inteiro, não só de [lastResults].
  final int wins;
  final int losses;

  bool get isEmpty => lastResults.isEmpty;

  /// O último jogo foi vitória. Falso sem jogos.
  bool get isWinning => lastResults.isNotEmpty && lastResults.first;

  String get streakLabel {
    if (isEmpty) return '';
    if (streak == 1) return isWinning ? 'Vem de vitória' : 'Vem de derrota';
    return isWinning
        ? '$streak vitórias seguidas'
        : '$streak derrotas seguidas';
  }

  String get totalLabel => '${wins}V · ${losses}D no total';
}

/// Jogo encerrado sem vencedor gravado não é vitória nem derrota: fica fora.
TeamRecentForm buildTeamRecentForm({
  required List<TournamentMatch> matches,
  required String teamId,
  int limit = 5,
}) {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final decided =
      matches
          .where(
            (match) =>
                TournamentMatchStatus.isCompleted(match.status) &&
                (match.winnerId?.trim().isNotEmpty ?? false),
          )
          .toList()
        ..sort(
          (a, b) => (playedAtForMatch(b) ?? epoch).compareTo(
            playedAtForMatch(a) ?? epoch,
          ),
        );
  if (decided.isEmpty) return const TeamRecentForm();

  final results = [for (final m in decided) m.athleteTeamWon(teamId)];
  final wins = results.where((won) => won).length;
  return TeamRecentForm(
    lastResults: results.take(limit).toList(),
    streak: results.takeWhile((won) => won == results.first).length,
    wins: wins,
    losses: results.length - wins,
  );
}

/// Até onde a campanha foi, da fase de grupos ao título.
enum TeamCampaignStage {
  early('primeiras fases'),
  round32('32 avos'),
  round16('oitavas'),
  quarter('quartas'),
  semi('semifinal'),
  finalist('final'),
  champion('campeã');

  const TeamCampaignStage(this.spokenLabel);

  /// Por extenso, para o leitor de tela.
  final String spokenLabel;
}

/// Lê o `resultLabel` de `buildTeamCampaigns`. Quem perdeu a disputa de 3º
/// chegou à semifinal; rótulo que não é fase de mata-mata ("Grupos",
/// "Rodada 2") conta como as primeiras fases.
TeamCampaignStage teamCampaignStage(String resultLabel) =>
    switch (resultLabel.trim()) {
      final label when _isThirdPlace(label) => TeamCampaignStage.semi,
      '1º' => TeamCampaignStage.champion,
      'F' => TeamCampaignStage.finalist,
      'SF' => TeamCampaignStage.semi,
      'QF' => TeamCampaignStage.quarter,
      'O16' => TeamCampaignStage.round16,
      'R32' => TeamCampaignStage.round32,
      _ => TeamCampaignStage.early,
    };

bool _isThirdPlace(String label) => label.toLowerCase().contains('3º lugar');

/// A sigla que cabe na coluna do resultado (até quatro letras).
String teamCampaignShortLabel(String resultLabel) {
  final label = resultLabel.trim();
  if (_isThirdPlace(label)) return 'SF';
  if (label.length <= 4) return label;
  final lower = label.toLowerCase();
  if (lower.contains('grupo')) return 'GR';
  final round = RegExp(r'^rodada (\d+)$').firstMatch(lower);
  if (round != null) return 'R${round.group(1)}';
  return label.substring(0, 3).toUpperCase();
}

/// "dez 2026"; vazio sem data.
String teamCampaignDateLabel(DateTime? playedAt) => playedAt == null
    ? ''
    : _monthFormat(
        'MMM yyyy',
      ).format(toNexagoEventLocal(playedAt)).replaceAll('.', '');

DateFormat _monthFormat(String pattern) => DateFormat(pattern, 'pt_BR');

/// As campanhas de um ano, na ordem em que chegaram.
class TeamCampaignYear {
  const TeamCampaignYear({required this.year, required this.campaigns});

  /// Nulo para as campanhas sem data.
  final int? year;
  final List<TeamCampaignEntry> campaigns;

  String get title => year == null ? 'Sem data' : '$year';

  String get countLabel =>
      campaigns.length == 1 ? '1 torneio' : '${campaigns.length} torneios';
}

/// Espera as campanhas da mais recente para a mais antiga (sem data no fim),
/// como `buildTeamCampaigns` entrega.
List<TeamCampaignYear> groupTeamCampaignsByYear(
  List<TeamCampaignEntry> campaigns,
) {
  final byYear = <int?, List<TeamCampaignEntry>>{};
  for (final campaign in campaigns) {
    final playedAt = campaign.playedAt;
    final year = playedAt == null ? null : toNexagoEventLocal(playedAt).year;
    byYear.putIfAbsent(year, () => []).add(campaign);
  }
  return [
    for (final MapEntry(key: year, value: entries) in byYear.entries)
      TeamCampaignYear(year: year, campaigns: entries),
  ];
}

/// Um torneio no gráfico "Até onde chegou".
class TeamReachPoint {
  const TeamReachPoint({
    required this.stage,
    required this.label,
    required this.monthLabel,
    required this.height,
    required this.isDip,
  });

  final TeamCampaignStage stage;

  /// "1º", "SF".
  final String label;

  /// "abr 26" quando o ano muda em relação ao ponto anterior; senão "jun".
  final String monthLabel;

  /// 0 = a fase mais baixa do gráfico; 1 = campeã.
  final double height;

  /// Nenhum vizinho está abaixo: o rótulo vai embaixo do ponto, fora do
  /// caminho da linha.
  final bool isDip;
}

/// Os [limit] torneios mais recentes com data, do mais antigo ao mais novo.
///
/// O chão do gráfico é oitavas; só desce se alguma campanha parou antes disso.
List<TeamReachPoint> buildTeamReachPoints(
  List<TeamCampaignEntry> campaigns, {
  int limit = 8,
}) {
  final dated = campaigns
      .where((campaign) => campaign.playedAt != null)
      .take(limit)
      .toList()
      .reversed
      .toList();
  if (dated.isEmpty) return const [];

  final stages = [for (final c in dated) teamCampaignStage(c.resultLabel)];
  final floor = stages
      .map((stage) => stage.index)
      .fold(TeamCampaignStage.round16.index, math.min);
  final span = TeamCampaignStage.champion.index - floor;

  int levelAt(int index) => index < 0 || index >= stages.length
      ? TeamCampaignStage.values.length
      : stages[index].index;

  final dates = [for (final c in dated) toNexagoEventLocal(c.playedAt!)];
  return [
    for (final (i, campaign) in dated.indexed)
      TeamReachPoint(
        stage: stages[i],
        label: teamCampaignShortLabel(campaign.resultLabel),
        monthLabel: _monthFormat(
          i == 0 || dates[i].year != dates[i - 1].year ? 'MMM yy' : 'MMM',
        ).format(dates[i]).replaceAll('.', ''),
        height: (stages[i].index - floor) / span,
        isDip:
            stages[i] != TeamCampaignStage.champion &&
            levelAt(i - 1) >= stages[i].index &&
            levelAt(i + 1) >= stages[i].index,
      ),
  ];
}

/// Contra quantos adversários a equipe leva vantagem, empata ou fica atrás.
class TeamHeadToHeadBalance {
  const TeamHeadToHeadBalance({this.ahead = 0, this.tied = 0, this.behind = 0});

  final int ahead;
  final int tied;
  final int behind;

  int get opponents => ahead + tied + behind;
}

TeamHeadToHeadBalance buildTeamHeadToHeadBalance(
  List<TeamHeadToHeadEntry> entries,
) {
  int count(bool Function(int balance) test) =>
      entries.where((e) => test(e.wins - e.losses)).length;
  return TeamHeadToHeadBalance(
    ahead: count((balance) => balance > 0),
    tied: count((balance) => balance == 0),
    behind: count((balance) => balance < 0),
  );
}

enum TeamProfileHistoryStatus { loading, ready, failed }

/// Tudo o que a tela mostra do histórico, já calculado.
class TeamProfileHistoryView {
  const TeamProfileHistoryView._({
    required this.status,
    required this.stats,
    this.campaigns = const [],
    this.headToHead = const [],
    this.form = const TeamRecentForm(),
  });

  /// Enquanto o histórico não chega (ou se ele falhar), só os pontos do
  /// ranking são conhecidos.
  factory TeamProfileHistoryView.pending({
    required int rankingPoints,
    bool failed = false,
  }) => TeamProfileHistoryView._(
    status: failed
        ? TeamProfileHistoryStatus.failed
        : TeamProfileHistoryStatus.loading,
    stats: TeamProfileStats(points: rankingPoints),
  );

  factory TeamProfileHistoryView.from({
    required TeamMatchHistoryBundle history,
    required String teamId,
    required int rankingPoints,
  }) => TeamProfileHistoryView._(
    status: TeamProfileHistoryStatus.ready,
    stats: buildTeamProfileStats(
      matches: history.matches,
      teamId: teamId,
      rankingPoints: rankingPoints,
    ),
    campaigns: buildTeamCampaigns(
      matches: history.matches,
      teamId: teamId,
      tournamentNames: history.tournamentNames,
    ),
    headToHead: buildTeamHeadToHead(
      matches: history.matches,
      teamId: teamId,
      teamDisplayNames: history.teamDisplayNames,
    ),
    form: buildTeamRecentForm(matches: history.matches, teamId: teamId),
  );

  final TeamProfileHistoryStatus status;
  final TeamProfileStats stats;

  /// Da mais recente para a mais antiga.
  final List<TeamCampaignEntry> campaigns;
  final List<TeamHeadToHeadEntry> headToHead;
  final TeamRecentForm form;

  bool get isReady => status == TeamProfileHistoryStatus.ready;
  bool get isLoading => status == TeamProfileHistoryStatus.loading;
}
