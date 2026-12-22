import '../../../core/links/nexago_links.dart';
import '../../../core/search/search_keywords.dart';
import 'tournament_voting.dart';
import 'tournament_voting_logic.dart';

/// Regras puras da tela de votação (A2–A5, R1): linhas, barras e textos.
/// Espelho de `voting-view.logic.ts` do portal do atleta.

/// Linha de candidato na lista de escolha.
class VotingCandidateRow {
  const VotingCandidateRow({
    required this.candidate,
    required this.state,
    this.pct,
  });

  final VotingCandidate candidate;
  final CandidateRowState state;

  /// `null` = sem número (fora dos líderes, ou placar escondido).
  final int? pct;

  String get uid => candidate.uid;
  bool get enabled => state == CandidateRowState.enabled;
}

int _rowRank(CandidateRowState state) => switch (state) {
      CandidateRowState.enabled => 0,
      CandidateRowState.self => 1,
      CandidateRowState.teammate => 2,
    };

/// Votáveis primeiro (por % e nome), você e o parceiro no fim. A busca
/// ignora acento, caixa e espaços.
List<VotingCandidateRow> votingCandidateRows({
  required VotingStandings standings,
  required String viewerUid,
  required String query,
  required bool showPct,
}) {
  final pctByUid = {
    if (showPct)
      for (final l in standings.leaders) l.uid: l.pct,
  };
  final needle = normalizeSearchTerm(query);
  final rows = [
    for (final c in standings.candidates)
      if (needle.isEmpty || normalizeSearchTerm(c.name).contains(needle))
        VotingCandidateRow(
          candidate: c,
          pct: pctByUid[c.uid],
          state: candidateRowState(
            viewerUid: viewerUid,
            candidate: c,
            all: standings.candidates,
          ),
        ),
  ]..sort((a, b) {
      final byRank = _rowRank(a.state).compareTo(_rowRank(b.state));
      if (byRank != 0) return byRank;
      final byPct = (b.pct ?? -1).compareTo(a.pct ?? -1);
      if (byPct != 0) return byPct;
      return normalizeSearchTerm(a.candidate.name)
          .compareTo(normalizeSearchTerm(b.candidate.name));
    });
  return List.unmodifiable(rows);
}

/// Candidato do voto que a lista deve marcar: só se ainda está na categoria
/// e é votável (quem virou você ou o parceiro não fica marcado).
String? votingPreselectedUid({
  required VotingStandings standings,
  required String viewerUid,
  required VotingBallot? ballot,
}) {
  if (ballot == null) return null;
  final candidate = standings.candidates
      .where((c) => c.uid == ballot.candidateUid)
      .firstOrNull;
  if (candidate == null) return null;
  final state = candidateRowState(
    viewerUid: viewerUid,
    candidate: candidate,
    all: standings.candidates,
  );
  return state == CandidateRowState.enabled ? candidate.uid : null;
}

/// Botão de confirmar da escolha (A2/A4).
class VotingConfirmAction {
  const VotingConfirmAction({
    required this.label,
    required this.enabled,
    required this.keepsCurrentVote,
  });

  final String label;
  final bool enabled;

  /// O voto atual está marcado: nada a confirmar até escolher outro.
  final bool keepsCurrentVote;
}

VotingConfirmAction votingConfirmAction({
  required String? chosenUid,
  required String? chosenName,
  required String? currentVoteUid,
}) {
  if (currentVoteUid != null &&
      (chosenUid == null || chosenUid == currentVoteUid)) {
    return const VotingConfirmAction(
      label: 'Trocar meu voto',
      enabled: false,
      keepsCurrentVote: true,
    );
  }
  if (chosenUid == null || chosenName == null) {
    return const VotingConfirmAction(
      label: 'Confirmar voto',
      enabled: false,
      keepsCurrentVote: false,
    );
  }
  return VotingConfirmAction(
    label: 'Confirmar voto em $chosenName',
    enabled: true,
    keepsCurrentVote: false,
  );
}

/// Barra de "Parcial agora" / "Como ficou".
class VotingBarRow {
  const VotingBarRow({
    required this.name,
    required this.pct,
    this.aggregate = false,
    this.highlight = false,
  });

  final String name;
  final int pct;
  final bool aggregate;
  final bool highlight;
}

/// Parcial em `open`: líderes + "Outros N".
List<VotingBarRow> votingPartialRows(VotingStandings standings) {
  final others = standings.othersCount ?? 0;
  return List.unmodifiable([
    for (final l in standings.leaders) VotingBarRow(name: l.name, pct: l.pct),
    if (others > 0)
      VotingBarRow(
        name: 'Outros $others',
        pct: standings.othersPct ?? 0,
        aggregate: true,
      ),
  ]);
}

/// "Como ficou" (`announced`): vencedores em destaque; `uid` vazio é a
/// linha agregada.
List<VotingBarRow> votingFinalRows(VotingStandings standings) {
  final winners = {for (final w in standings.winners) w.uid};
  return List.unmodifiable([
    for (final r in standings.finalRows)
      VotingBarRow(
        name: r.name,
        pct: r.pct,
        aggregate: r.isAggregate,
        highlight: !r.isAggregate && winners.contains(r.uid),
      ),
  ]);
}

/// "Como foi decidido". Sem os números (fora de `announced`), vazio.
String votingDecidedText(VotingStandings standings) {
  final athletes = standings.athleteVoters;
  final total = standings.athleteTotal;
  final public = standings.publicVoters;
  if (athletes == null || total == null || public == null) return '';
  final verb = athletes == 1 ? 'Votou' : 'Votaram';
  final people = public == 1 ? 'pessoa' : 'pessoas';
  return '$verb $athletes dos $total atletas da categoria (cada voto vale 3) '
      'e $public $people do público (cada voto vale 1). A votação fechou.';
}

/// Candidato da categoria com esse uid; `null` sem uid ou fora da lista.
VotingCandidate? votingCandidate(VotingStandings standings, String? uid) {
  if (uid == null) return null;
  return standings.candidates.where((c) => c.uid == uid).firstOrNull;
}

String? votingCandidateName(VotingStandings standings, String? uid) =>
    votingCandidate(standings, uid)?.name;

String votingInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return '$first$last'.toUpperCase();
}

String votingFirstName(String name) => name.trim().split(RegExp(r'\s+')).first;

/// Link da votação da categoria no portal do atleta (RD7).
Uri votingShareUri(String tournamentId, String categoryId) => Uri.parse(
      '$kAthletePortalBaseUrl/votacao/'
      '${Uri.encodeComponent(tournamentId)}/'
      '${Uri.encodeComponent(categoryId)}',
    );

bool _sameBallot(VotingBallot? a, VotingBallot? b) =>
    a?.candidateUid == b?.candidateUid &&
    a?.pendingPhone == b?.pendingPhone &&
    a?.weight == b?.weight;

/// O voto feito aqui ([local]) pode ceder ao do servidor ([remote])? Sim
/// quando o servidor traz o mesmo candidato (inclusive promovido de pendente a
/// contado em outro lugar) ou um voto diferente do que havia antes do voto
/// ([remoteBeforeCast]: trocado em outro aparelho). Não quando é só o eco do
/// estado de antes, nem um "pendente" sobre o local contado (voto contado
/// nunca volta a pendente no servidor).
bool votingLocalBallotSettled({
  required VotingBallot local,
  required VotingBallot? remote,
  required VotingBallot? remoteBeforeCast,
}) {
  if (remote == null) return false;
  if (remote.candidateUid == local.candidateUid) {
    return !(remote.pendingPhone && !local.pendingPhone);
  }
  return !_sameBallot(remote, remoteBeforeCast);
}
