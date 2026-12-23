/// As categorias por horário: o que a lista mostra durante e depois do evento.
library;

import 'category_filter.dart';
import 'discovery_spotlight_format.dart';
import 'tournament_poster_category_time.dart';
import 'tournament_poster_models.dart';

/// Acima disto "Amanhã" vira uma linha de resumo.
const int _maxUpcomingRows = 2;

/// Acima disto "Dupla feminina · Grupos + mata-mata" vira só o formato: ao
/// lado do selo a composição seria cortada.
const int _maxKindLength = 28;

const String posterLiveGroupTitle = 'Ao vivo agora';

enum PosterScheduleSlot { live, laterToday, upcoming, other }

/// Uma categoria na lista por horário.
class PosterScheduleRow {
  const PosterScheduleRow({
    required this.category,
    required this.slot,
    required this.detail,
    this.time,
    this.wait,
    this.badge,
    this.mineLabel,
  });

  final PosterCategory category;
  final PosterScheduleSlot slot;

  /// "Grupos · desde 09:30", "Grupos".
  final String detail;

  /// "11:00", quando ainda vai começar.
  final String? time;

  /// Embaixo da hora: "em 20 min" ou "Dom, 17/01".
  final String? wait;

  /// "2 ao vivo" ou "Encerrada".
  final String? badge;

  /// "Você joga aqui", ou "Sua categoria" quando ela já acabou; nulo nas dos
  /// outros.
  final String? mineLabel;

  bool get isLive => slot == PosterScheduleSlot.live;

  PosterScheduleRow withoutWait() => PosterScheduleRow(
    category: category,
    slot: slot,
    detail: detail,
    time: time,
    badge: badge,
    mineLabel: mineLabel,
  );
}

/// "Amanhã, a partir das 09:00" + os nomes, no lugar das linhas.
class PosterScheduleSummary {
  const PosterScheduleSummary({
    required this.title,
    required this.names,
    required this.count,
  });

  final String title;
  final String names;
  final int count;
}

class PosterScheduleGroup {
  const PosterScheduleGroup({
    required this.slot,
    required this.rows,
    this.title,
    this.summary,
  });

  final PosterScheduleSlot slot;

  /// Nulo = as linhas seguem sem título.
  final String? title;
  final List<PosterScheduleRow> rows;

  /// Não nulo = a seção mostra esta linha em vez de [rows].
  final PosterScheduleSummary? summary;
}

class PosterCategorySchedule {
  const PosterCategorySchedule({
    this.mine = const [],
    this.groups = const [],
    this.allGroups = const [],
  });

  /// Onde o atleta joga: em destaque, antes de tudo. Vazio depois do evento.
  final List<PosterScheduleRow> mine;

  /// As outras, na seção.
  final List<PosterScheduleGroup> groups;

  /// Todas, na folha "Ver todas": a do atleta abre o grupo dela e nada é
  /// resumido.
  final List<PosterScheduleGroup> allGroups;

  /// [allGroups] só com as de um gênero (`CategoryFilterOption.id`).
  List<PosterScheduleGroup> filteredGroups(String filterId) {
    if (filterId == categoryFilterAllId) return allGroups;
    return [
      for (final group in allGroups)
        if ([
              for (final row in group.rows)
                if (row.category.genderTag == filterId) row,
            ]
            case final rows when rows.isNotEmpty)
          PosterScheduleGroup(slot: group.slot, title: group.title, rows: rows),
    ];
  }
}

/// [categories] na ordem do organizador, que desempata os horários.
PosterCategorySchedule buildPosterCategorySchedule(
  List<PosterCategory> categories, {
  required DateTime now,
  bool isOver = false,
}) {
  final rows = [
    for (final category in _mineFirst(categories))
      _rowOf(category, now: now, isOver: isOver),
  ];
  final allGroups = _groupsOf(rows, now);
  if (isOver) {
    return PosterCategorySchedule(groups: allGroups, allGroups: allGroups);
  }
  final others = [
    for (final row in rows)
      if (!row.category.playsHere) row,
  ];
  return PosterCategorySchedule(
    mine: _byTime(rows.where((row) => row.category.playsHere)),
    groups: [
      for (final group in _groupsOf(others, now)) _summarized(group, now),
    ],
    allGroups: allGroups,
  );
}

List<PosterCategory> _mineFirst(List<PosterCategory> categories) => [
  ...categories.where((category) => category.playsHere),
  ...categories.where((category) => !category.playsHere),
];

// ── Linhas ──────────────────────────────────────────────────────────────────

PosterScheduleSlot _slotOf(PosterCategory category, DateTime now) {
  if (category.liveCount > 0) return PosterScheduleSlot.live;
  final startsAt = category.startsAt;
  if (startsAt == null || category.isCompleted || !startsAt.isAfter(now)) {
    return PosterScheduleSlot.other;
  }
  return posterDaysUntil(startsAt, now) == 0
      ? PosterScheduleSlot.laterToday
      : PosterScheduleSlot.upcoming;
}

PosterScheduleRow _rowOf(
  PosterCategory category, {
  required DateTime now,
  required bool isOver,
}) {
  final slot = isOver ? PosterScheduleSlot.other : _slotOf(category, now);
  final startsAt = category.startsAt;
  final start = startsAt == null ? null : posterStartOf(startsAt);
  final format = category.formatLabel.isEmpty
      ? _kindLine(category)
      : category.formatLabel;
  final mineLabel = !category.playsHere
      ? null
      : isOver || category.isCompleted
      ? 'Sua categoria'
      : 'Você joga aqui';
  switch (slot) {
    case PosterScheduleSlot.live:
      final hasStarted = startsAt != null && !startsAt.isAfter(now);
      return PosterScheduleRow(
        category: category,
        mineLabel: mineLabel,
        slot: slot,
        detail: joinSpotlightParts([
          format,
          if (hasStarted) 'desde ${start!.time}',
        ]),
        badge: '${category.liveCount} ao vivo',
      );
    case PosterScheduleSlot.laterToday:
      return PosterScheduleRow(
        category: category,
        mineLabel: mineLabel,
        slot: slot,
        detail: format,
        time: start!.time,
        wait: posterWaitLabel(startsAt!, now),
      );
    case PosterScheduleSlot.upcoming:
      return PosterScheduleRow(
        category: category,
        mineLabel: mineLabel,
        slot: slot,
        detail: format,
        time: start!.time,
        wait: '${start.weekday}, ${start.date}',
      );
    case PosterScheduleSlot.other:
      return PosterScheduleRow(
        category: category,
        mineLabel: mineLabel,
        slot: slot,
        detail: _kindLine(category),
        badge: category.isCompleted && !isOver ? 'Encerrada' : null,
      );
  }
}

String _kindLine(PosterCategory category) {
  final line = category.kindLine;
  final separator = line.indexOf(' · ');
  if (line.length <= _maxKindLength || separator < 0) return line;
  return line.substring(separator + 3);
}

// ── Grupos ──────────────────────────────────────────────────────────────────

List<PosterScheduleGroup> _groupsOf(
  List<PosterScheduleRow> rows,
  DateTime now,
) {
  List<PosterScheduleRow> of(PosterScheduleSlot slot) => [
    for (final row in rows)
      if (row.slot == slot) row,
  ];
  final live = of(PosterScheduleSlot.live);
  final laterToday = of(PosterScheduleSlot.laterToday);
  final upcoming = of(PosterScheduleSlot.upcoming);
  final other = of(PosterScheduleSlot.other);
  final hasTimedGroup = other.length < rows.length;
  return [
    if (live.isNotEmpty)
      PosterScheduleGroup(
        slot: PosterScheduleSlot.live,
        title: posterLiveGroupTitle,
        rows: _byTime(live),
      ),
    if (laterToday.isNotEmpty)
      PosterScheduleGroup(
        slot: PosterScheduleSlot.laterToday,
        title: 'Ainda hoje',
        rows: _byTime(laterToday),
      ),
    if (upcoming.isNotEmpty)
      PosterScheduleGroup(
        slot: PosterScheduleSlot.upcoming,
        title: _upcomingTitle(upcoming, now),
        // "Amanhã, domingo" já diz o dia.
        rows: _isAllTomorrow(upcoming, now)
            ? [for (final row in _byTime(upcoming)) row.withoutWait()]
            : _byTime(upcoming),
      ),
    if (other.isNotEmpty)
      PosterScheduleGroup(
        slot: PosterScheduleSlot.other,
        title: hasTimedGroup ? 'Outras' : null,
        rows: other,
      ),
  ];
}

/// Pela hora, com a do atleta na frente; sem horário fica por último.
/// `List.sort` não é estável: a posição original desempata.
List<PosterScheduleRow> _byTime(Iterable<PosterScheduleRow> rows) {
  int compare((int, PosterScheduleRow) a, (int, PosterScheduleRow) b) {
    final (indexA, rowA) = a;
    final (indexB, rowB) = b;
    if (rowA.category.playsHere != rowB.category.playsHere) {
      return rowA.category.playsHere ? -1 : 1;
    }
    final byTime = switch ((rowA.category.startsAt, rowB.category.startsAt)) {
      (final a?, final b?) => a.compareTo(b),
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
    };
    return byTime != 0 ? byTime : indexA.compareTo(indexB);
  }

  return [for (final (_, row) in rows.indexed.toList()..sort(compare)) row];
}

bool _isAllTomorrow(List<PosterScheduleRow> rows, DateTime now) =>
    rows.every((row) => posterDaysUntil(row.category.startsAt!, now) == 1);

String _upcomingTitle(List<PosterScheduleRow> rows, DateTime now) =>
    _isAllTomorrow(rows, now)
    ? 'Amanhã, ${posterFullWeekday(rows.first.category.startsAt!)}'
    : 'Próximos dias';

PosterScheduleGroup _summarized(PosterScheduleGroup group, DateTime now) {
  final rows = group.rows;
  if (group.slot != PosterScheduleSlot.upcoming ||
      rows.length <= _maxUpcomingRows) {
    return group;
  }
  final first = posterStartOf(rows.first.category.startsAt!);
  return PosterScheduleGroup(
    slot: group.slot,
    title: group.title,
    rows: rows,
    summary: PosterScheduleSummary(
      title: _isAllTomorrow(rows, now)
          ? 'Amanhã, a partir das ${first.time}'
          : 'Próximos dias, a partir de ${first.date}',
      names: rows.map((row) => row.category.name).join(', '),
      count: rows.length,
    ),
  );
}
