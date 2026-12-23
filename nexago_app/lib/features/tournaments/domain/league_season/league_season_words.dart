/// Números, colocações, nomes e unidades do detalhe da liga.
library;

import 'package:intl/intl.dart';

import '../../../../core/profiles/app_user_profile.dart'
    show initialsFromDisplayName;
import '../discovery_spotlight_tournament.dart' show joinWithAnd;
import '../league_ranking_models.dart';
import '../tournament_discovery_models.dart';

const String _slashSeparator = ' / ';
const String _andSeparator = ' e ';
const String grandFinalTitle = 'Grande Final';
const String unnamedAthlete = 'Atleta';
const String viewerSuffix = ' (você)';

final NumberFormat _thousands = NumberFormat('#,##0', 'pt_BR');

/// "1.900".
String leagueNumber(int value) => _thousands.format(value);

/// "1.900 pts", com a unidade presa ao número.
String leaguePoints(int value) => '${leagueNumber(value)}\u00A0pts';

// ── Colocação ───────────────────────────────────────────────────────────────

/// Disco do trilho e campanha: "9º", "Gr"; "•" quando só se sabe que jogou.
String leagueShortPlace(LeagueStageResult result) {
  if (result.place > 0) return '${result.place}º';
  return switch (result.placementBucket) {
    'quarters' => '5º',
    'r16' => '9º',
    'r32' => '17º',
    'groups' => 'Gr',
    _ => '•',
  };
}

/// Página da etapa: o mesmo número do trilho ("5º" para quem caiu nas
/// quartas); só a fase de grupos e o resultado sem fase vão por extenso.
String leaguePagePlace(LeagueStageResult result) {
  if (result.place > 0) return '${result.place}º';
  return switch (result.placementBucket) {
    'quarters' || 'r16' || 'r32' => leagueShortPlace(result),
    _ => leagueLongPlace(result),
  };
}

/// Por extenso: "3º", "Quartas".
String leagueLongPlace(LeagueStageResult result) {
  if (result.place > 0) return '${result.place}º';
  return switch (result.placementBucket) {
    'quarters' => 'Quartas',
    'r16' => 'Oitavas',
    'r32' => '16 avos',
    'groups' => 'Grupos',
    _ => 'Jogou',
  };
}

/// Para o leitor de tela: "3º lugar", "quartas".
String leagueSpokenPlace(LeagueStageResult result) => result.place > 0
    ? '${result.place}º lugar'
    : leagueLongPlace(result).toLowerCase();

// ── Quem disputa ────────────────────────────────────────────────────────────

/// As palavras de uma categoria: dupla, equipe ou atleta.
class LeagueEntrantWords {
  const LeagueEntrantWords._(this.singular, this.plural);

  /// [offer] nula (categoria sem torneio publicado) fala em duplas.
  factory LeagueEntrantWords.of(TournamentCategoryOffer? offer) {
    if (offer == null) return _pair;
    if (offer.isKingOfBeach || offer.isIndividualCategory) return _athlete;
    return offer.isTeamCategory ? _team : _pair;
  }

  static const _pair = LeagueEntrantWords._('dupla', 'duplas');
  static const _team = LeagueEntrantWords._('equipe', 'equipes');
  static const _athlete = LeagueEntrantWords._('atleta', 'atletas');

  final String singular;
  final String plural;

  bool get isIndividual => identical(this, _athlete);
  bool get isTeam => identical(this, _team);

  String count(int value) => '$value ${value == 1 ? singular : plural}';

  /// "da dupla", "do atleta".
  String get ofOne => '${isIndividual ? 'do' : 'da'} $singular';

  /// "14 duplas pontuaram".
  String scored(int value) =>
      '${count(value)} ${value == 1 ? 'pontuou' : 'pontuaram'}';

  /// "Sua dupla"; individual, "Você".
  String get viewer => isIndividual ? 'Você' : 'Sua $singular';

  /// "outra dupla"; individual, "outra inscrição".
  String get another => 'outra ${isIndividual ? 'inscrição' : singular}';

  String get classified => isIndividual ? 'Classificados' : 'Classificadas';

  /// "As 8 primeiras vão à Grande Final".
  String firstOnesGoToFinal(int spots) {
    if (spots == 1) {
      return '${isIndividual ? 'O primeiro' : 'A primeira'} vai à Grande Final';
    }
    return '${isIndividual ? 'Os $spots primeiros' : 'As $spots primeiras'} '
        'vão à Grande Final';
  }

  String get boardLabel => isIndividual
      ? 'Individual'
      : isTeam
      ? 'Equipes'
      : 'Duplas';

  String get unnamed => '${singular[0].toUpperCase()}${singular.substring(1)}';
}

/// O nome de uma linha do ranking, uma pessoa por linha.
class LeagueEntrantName {
  const LeagueEntrantName(this.lines);

  /// "Bia / Lu" e "Bia e Lu" viram duas linhas; nome próprio de equipe, uma.
  /// O serviço de nomes devolve o próprio id quando não acha a equipe.
  factory LeagueEntrantName.of(
    String? raw, {
    required String id,
    required LeagueEntrantWords words,
  }) {
    final name = raw?.trim() ?? '';
    if (name.isEmpty || name == id) return LeagueEntrantName([words.unnamed]);
    final bySlash = _split(name, _slashSeparator);
    if (bySlash.length > 1) return LeagueEntrantName(bySlash);
    if (words.isTeam || words.isIndividual) return LeagueEntrantName([name]);
    final byAnd = _split(name, _andSeparator);
    return LeagueEntrantName(byAnd.length == 2 ? byAnd : [name]);
  }

  final List<String> lines;

  /// "Bia Rezende e Lara Couto".
  String get full => joinWithAnd(lines);

  /// "Bia e Lara"; numa linha só, o nome inteiro.
  String get short => lines.length == 1
      ? lines.single
      : joinWithAnd([for (final line in lines) leagueFirstName(line)]);

  List<String> get initials => [
    for (final line in lines) initialsFromDisplayName(line),
  ];

  /// Marca quem olha: na linha com [viewerName]; sem achar, na primeira.
  List<String> linesWithViewer(String? viewerName) {
    final found = lines.indexOf(viewerName?.trim() ?? '');
    final marked = found < 0 ? 0 : found;
    return [
      for (final (i, line) in lines.indexed)
        i == marked ? '$line$viewerSuffix' : line,
    ];
  }

  static List<String> _split(String name, String separator) => [
    for (final part in name.split(separator))
      if (part.trim().isNotEmpty) part.trim(),
  ];
}

String leagueFirstName(String name) => name.split(' ').first;
