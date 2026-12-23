import '../../../tournament_voting/domain/tournament_voting.dart';
import '../../../tournament_voting/domain/tournament_voting_card_logic.dart'
    show votingWinnerNames;
import 'tournament_podium_view.dart';

const _awardScope = ' da competição';
const _awardFallback = 'Destaque da categoria';

/// O destaque votado de cada categoria com resultado ANUNCIADO.
///
/// [config] nulo = torneio sem votação. Votação desligada depois do anúncio
/// mantém o resultado, como no card do detalhe do torneio.
Map<String, PodiumAwardView> podiumAwardsFrom({
  required VotingConfig? config,
  required Map<String, VotingStandings> standings,
}) {
  if (config == null) return const {};
  return {
    for (final MapEntry(key: categoryId, value: result) in standings.entries)
      if (result.phase == VotingPhase.announced)
        if (votingWinnerNames(result.winners).trim() case final name
            when name.isNotEmpty)
          categoryId: PodiumAwardView(
            athleteName: name,
            caption: _captionOf(result),
          ),
  };
}

/// "Melhor jogadora, eleita por votação". Nome de prêmio escolhido pelo
/// organizador, ou prêmio dividido, não diz o gênero: fica "por votação".
String _captionOf(VotingStandings result) {
  final label = result.awardLabel.trim();
  final award = label.isEmpty
      ? _awardFallback
      : label.endsWith(_awardScope)
      ? label.substring(0, label.length - _awardScope.length)
      : label;
  final words = award.toLowerCase().split(' ');
  if (result.winners.length > 1) return '$award, por votação';
  if (words.contains('jogadora')) return '$award, eleita por votação';
  if (words.contains('jogador')) return '$award, eleito por votação';
  return '$award, por votação';
}
