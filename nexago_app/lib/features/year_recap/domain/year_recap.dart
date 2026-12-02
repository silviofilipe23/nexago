import 'package:flutter/foundation.dart';

/// Retrospectiva anual do atleta ("Seu ano na areia"), como a callable
/// `getYearRecap` devolve (`functions/src/year-recap.ts`). Seção `null` =
/// o atleta não tem dado suficiente e a tela correspondente não aparece.
@immutable
class YearRecap {
  const YearRecap({
    required this.year,
    required this.tier,
    required this.time,
    required this.style,
    this.arena,
    this.tournaments,
    this.matches,
    this.partner,
    this.rival,
    this.evolution,
  });

  factory YearRecap.fromMap(Map<String, dynamic> map) {
    return YearRecap(
      year: _int(map['year']),
      tier: YearRecapTier.fromCode(_str(map['tier'])),
      time: YearRecapTime.fromMap(_map(map['time']) ?? const {}),
      style: YearRecapStyle.fromMap(_map(map['style']) ?? const {}),
      arena: _section(map['arena'], YearRecapArena.fromMap),
      tournaments: _section(map['tournaments'], YearRecapTournaments.fromMap),
      matches: _section(map['matches'], YearRecapMatches.fromMap),
      partner: _section(map['partner'], YearRecapPartner.fromMap),
      rival: _section(map['rival'], YearRecapRival.fromMap),
      evolution: _section(map['evolution'], YearRecapEvolution.fromMap),
    );
  }

  final int year;
  final YearRecapTier tier;
  final YearRecapTime time;
  final YearRecapStyle style;
  final YearRecapArena? arena;
  final YearRecapTournaments? tournaments;
  final YearRecapMatches? matches;
  final YearRecapPartner? partner;
  final YearRecapRival? rival;
  final YearRecapEvolution? evolution;
}

enum YearRecapTier {
  empty,
  light,
  full;

  static YearRecapTier fromCode(String code) => switch (code) {
        'full' => YearRecapTier.full,
        'light' => YearRecapTier.light,
        _ => YearRecapTier.empty,
      };
}

@immutable
class YearRecapTime {
  const YearRecapTime({
    required this.hours,
    required this.daysPlayed,
    required this.bookings,
    required this.peladas,
    required this.classes,
    required this.hoursByMonth,
    this.peakMonth,
  });

  factory YearRecapTime.fromMap(Map<String, dynamic> map) {
    return YearRecapTime(
      hours: _int(map['hours']),
      daysPlayed: _int(map['daysPlayed']),
      bookings: _int(map['bookings']),
      peladas: _int(map['peladas']),
      classes: _int(map['classes']),
      hoursByMonth: _intList(map['hoursByMonth'], length: 12),
      peakMonth: _intOrNull(map['peakMonth']),
    );
  }

  final int hours;
  final int daysPlayed;
  final int bookings;
  final int peladas;
  final int classes;

  /// Janeiro primeiro, sempre 12 posições.
  final List<int> hoursByMonth;

  /// 0 = janeiro.
  final int? peakMonth;
}

@immutable
class YearRecapArena {
  const YearRecapArena({
    required this.arenaId,
    required this.name,
    required this.visits,
    required this.weekdayCounts,
    required this.topWeekday,
    required this.topHour,
    required this.otherArenas,
  });

  factory YearRecapArena.fromMap(Map<String, dynamic> map) {
    return YearRecapArena(
      arenaId: _str(map['arenaId']),
      name: _str(map['name']),
      visits: _int(map['visits']),
      weekdayCounts: _intList(map['weekdayCounts'], length: 7),
      topWeekday: _int(map['topWeekday']).clamp(0, 6),
      topHour: _int(map['topHour']).clamp(0, 23),
      otherArenas: _int(map['otherArenas']),
    );
  }

  final String arenaId;
  final String name;
  final int visits;

  /// Segunda primeiro, sempre 7 posições.
  final List<int> weekdayCounts;

  /// 0 = segunda.
  final int topWeekday;
  final int topHour;
  final int otherArenas;
}

@immutable
class YearRecapTournamentHighlight {
  const YearRecapTournamentHighlight({
    required this.name,
    required this.city,
    this.month,
    this.placement,
  });

  factory YearRecapTournamentHighlight.fromMap(Map<String, dynamic> map) {
    return YearRecapTournamentHighlight(
      name: _str(map['name']),
      city: _str(map['city']),
      month: _intOrNull(map['month']),
      placement: _intOrNull(map['placement']),
    );
  }

  final String name;
  final String city;
  final int? month;
  final int? placement;
}

@immutable
class YearRecapTournaments {
  const YearRecapTournaments({
    required this.count,
    required this.cities,
    required this.titles,
    required this.podiums,
    required this.sportCodes,
    required this.highlights,
  });

  factory YearRecapTournaments.fromMap(Map<String, dynamic> map) {
    final rawHighlights = map['highlights'];
    final rawSports = map['sportCodes'];
    return YearRecapTournaments(
      count: _int(map['count']),
      cities: _int(map['cities']),
      titles: _int(map['titles']),
      podiums: _int(map['podiums']),
      sportCodes: [
        if (rawSports is List)
          for (final code in rawSports)
            if (code is String && code.isNotEmpty) code,
      ],
      highlights: [
        if (rawHighlights is List)
          for (final raw in rawHighlights)
            if (_map(raw) case final entry?)
              YearRecapTournamentHighlight.fromMap(entry),
      ],
    );
  }

  final int count;
  final int cities;
  final int titles;
  final int podiums;
  final List<String> sportCodes;
  final List<YearRecapTournamentHighlight> highlights;
}

@immutable
class YearRecapSet {
  const YearRecapSet({required this.mine, required this.theirs});

  final int mine;
  final int theirs;
}

@immutable
class YearRecapMatches {
  const YearRecapMatches({
    required this.played,
    required this.wins,
    required this.losses,
    required this.winRate,
    required this.bestStreak,
    required this.setsWon,
    required this.pointsFor,
    this.tightestSet,
  });

  factory YearRecapMatches.fromMap(Map<String, dynamic> map) {
    final set = _map(map['tightestSet']);
    return YearRecapMatches(
      played: _int(map['played']),
      wins: _int(map['wins']),
      losses: _int(map['losses']),
      winRate: _int(map['winRate']).clamp(0, 100),
      bestStreak: _int(map['bestStreak']),
      setsWon: _int(map['setsWon']),
      pointsFor: _int(map['pointsFor']),
      tightestSet: set == null
          ? null
          : YearRecapSet(mine: _int(set['mine']), theirs: _int(set['theirs'])),
    );
  }

  final int played;
  final int wins;
  final int losses;

  /// 0–100.
  final int winRate;
  final int bestStreak;
  final int setsWon;
  final int pointsFor;
  final YearRecapSet? tightestSet;
}

@immutable
class YearRecapPartner {
  const YearRecapPartner({
    required this.uid,
    required this.matches,
    required this.wins,
    required this.tournaments,
  });

  factory YearRecapPartner.fromMap(Map<String, dynamic> map) {
    return YearRecapPartner(
      uid: _str(map['uid']),
      matches: _int(map['matches']),
      wins: _int(map['wins']),
      tournaments: _int(map['tournaments']),
    );
  }

  final String uid;
  final int matches;
  final int wins;
  final int tournaments;
}

@immutable
class YearRecapRival {
  const YearRecapRival({
    required this.uid,
    required this.matches,
    required this.wins,
    required this.losses,
    required this.results,
  });

  factory YearRecapRival.fromMap(Map<String, dynamic> map) {
    final raw = map['results'];
    return YearRecapRival(
      uid: _str(map['uid']),
      matches: _int(map['matches']),
      wins: _int(map['wins']),
      losses: _int(map['losses']),
      results: [
        if (raw is List)
          for (final won in raw) won == true,
      ],
    );
  }

  final String uid;
  final int matches;
  final int wins;
  final int losses;

  /// Do mais antigo ao mais recente; `true` = vitória do atleta.
  final List<bool> results;
}

@immutable
class YearRecapEvolution {
  const YearRecapEvolution({
    required this.sportCode,
    required this.ratingStart,
    required this.ratingEnd,
    required this.delta,
    required this.series,
    this.levelFrom,
    this.levelTo,
    this.sandRankFrom,
    this.sandRankTo,
    this.rankingPoints,
  });

  factory YearRecapEvolution.fromMap(Map<String, dynamic> map) {
    return YearRecapEvolution(
      sportCode: _str(map['sportCode']),
      ratingStart: _int(map['ratingStart']),
      ratingEnd: _int(map['ratingEnd']),
      delta: _int(map['delta']),
      series: _intList(map['series']),
      levelFrom: _strOrNull(map['levelFrom']),
      levelTo: _strOrNull(map['levelTo']),
      sandRankFrom: _strOrNull(map['sandRankFrom']),
      sandRankTo: _strOrNull(map['sandRankTo']),
      rankingPoints: _intOrNull(map['rankingPoints']),
    );
  }

  final String sportCode;
  final int ratingStart;
  final int ratingEnd;
  final int delta;
  final List<int> series;
  final String? levelFrom;
  final String? levelTo;
  final String? sandRankFrom;
  final String? sandRankTo;
  final int? rankingPoints;
}

enum YearRecapStyleCode {
  colecionadorDePodios,
  maquinaDeVitorias,
  peNaEstrada,
  ratoDeQuadra,
  duplaFiel,
  almaDaResenha;

  static YearRecapStyleCode fromCode(String code) => switch (code) {
        'colecionador_de_podios' => YearRecapStyleCode.colecionadorDePodios,
        'maquina_de_vitorias' => YearRecapStyleCode.maquinaDeVitorias,
        'pe_na_estrada' => YearRecapStyleCode.peNaEstrada,
        'rato_de_quadra' => YearRecapStyleCode.ratoDeQuadra,
        'dupla_fiel' => YearRecapStyleCode.duplaFiel,
        _ => YearRecapStyleCode.almaDaResenha,
      };
}

@immutable
class YearRecapStyle {
  const YearRecapStyle({
    required this.code,
    required this.consistency,
    required this.competition,
    required this.social,
  });

  factory YearRecapStyle.fromMap(Map<String, dynamic> map) {
    return YearRecapStyle(
      code: YearRecapStyleCode.fromCode(_str(map['code'])),
      consistency: _int(map['consistency']).clamp(0, 100),
      competition: _int(map['competition']).clamp(0, 100),
      social: _int(map['social']).clamp(0, 100),
    );
  }

  final YearRecapStyleCode code;
  final int consistency;
  final int competition;
  final int social;
}

/// Nome, foto e cidade de quem aparece na retrospectiva (o próprio atleta,
/// a parceria e o rival).
@immutable
class YearRecapPerson {
  const YearRecapPerson({
    required this.uid,
    required this.name,
    this.photoUrl,
    this.city = '',
  });

  factory YearRecapPerson.fromMap(Map<String, dynamic> map) {
    return YearRecapPerson(
      uid: _str(map['uid']),
      name: _str(map['name']),
      photoUrl: _strOrNull(map['photoUrl']),
      city: _str(map['city']),
    );
  }

  static const unknown = YearRecapPerson(uid: '', name: 'Atleta');

  final String uid;
  final String name;
  final String? photoUrl;
  final String city;
}

/// A resposta inteira da callable: a retrospectiva e as pessoas citadas.
@immutable
class YearRecapBundle {
  const YearRecapBundle({
    required this.recap,
    required this.me,
    required this.people,
  });

  factory YearRecapBundle.fromResponse(
    Map<dynamic, dynamic> data, {
    required String uid,
  }) {
    final rawPeople = _map(data['people']) ?? const <String, dynamic>{};
    final people = <String, YearRecapPerson>{
      for (final entry in rawPeople.entries)
        if (_map(entry.value) case final person?)
          entry.key: YearRecapPerson.fromMap(person),
    };
    return YearRecapBundle(
      recap: YearRecap.fromMap(_map(data['recap']) ?? const {}),
      me: people[uid] ?? YearRecapPerson.unknown,
      people: people,
    );
  }

  final YearRecap recap;
  final YearRecapPerson me;
  final Map<String, YearRecapPerson> people;

  YearRecapPerson personOf(String uid) =>
      people[uid] ?? YearRecapPerson.unknown;
}

Map<String, dynamic>? _map(Object? raw) =>
    raw is Map ? Map<String, dynamic>.from(raw) : null;

T? _section<T>(Object? raw, T Function(Map<String, dynamic>) parse) {
  final map = _map(raw);
  return map == null ? null : parse(map);
}

String _str(Object? raw) => raw is String ? raw.trim() : '';

String? _strOrNull(Object? raw) {
  final value = _str(raw);
  return value.isEmpty ? null : value;
}

int _int(Object? raw) => raw is num ? raw.round() : 0;

int? _intOrNull(Object? raw) => raw is num ? raw.round() : null;

/// Lista de inteiros; com [length], completa com zero ou corta.
List<int> _intList(Object? raw, {int? length}) {
  final values = [
    if (raw is List)
      for (final v in raw) _int(v),
  ];
  if (length == null) return values;
  return [
    for (var i = 0; i < length; i++) i < values.length ? values[i] : 0,
  ];
}
