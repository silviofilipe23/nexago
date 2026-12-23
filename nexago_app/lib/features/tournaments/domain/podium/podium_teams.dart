import '../../../../core/profiles/app_user_profile.dart'
    show initialsFromDisplayName;
import '../discovery_spotlight_tournament.dart' show joinWithAnd;
import '../kob/kob_athletes.dart';
import '../tournament_match_card_view_model.dart';
import 'podium_words.dart';
import 'tournament_podium_view.dart';

const _nameSeparator = ' / ';

/// Uma pessoa do elenco. [uid] e [player] (a foto) são nulos quando o card não
/// os trouxe.
typedef _RosterEntry = ({
  String name,
  String? uid,
  TournamentMatchCardPlayerViewModel? player,
});

/// Quem é cada equipe de uma categoria, pelo id gravado nas partidas.
class PodiumTeams {
  PodiumTeams._(this._sides, this._words, this._viewerUid);

  /// [extraSides] completa quem não está nos dois lados de nenhuma partida: a
  /// rodada King of the Court grava só o elenco.
  factory PodiumTeams.fromCards(
    List<TournamentMatchCardViewModel> cards, {
    required PodiumWords words,
    String viewerUid = '',
    Map<String, TournamentMatchCardTeamViewModel> extraSides = const {},
  }) {
    final sides = {...extraSides};
    void collect(String rawId, TournamentMatchCardTeamViewModel side) {
      final id = rawId.trim();
      if (id.isEmpty) return;
      final known = sides[id];
      // Partida que ainda não tinha resolvido a equipe não apaga o elenco que
      // veio de outra.
      if (known == null || _richness(side) > _richness(known)) {
        sides[id] = side;
      }
    }

    for (final card in cards) {
      if (card.match.kob != null) continue;
      collect(card.match.teamAId, card.teamA);
      collect(card.match.teamBId, card.teamB);
    }
    return PodiumTeams._(
      {...sides, ..._soloSides(cards)},
      words,
      viewerUid.trim(),
    );
  }

  final Map<String, TournamentMatchCardTeamViewModel> _sides;
  final PodiumWords _words;
  final String _viewerUid;

  PodiumTeam of(String teamId, {bool isViewer = false}) => PodiumTeam._(
    id: teamId,
    side: _sides[teamId.trim()],
    words: _words,
    viewerUid: isViewer ? _viewerUid : '',
    isViewer: isViewer,
  );

  /// Como `FocusRosters.nameOf`: o rótulo cru, "Bia Rocha / Lu Prado".
  String rawNameOf(String teamId, [String? fallback]) {
    final name = _sides[teamId.trim()]?.displayName.trim() ?? '';
    return name.isEmpty ? (fallback ?? 'A definir') : name;
  }

  List<TournamentMatchCardPlayerViewModel> playersOf(String teamId) =>
      _sides[teamId.trim()]?.players ?? const [];

  static int _richness(TournamentMatchCardTeamViewModel side) =>
      side.rosterUids.length * 10 + side.players.length;

  /// Rei/Rainha da Praia: o card junta dois atletas por lado; aqui cada equipe
  /// solo volta a ser um atleta.
  static Map<String, TournamentMatchCardTeamViewModel> _soloSides(
    List<TournamentMatchCardViewModel> cards,
  ) {
    final athletes = KobAthletes.fromCards(cards);
    return {
      for (final card in cards)
        for (final id in card.match.kob?.teamIds ?? const <String>[])
          if (athletes.playerOf(id) case final player?)
            id: TournamentMatchCardTeamViewModel(
              displayName: player.name,
              players: [player],
              rosterSize: 1,
            ),
    };
  }
}

/// Uma equipe (dupla, equipe nomeada ou atleta) pronta para virar texto.
class PodiumTeam {
  PodiumTeam._({
    required this.id,
    required TournamentMatchCardTeamViewModel? side,
    required PodiumWords words,
    required String viewerUid,
    required this.isViewer,
  }) : _side = side,
       _words = words,
       _viewerUid = viewerUid;

  final String id;
  final bool isViewer;
  final TournamentMatchCardTeamViewModel? _side;
  final PodiumWords _words;
  final String _viewerUid;

  /// Rótulo do card; vazio quando ele só repetiu o id.
  late final String _label = switch (_side?.displayName.trim()) {
    final label? when label != id.trim() => label,
    _ => '',
  };

  bool get _hasRoster => _side?.rosterUids.isNotEmpty ?? false;

  late final List<_RosterEntry> _roster = _rosterOf();
  late final List<String> _athleteNames = [for (final e in _roster) e.name];

  List<_RosterEntry> _rosterOf() {
    final side = _side;
    if (side == null) return const [];
    final players = [for (final p in side.players) p.name.trim()];
    final roster = [for (final name in side.rosterNames) name.trim()];
    final usesRoster = roster.length > players.length;
    final names = usesRoster ? roster : players;
    final known = [
      for (final (i, name) in names.indexed)
        if (name.isNotEmpty && name != id.trim())
          (
            name: name,
            uid: side.rosterUids.elementAtOrNull(
              usesRoster ? i : _matchingIndex(names, i, roster),
            ),
            player: side.players.elementAtOrNull(
              usesRoster ? _matchingIndex(names, i, players) : i,
            ),
          ),
    ];
    // Um rótulo só, sem elenco carregado, pode ser o nome da equipe: não vira
    // atleta.
    final isJustLabel = !_words.isIndividual && !_hasRoster && known.length < 2;
    return isJustLabel ? const [] : known;
  }

  /// Onde está, em [target], a mesma pessoa de `source[index]`. As duas listas
  /// só têm o nome em comum: com homônimas, a segunda de uma é a segunda da
  /// outra. Fora do alcance se [target] não tem a pessoa.
  static int _matchingIndex(
    List<String> source,
    int index,
    List<String> target,
  ) {
    final name = source[index];
    final homonymsBefore = source.take(index).where((n) => n == name).length;
    final matches = [
      for (final (i, other) in target.indexed)
        if (other == name) i,
    ];
    return matches.elementAtOrNull(homonymsBefore) ?? target.length;
  }

  /// Nome próprio da equipe (trio pra cima); `null` quando o rótulo é só a
  /// junção de dois atletas, que é o que o card monta sem nome gravado.
  late final String? ownName =
      !_words.offer.isTeamCategory ||
          _label.isEmpty ||
          _label.contains(_nameSeparator) ||
          _athleteNames.contains(_label)
      ? null
      : _label;

  late final List<String> nameLines = _linesOf();

  List<String> _linesOf() {
    if (_words.offer.isTeamCategory) {
      final first = _athleteNames.firstOrNull;
      return [
        ownName ??
            (first == null
                ? _words.unnamed
                : '${_words.offer.formatLabel} de $first'),
      ];
    }
    if (_athleteNames.isNotEmpty) return _athleteNames;
    return [_label.isEmpty ? _words.unnamed : _label];
  }

  /// "Carol Nunes e Dani Farias" ou "Sacadas do Cerrado".
  String get fullName => joinWithAnd(nameLines);

  late final List<PodiumAthleteView> athletes = [
    for (final entry in _roster)
      PodiumAthleteView(
        name: entry.name,
        initials: entry.player?.initials ?? initialsFromDisplayName(entry.name),
        photoUrl: entry.player?.avatarUrl,
        isViewer: isViewer && (_words.isIndividual || _isViewerUid(entry.uid)),
      ),
  ];

  /// O rosto de quem está logado. Sem saber qual do elenco é a pessoa, vai um
  /// disco neutro: a foto do parceiro seria pior.
  PodiumAthleteView get viewerAthlete =>
      athletes.where((a) => a.isViewer).firstOrNull ??
      const PodiumAthleteView(name: 'Você', initials: 'V', isViewer: true);

  /// "Você, com a Rede Furada", "Você e Lu Prado", "Você".
  String get viewerTitle {
    if (ownName case final name?) return 'Você, com a $name';
    if (!athletes.any((a) => a.isViewer)) return 'Você';
    return joinWithAnd([
      'Você',
      for (final athlete in athletes)
        if (!athlete.isViewer) athlete.name,
    ]);
  }

  /// Só equipe que existe no app (documento lido) tem perfil para abrir.
  String? get profileTeamId => _hasRoster && !_words.isIndividual ? id : null;

  String? get profileLabel =>
      profileTeamId == null ? null : _words.profileLabel;

  bool _isViewerUid(String? uid) => _viewerUid.isNotEmpty && uid == _viewerUid;
}
