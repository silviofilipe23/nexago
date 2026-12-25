import '../kob/kob_labels.dart';
import '../tournament_group_standings_logic.dart';
import '../tournament_live_stream.dart';
import '../tournament_match.dart';
import '../tournament_match_display.dart';
import '../tournament_matches_logic.dart';

/// "3 quadras ao vivo": o título da seção Arena.
///
/// Conta QUADRAS, não partidas: se o dado trouxer dois jogos abertos na mesma
/// quadra (a mesa esqueceu de encerrar um), o título não inventa uma quadra a
/// mais. Jogo sem quadra marcada conta como uma, porque em alguma ele está.
///
/// Com a transmissão no ar ([streaming]) e nenhum jogo em quadra, "Nenhum jogo"
/// em cima do vídeo AO VIVO pareceria erro: o que está ao vivo é a arena.
String focusArenaTitle(List<TournamentMatch> live, {bool streaming = false}) {
  String nameOf(TournamentMatch m) => matchCourtLabelForCard(m).toLowerCase();

  // Parte dos jogos pode vir só com o nome da quadra: "1" com id e "Quadra 1"
  // sem id são a mesma.
  final idByName = {
    for (final m in live)
      if (m.courtId.trim().isNotEmpty) nameOf(m): m.courtId.trim(),
  }..remove('');
  final courts = <String>{};
  var unknown = 0;
  for (final m in live) {
    final id = m.courtId.trim();
    final name = nameOf(m);
    if (id.isEmpty && name.isEmpty) {
      unknown++;
    } else {
      courts.add(id.isNotEmpty ? id : idByName[name] ?? name);
    }
  }
  return switch (courts.length + unknown) {
    0 => streaming ? 'Arena ao vivo' : 'Nenhum jogo agora',
    1 => '1 quadra ao vivo',
    final n => '$n quadras ao vivo',
  };
}

/// A câmera do torneio está NESTA partida?
///
/// Live sem quadra definida não aponta para jogo nenhum: ela fica no bloco da
/// transmissão, e nenhum cartão promete um vídeo que pode ser de outra quadra.
bool focusArenaIsOnCamera(
  TournamentLiveStream? stream,
  TournamentMatch match,
) =>
    stream != null &&
    stream.courtId != null &&
    match.isInProgress &&
    stream.showsCourt(match.courtId);

/// O que está em quadra, na ordem dos cartões: a partida com câmera, depois a do
/// atleta, depois o resto na ordem em que veio.
List<TournamentMatch> focusArenaLiveOrder(
  List<TournamentMatch> live, {
  required TournamentLiveStream? stream,
  required Set<String> myTeamIds,
}) {
  int rank(TournamentMatch m) => focusArenaIsOnCamera(stream, m)
      ? 0
      : matchInvolvesAnyTeam(m, myTeamIds)
      ? 1
      : 2;
  return [for (var r = 0; r <= 2; r++) ...live.where((m) => rank(m) == r)];
}

/// A fase, na caixa normal: "Grupo B", "Quartas de final", "Final".
///
/// Não usa `matchPhaseDisplayLabel`, que devolve tudo em caixa alta para as
/// etiquetas em mono.
String focusArenaPhaseLabel(
  TournamentMatch match, {
  List<TournamentMatch> categoryMatches = const [],
}) {
  if (match.isKingOfCourt) return kingOfCourtPhaseLabel(match);
  final kob = match.kob;
  if (kob != null) return kobRoundLabel(kob, match.round);
  if (match.isPoolMatch) {
    return match.poolId.trim().isEmpty ? '' : poolLabelForId(match.poolId);
  }
  bool isKnockout(TournamentMatch m) =>
      m.matchType.trim().toLowerCase() == 'knockout';
  if (isKnockout(match)) {
    final inRound = categoryMatches
        .where((m) => isKnockout(m) && m.round == match.round)
        .length;
    if (inRound > 0) return knockoutPhaseLabelForMatchCount(inRound);
  }
  return matchRoundLabel(match);
}

/// O texto de uma partida na fila "A seguir".
class FocusArenaQueueText {
  const FocusArenaQueueText({required this.title, required this.meta});

  /// "Bruno & Dudu × Téo & Guga"; a categoria quando nenhum lado está definido.
  final String title;

  /// "Quadra 1 · Jogo 15 · Masculino C · Grupo B".
  final String meta;
}

/// [sideA] e [sideB] são os nomes já prontos, ou `null` no lado sem dupla. Na
/// rodada King of the Court não há nomes na fita: [isMine] diz que é a do atleta.
FocusArenaQueueText focusArenaQueueTextOf(
  TournamentMatch match, {
  required String? sideA,
  required String? sideB,
  required String categoryName,
  required String phase,
  bool isMine = false,
}) {
  final court = matchCourtLabelForCard(match);
  final category = categoryName.trim();
  final hasDuel = !match.isKingOfCourt && (sideA != null || sideB != null);
  final title = hasDuel
      ? '${sideA ?? 'A definir'} × ${sideB ?? 'a definir'}'
      : match.isKingOfCourt
      ? (isMine ? 'Sua rodada' : phase)
      : category;

  return FocusArenaQueueText(
    title: title.isEmpty ? 'Confronto a definir' : title,
    meta: [
      court.isEmpty ? 'Quadra a definir' : court,
      // Na rodada KOTC o número é o da rodada, que o título já traz.
      if (match.matchNumber > 0 && !match.isKingOfCourt)
        'Jogo ${match.matchNumber}',
      if (category.isNotEmpty && category != title) category,
      if (phase.isNotEmpty && phase != title) phase,
    ].join(' · '),
  );
}
