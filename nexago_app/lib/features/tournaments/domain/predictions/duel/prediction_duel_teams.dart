import '../../../../../core/profiles/app_user_profile.dart';
import '../../../../../core/text/safe_display_text.dart';
import '../../tournament_match_card_view_model.dart';
import 'prediction_duel_view.dart';

const _maxAthletes = 5;
const _largeRosterFrom = 3;
const _unnamedAthlete = 'Atleta';
const _unnamedTeam = 'Equipe';

/// O que um lado do jogo mostra, seja qual for a frase.
typedef PredictionDuelRoster = ({
  String name,
  List<PredictionDuelAthlete> athletes,

  /// Um atleta só: a frase vai no singular ("Venceu", "Perdeu para").
  bool isSolo,
});

/// Dupla é chamada pelos primeiros nomes. Trio em diante, pelo nome da equipe
/// quando ela tem um.
PredictionDuelRoster duelRosterOf(
  TournamentMatchCardTeamViewModel team, {
  required String teamId,
}) {
  final label = _teamLabelOf(team, teamId);
  final players = _playersOf(team);
  final onlyLabel =
      team.rosterNames.isEmpty &&
      (players.isEmpty ||
          (players.length == 1 && _isBlankOr(players.single.name, label)));
  if (onlyLabel) {
    return (
      name: label,
      athletes: [
        PredictionDuelAthlete(
          label: '',
          initials: initialsFromDisplayName(label),
        ),
      ],
      isSolo: team.rosterSize == 1,
    );
  }
  final firstNames = [for (final player in players) _firstNameOf(player.name)];
  final hasOwnName = players.length >= _largeRosterFrom && !label.contains('/');
  return (
    name: hasOwnName ? label : joinDuelNames(firstNames),
    athletes: [
      for (final (index, player) in players.take(_maxAthletes).indexed)
        PredictionDuelAthlete(
          label: firstNames[index],
          initials: player.initials,
          photoUrl: player.photoUrl,
        ),
    ],
    isSolo: players.length == 1,
  );
}

/// "Lu", "Lu e Pri", "Lu, Pri e Bel".
String joinDuelNames(List<String> names) => names.length < 2
    ? names.join()
    : '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';

typedef _Player = ({String name, String initials, String? photoUrl});

/// `players` só espelha os dois primeiros da equipe; do terceiro em diante
/// restam os nomes do elenco, sem foto.
List<_Player> _playersOf(TournamentMatchCardTeamViewModel team) {
  final byName = {for (final player in team.players) player.name: player};
  final names = team.rosterNames.length > team.players.length
      ? team.rosterNames
      : [for (final player in team.players) player.name];
  return [
    for (final (index, name) in names.indexed)
      () {
        final player = names.length == team.players.length
            ? team.players[index]
            : byName[name];
        return (
          name: name,
          initials: _initialsOf(player?.initials, name),
          photoUrl: _nonEmpty(player?.avatarUrl),
        );
      }(),
  ];
}

String _initialsOf(String? initials, String name) {
  final known = initials?.trim() ?? '';
  return known.isEmpty || known == '?' ? initialsFromDisplayName(name) : known;
}

/// O e-mail é o último recurso de quem não tem nome no perfil, e aqui todos
/// veem: vira "Atleta".
String _firstNameOf(String name) {
  final readable = readableNameCandidate(name);
  if (readable == null || readable.contains('@')) return _unnamedAthlete;
  return sanitizeUtf16(readable).split(RegExp(r'\s+')).first;
}

/// Sem equipe resolvida o cartão traz o próprio id como nome.
String _teamLabelOf(TournamentMatchCardTeamViewModel team, String teamId) {
  final label = readableNameCandidate(team.displayName);
  return label == null || label == teamId.trim()
      ? _unnamedTeam
      : sanitizeUtf16(label);
}

bool _isBlankOr(String name, String label) =>
    name.trim().isEmpty || name.trim() == label;

String? _nonEmpty(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}
