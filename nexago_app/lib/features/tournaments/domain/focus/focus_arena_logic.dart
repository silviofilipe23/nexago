import '../kob/kob_labels.dart';
import '../tournament_group_standings_logic.dart';
import '../tournament_live_stream.dart';
import '../tournament_match.dart';
import '../tournament_match_card_row.dart';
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
  final courts = <String>{};
  var unknown = 0;
  for (final m in live) {
    final id = m.courtId.trim();
    final court = id.isNotEmpty ? id : (m.courtName ?? '').trim().toLowerCase();
    if (court.isEmpty) {
      unknown++;
    } else {
      courts.add(court);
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

  /// "Quadra 1 · Jogo 15 · Masculino C".
  final String meta;
}

/// [sideA] e [sideB] são os nomes já prontos, ou `null` no lado sem dupla.
FocusArenaQueueText focusArenaQueueTextOf(
  TournamentMatch match, {
  required String? sideA,
  required String? sideB,
  required String categoryName,
  required String phase,
}) {
  final court = matchCourtLabelForCard(match);
  final category = categoryName.trim();
  final hasDuel = !match.isKingOfCourt && (sideA != null || sideB != null);
  final title = hasDuel
      ? '${sideA ?? 'A definir'} × ${sideB ?? 'a definir'}'
      : match.isKingOfCourt
      ? phase
      : category;
  final showsPhase = !match.isPoolMatch && phase.isNotEmpty;

  return FocusArenaQueueText(
    title: title.isEmpty ? 'Confronto a definir' : title,
    meta: [
      court.isEmpty ? 'Quadra a definir' : court,
      // Na rodada KOTC o número é o da rodada, que o título já traz.
      if (match.matchNumber > 0 && !match.isKingOfCourt)
        'Jogo ${match.matchNumber}',
      if (category.isNotEmpty && category != title) category,
      // O grupo fica de fora: com quadra, jogo e categoria a linha já está
      // cheia, e quem acompanha de fora procura o jogo, não o grupo.
      if (showsPhase && phase != title) phase,
    ].join(' · '),
  );
}

/// Final e 3º lugar guardam o ouro e o bronze do resto do app.
TournamentMatchRowStage? focusArenaStageOf(TournamentMatch match) {
  if (match.poolId.trim().isNotEmpty || match.isKingOfCourt) return null;
  return switch (matchRoundLabel(match)) {
    'Final' || 'Grand Final' => TournamentMatchRowStage.grandFinal,
    '3º lugar' => TournamentMatchRowStage.thirdPlace,
    _ => null,
  };
}
