import '../tournament_match.dart';

/// Quem disputou a categoria: as equipes escaladas nas partidas (no Rei/Rainha
/// da Praia, os atletas). A contagem de inscrições não serve, porque inclui
/// quem não pagou. Vaga por definir vem com o id vazio e não conta.
Set<String> entrantsOf(List<TournamentMatch> categoryMatches) => {
  for (final match in categoryMatches) ...[
    ...match.scheduleTeamIds,
    for (final id in match.kob?.sitsOut ?? const <String>[])
      if (id.trim().isNotEmpty) id.trim(),
  ],
};
