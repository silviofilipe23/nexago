/// Decide tudo o que a tela de detalhe do torneio (visual Pôster) mostra.
///
/// Funções puras, com o relógio por parâmetro. Cada peça mora num arquivo
/// irmão `tournament_poster_*.dart`; aqui fica só a montagem.
library;

import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_tournament.dart';
import 'tournament_detail_tabs_logic.dart';
import 'tournament_enrolled_athletes_logic.dart';
import 'tournament_poster_action.dart';
import 'tournament_poster_categories.dart';
import 'tournament_poster_context.dart';
import 'tournament_poster_format.dart';
import 'tournament_poster_game_day.dart';
import 'tournament_poster_header.dart';
import 'tournament_poster_models.dart';
import 'tournament_poster_registration.dart';

const String _beforeDrawFootnote =
    'Grupos, jogos e palpites aparecem aqui quando os confrontos forem '
    'definidos.';

/// Nome que o roster usa para quem ainda não tem perfil carregado.
const String _unnamedAthlete = 'Atleta';

TournamentPosterView buildTournamentPosterView(TournamentPosterInput input) {
  final context = PosterContext(input);
  final categories = buildPosterCategories(context);
  final hasMatchups = tournamentHasDefinedMatchups(context.matches);
  return TournamentPosterView(
    moment: context.moment,
    header: buildPosterHeader(context),
    facts: buildPosterFacts(context),
    venue: buildPosterVenue(context),
    action: buildPosterAction(context, categories),
    capacity: buildPosterCapacity(context),
    myStatus: buildPosterMyStatus(context),
    categories: categories,
    prizes: buildPosterPrizes(context),
    ticket: buildPosterTicket(context),
    liveMatches: buildPosterLiveMatches(context),
    podium: buildPosterPodium(context),
    predictionsOpen: hasMatchups && !context.isCancelled,
    showFocusEntry: !context.isOver && context.myDayCards.isNotEmpty,
    regulation: blankToNull(input.tournament.regulationsText),
    footnote: context.moment == TournamentPosterMoment.upcoming && !hasMatchups
        ? _beforeDrawFootnote
        : null,
  );
}

/// Faixa "Quem já está dentro"; nula sem ninguém confirmado.
PosterTeamsPreview? buildPosterTeamsPreview(
  List<TournamentEnrolledTeam> teams, {
  int max = 6,
}) {
  if (teams.isEmpty) return null;
  final shown = teams.take(max).map(_posterTeam).toList(growable: false);
  return PosterTeamsPreview(
    teams: shown,
    moreCount: teams.length - shown.length,
  );
}

PosterTeam _posterTeam(TournamentEnrolledTeam team) {
  final names = [for (final member in team.members) member.name.trim()];
  final isNamed =
      names.isNotEmpty &&
      names.every((name) => name.isNotEmpty && name != _unnamedAthlete);
  final teamName = posterTeamName(team.displayName);
  return PosterTeam(
    teamId: team.teamId,
    label: isNamed && names.length <= 2
        ? joinWithAnd([for (final name in names) name.split(' ').first])
        : teamName,
    fullName: isNamed ? joinWithAnd(names) : teamName,
    members: [
      for (final member in team.members)
        PosterAvatar(initials: member.initials, photoUrl: member.photoUrl),
    ],
  );
}
