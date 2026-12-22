import 'package:flutter/material.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';

import '../tournament_match_card_players.dart';
import '../tournament_match_card_view_model.dart';
import '../tournament_team.dart';

/// Cor neutra do avatar de uma vaga ainda sem atleta.
const _vacantAvatarColor = Color(0xFF8A94A6);

const _vacantPlayer = TournamentMatchCardPlayerViewModel(
  initials: '?',
  avatarColor: _vacantAvatarColor,
);

/// Um lado de uma partida do Rei/Rainha da Praia: os dois atletas que formam a
/// dupla NESTA rodada, cada um vindo da sua equipe solo (a inscrição).
///
/// A chave de lado da partida (`kobside_…`) não tem doc em `teams`; sem montar
/// o lado pelo elenco o card ficaria sem foto e a mesa sem saber quem saca.
///
/// Vaga (fase ainda não montada): devolve o rótulo gravado pelo servidor
/// ("1º classificado / 4º classificado") com avatares neutros, em vez de
/// transformar "parceiro" num atleta de inicial "P".
TournamentMatchCardTeamViewModel kobSideViewModel({
  required List<String> soloTeamIds,
  required String? description,
  required String fallback,
  required Map<String, TournamentTeam> teams,
  required Map<String, AppUserProfile> profiles,
}) {
  final label = safeMatchTeamDescription(description) ?? fallback;
  if (soloTeamIds.isEmpty) {
    return TournamentMatchCardTeamViewModel(
      displayName: label,
      players: const [_vacantPlayer, _vacantPlayer],
    );
  }

  final uids = <String>[];
  final players = <TournamentMatchCardPlayerViewModel>[];
  for (final teamId in soloTeamIds) {
    final team = teams[teamId];
    final athlete = team == null
        ? const <TournamentMatchCardPlayerViewModel>[]
        : playersFromTeam(team, profiles);
    if (team == null || athlete.isEmpty) continue;
    uids.add(team.memberIds.first);
    players.add(athlete.first);
  }

  // Sem todas as equipes solo carregadas, o rótulo do servidor já traz os dois
  // nomes: melhor ele inteiro do que meio elenco.
  if (players.length != soloTeamIds.length) {
    return TournamentMatchCardTeamViewModel(
      displayName: label,
      players: playersFromDisplayName(label),
    );
  }

  final names = [for (final player in players) player.name];
  return TournamentMatchCardTeamViewModel(
    displayName:
        names.every((name) => name.isNotEmpty) ? names.join(' / ') : label,
    players: players,
    rosterSize: players.length,
    rosterNames: names,
    rosterUids: uids,
  );
}
