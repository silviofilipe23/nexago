import 'dart:ui' show Size;

import 'tournament_voting.dart';
import 'tournament_voting_card_logic.dart';

/// Regras puras do selo no perfil (R2) e do card para compartilhar (R3).

/// Título quando o doc não traz `awardLabel` (o servidor grava por gênero).
const kVotingAwardFallbackLabel = 'Melhor jogador(a) da competição';

const _separator = ' · ';

String _joinFilled(Iterable<String?> parts) => parts
    .map((p) => p?.trim() ?? '')
    .where((p) => p.isNotEmpty)
    .join(_separator);

/// Ano do prêmio: o campo `year`; sem ele, o do anúncio; sem os dois, `null`.
int? votingAwardYear(VotingAward award) =>
    award.year ?? award.announcedAt?.year;

/// "Melhor jogador da competição" (o `awardLabel` do doc).
String votingAwardTitle(VotingAward award) => award.awardLabel.trim().isEmpty
    ? kVotingAwardFallbackLabel
    : award.awardLabel.trim();

/// "{torneio} · {categoria} · {ano}", sem os segmentos que faltam.
String votingAwardSubtitle(VotingAward award) => _joinFilled([
      award.tournamentName,
      award.categoryName,
      votingAwardYear(award)?.toString(),
    ]);

/// "Eleito por votação" (· "Prêmio dividido" no empate).
String votingAwardFootnote(VotingAward award) => award.sharedPrize
    ? 'Eleito por votação${_separator}Prêmio dividido'
    : 'Eleito por votação';

/// Formatos do card: base 360 de largura, capturada em 3×.
enum VotingShareFormat {
  /// 1080×1920.
  story(Size(360, 640), 'Stories'),

  /// 1080×1350.
  feed(Size(360, 450), 'Feed');

  const VotingShareFormat(this.size, this.label);

  final Size size;
  final String label;
}

/// O que o card mostra; vem de [votingShareCardData].
class VotingShareCardData {
  const VotingShareCardData({
    required this.names,
    required this.awardLabel,
    required this.tournamentName,
    required this.categoryName,
    this.year,
    this.photoUrl,
    this.sharedPrize = false,
  });

  /// Todos os vencedores (no prêmio dividido, mais de um).
  final List<String> names;
  final String awardLabel;
  final String tournamentName;
  final String categoryName;
  final int? year;

  /// Foto do vencedor único; `null` no prêmio dividido ou sem foto.
  final String? photoUrl;
  final bool sharedPrize;

  /// "Ana", "Ana e Bia", "Ana, Bia e Cris".
  String get namesText => votingJoinNames(names);

  /// "Copa Areia Dourada · 2027", sem o que faltar.
  String get kicker => _joinFilled([tournamentName, year?.toString()]);
}

/// O usuário está entre os vencedores anunciados da categoria.
bool isVotingWinner(VotingStandings standings, String viewerUid) =>
    viewerUid.isNotEmpty && standings.winners.any((w) => w.uid == viewerUid);

/// Dados do card; `null` quando [viewerUid] não venceu (o card é só dele).
VotingShareCardData? votingShareCardData({
  required VotingStandings standings,
  required String viewerUid,
  required String tournamentName,
  required String categoryName,
}) {
  if (!isVotingWinner(standings, viewerUid)) return null;
  final winners = standings.winners;
  final photo = winners.length == 1 ? winners.first.photoUrl?.trim() : null;
  return VotingShareCardData(
    names: List.unmodifiable(winners.map((w) => w.name)),
    awardLabel: standings.awardLabel.trim().isEmpty
        ? kVotingAwardFallbackLabel
        : standings.awardLabel.trim(),
    tournamentName: tournamentName,
    categoryName: categoryName,
    year: standings.announcedAt?.year,
    photoUrl: photo == null || photo.isEmpty ? null : photo,
    sharedPrize: standings.sharedPrize || winners.length > 1,
  );
}
