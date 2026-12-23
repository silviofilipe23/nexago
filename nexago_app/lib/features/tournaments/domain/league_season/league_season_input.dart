import 'package:flutter/foundation.dart';

import '../league_ranking_models.dart';
import '../tournament_discovery_models.dart';

/// Tudo o que entra na decisão do detalhe da liga. O relógio vem por
/// parâmetro.
@immutable
class LeagueSeasonInput {
  const LeagueSeasonInput({
    required this.league,
    required this.now,
    this.tournamentsById = const {},
    this.teamEntries = const [],
    this.athleteEntries = const [],
    this.teamNames = const {},
    this.athleteNames = const {},
    this.viewerTeamIds = const {},
    this.viewerUid = '',
    this.viewerGender,
  });

  final DiscoveryLeague league;
  final DateTime now;

  /// Torneios do catálogo pelo id. Id de etapa que não está aqui é ignorado.
  final Map<String, DiscoveryTournament> tournamentsById;

  /// O ranking da liga inteira, de todas as categorias.
  final List<LeagueTeamRankingEntry> teamEntries;
  final List<LeagueAthleteRankingEntry> athleteEntries;

  /// `teamId` -> nome exibível como o app já monta ("Bia Rezende / Lara
  /// Couto", ou o nome próprio da equipe). Quem falta aparece como "Dupla".
  final Map<String, String> teamNames;

  /// `uid` -> nome exibível. Quem falta aparece como "Atleta".
  final Map<String, String> athleteNames;

  /// Equipes de quem olha; vazio deslogado.
  final Set<String> viewerTeamIds;
  final String viewerUid;

  /// Valor cru do perfil ("Feminino", "Masculino"); nulo sem perfil.
  final String? viewerGender;
}
