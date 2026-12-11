import 'package:flutter/material.dart';

import '../../../../core/time/nexago_event_timezone.dart';
import '../../../tournaments/domain/tournament_match.dart';
import '../../../tournaments/domain/tournament_match_display.dart';
import '../../../tournaments/domain/tournament_match_status.dart';
import 'match_ops_logic.dart';
import 'schedule_grid_scale.dart';

export 'schedule_grid_scale.dart';

/// Fase visual de um bloco na grade H1.
enum ScheduleGridMatchPhase { live, finished, upcoming }

abstract final class ScheduleGridLogic {
  ScheduleGridLogic._();

  static const int slotMinutes = ScheduleGridScale.slotMinutes;

  /// Altura de um slot de 30 min sem ampliação (a base do portal). A escala
  /// estica onde o card precisa — ver [ScheduleGridScale].
  static const double slotHeight = ScheduleGridScale.baseSlotPx;

  /// Largura mínima de cada coluna de quadra — a mesma do portal.
  static const double courtColumnWidth = 184;

  /// Calha das horas à esquerda (rótulo de 42 + 10 de folga), como no portal.
  static const double timeColumnWidth = 52;

  /// Teto da coluna de quadra quando ela estica para ocupar a tela (tablet).
  static const double maxCourtColumnWidth = 320;

  /// Largura da coluna de quadra para a largura disponível. No celular fica
  /// em [courtColumnWidth] e a grade rola na horizontal; no tablet as quadras
  /// dividem a largura toda (até [maxCourtColumnWidth]), sem sobrar faixa
  /// vazia à direita.
  static double fittedCourtColumnWidth({
    required double availableWidth,
    required int courtCount,
    double horizontalPadding = 0,
  }) {
    if (courtCount <= 0 || !availableWidth.isFinite) return courtColumnWidth;
    final fitted =
        (availableWidth - horizontalPadding - timeColumnWidth) / courtCount;
    return fitted.clamp(courtColumnWidth, maxCourtColumnWidth).toDouble();
  }

  /// Cores de identificação de categoria do portal (`CATEGORY_TONES`). Só
  /// marcam o ponto ao lado do nome; o card é colorido pelo status.
  static const List<Color> categoryTonePalette = [
    Color(0xFF4DA3FF),
    Color(0xFFB38CFF),
    Color(0xFFFF7AB6),
    Color(0xFF37D4C8),
    Color(0xFF7C8CFF),
    Color(0xFFE87BEA),
    Color(0xFF9BB7D4),
    Color(0xFFC9A27A),
  ];

  /// Cor de cada categoria pela posição na lista do torneio — a mesma em toda
  /// tela e entre visitas, como no portal.
  static Map<String, Color> categoryTones(List<String> orderedCategoryIds) {
    final tones = <String, Color>{};
    for (final id in orderedCategoryIds) {
      final key = id.trim();
      if (key.isEmpty || tones.containsKey(key)) continue;
      tones[key] =
          categoryTonePalette[tones.length % categoryTonePalette.length];
    }
    return tones;
  }

  /// Janela padrão da grade H1 (parede SP).
  static const String gridDayStart = '07:00';
  static const String gridDayEnd = '24:00';

  /// Slots da grade: 07:00–23:30 SP, expandindo se partidas saírem da janela.
  static List<DateTime> gridTimeSlotsForDay({
    required String dayKey,
    List<TournamentMatch> dayMatches = const [],
    int defaultDurationMin = 30,
  }) {
    final anchor = _parseDayKey(dayKey) ?? nexagoEventDayKeyAnchor(dayKey);
    if (anchor == null) return const [];

    var startLabel = gridDayStart;
    var endLabel = gridDayEnd;
    DateTime? latestInstant;

    final baseStart = _mergeTime(anchor, gridDayStart, fallbackHour: 7);
    final baseEnd = _mergeTime(anchor, gridDayEnd, fallbackHour: 24);

    for (final match in dayMatches) {
      final scheduleStart = match.scheduleTime;
      if (scheduleStart == null) continue;
      final scheduleEnd = match.scheduleEndTime ??
          scheduleStart.add(Duration(minutes: defaultDurationMin));

      if (nexagoEventUtcInstant(scheduleStart).isBefore(baseStart)) {
        startLabel = timeLabel(_floorToSlot(scheduleStart));
      }

      final endUtc = nexagoEventUtcInstant(scheduleEnd);
      if (endUtc.isAfter(baseEnd)) {
        latestInstant = latestInstant == null || endUtc.isAfter(latestInstant)
            ? endUtc
            : latestInstant;
      }
    }

    var slots = buildTimeSlots(
      day: anchor,
      dayStart: startLabel,
      dayEnd: endLabel,
    );

    if (latestInstant != null && slots.isNotEmpty) {
      var cursor = slots.last.add(const Duration(minutes: slotMinutes));
      final target = _ceilToSlotEnd(latestInstant);
      while (cursor.isBefore(target)) {
        slots.add(cursor);
        cursor = cursor.add(const Duration(minutes: slotMinutes));
      }
    }

    return slots;
  }

  static List<DateTime> buildTimeSlots({
    required DateTime day,
    required String dayStart,
    required String dayEnd,
  }) {
    final start = _mergeTime(day, dayStart, fallbackHour: 7);
    final end = _mergeTime(day, dayEnd, fallbackHour: 24);
    if (!end.isAfter(start)) return [start];

    final slots = <DateTime>[];
    var cursor = start;
    while (cursor.isBefore(end)) {
      slots.add(cursor);
      cursor = cursor.add(const Duration(minutes: slotMinutes));
    }
    return slots;
  }

  static DateTime gridDayAnchor({
    required String dayKey,
    required List<DateTime> slots,
  }) {
    if (slots.isNotEmpty) return slots.first;
    final parsed = _parseDayKey(dayKey);
    return parsed ?? nexagoEventNow();
  }

  /// Minutos do início da partida desde o começo da grade (hora real, sem
  /// arredondar para o slot).
  static double matchStartMinute({
    required TournamentMatch match,
    required DateTime gridStart,
  }) {
    final start = match.scheduleTime;
    if (start == null) return 0;
    final seconds = nexagoEventUtcInstant(start)
        .difference(nexagoEventUtcInstant(gridStart))
        .inSeconds;
    return seconds / 60;
  }

  /// Duração do bloco: o fim gravado quando existe; senão a janela da
  /// partida (rodada KOTC tem a sua, o resto usa o padrão do torneio).
  static int matchDurationMinutes(
    TournamentMatch match, {
    required int defaultDurationMin,
  }) {
    final start = match.scheduleTime;
    final end = match.scheduleEndTime;
    if (start != null && end != null) {
      final minutes = nexagoEventUtcInstant(end)
          .difference(nexagoEventUtcInstant(start))
          .inMinutes;
      if (minutes > 0) return minutes;
    }
    final fallback = match.scheduleSlotMin(defaultDurationMin);
    return fallback > 0 ? fallback : slotMinutes;
  }

  /// A partida no eixo da grade.
  static ScheduleGridSpan matchSpan({
    required TournamentMatch match,
    required DateTime gridStart,
    required int defaultDurationMin,
  }) {
    return ScheduleGridSpan(
      startMin: matchStartMinute(match: match, gridStart: gridStart),
      durMin: matchDurationMinutes(
        match,
        defaultDurationMin: defaultDurationMin,
      ).toDouble(),
    );
  }

  /// Escala do eixo para os [slots] do dia com as [matches] posicionadas.
  static ScheduleGridScale gridScale({
    required List<DateTime> slots,
    required DateTime gridStart,
    required Iterable<TournamentMatch> matches,
    required int defaultDurationMin,
  }) {
    return ScheduleGridScale.fromSpans(
      [
        for (final match in matches)
          if (match.scheduleTime != null)
            matchSpan(
              match: match,
              gridStart: gridStart,
              defaultDurationMin: defaultDurationMin,
            ),
      ],
      minuteCount: (slots.length * slotMinutes).toDouble(),
    );
  }

  static ScheduleGridMatchPhase matchPhase(TournamentMatch match) {
    if (TournamentMatchStatus.isInProgress(match.status)) {
      return ScheduleGridMatchPhase.live;
    }
    if (TournamentMatchStatus.isCompleted(match.status)) {
      return ScheduleGridMatchPhase.finished;
    }
    return ScheduleGridMatchPhase.upcoming;
  }

  static bool showAlertIcon(TournamentMatch match) {
    if (matchPhase(match) != ScheduleGridMatchPhase.upcoming) return false;
    final start = match.scheduleTime;
    if (start == null) return false;
    return nexagoEventNow().isAfter(start.add(const Duration(minutes: 5)));
  }

  static String programDayLabel(String dayKey) {
    final parsed = _parseDayKey(dayKey);
    if (parsed == null) return 'HOJE';
    return 'DIA ${toNexagoEventLocal(parsed).day}';
  }

  /// Rótulo legível do dia para o header (ex. `Sáb, 26 jun`).
  static String programDayDateLabel(String dayKey) {
    final parsed = _parseDayKey(dayKey);
    if (parsed == null) return 'Hoje';
    final local = toNexagoEventLocal(parsed);
    const weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    const months = [
      'jan',
      'fev',
      'mar',
      'abr',
      'mai',
      'jun',
      'jul',
      'ago',
      'set',
      'out',
      'nov',
      'dez',
    ];
    final weekday = weekdays[local.weekday % 7];
    final month = months[local.month - 1];
    return '$weekday, ${local.day} $month';
  }

  /// Dia no formato do portal (`26/06`).
  static String dayNumericLabel(String dayKey) {
    final parts = dayKey.split('-');
    if (parts.length != 3) return dayKey;
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (month == null || day == null) return dayKey;
    final d = day.toString().padLeft(2, '0');
    final m = month.toString().padLeft(2, '0');
    return '$d/$m';
  }

  /// Placar do card (`21-15, 18-21`); vazio enquanto não há ponto marcado.
  static String matchScoreLabel(TournamentMatch match) {
    final sets = setsForMatch(match);
    if (sets.isNotEmpty) {
      return sets.map((s) => '${s.a}-${s.b}').join(', ');
    }
    return match.resultA.trim();
  }

  /// Chip compacto (ex. `Sáb 26/06`).
  static String programDayChipLabel(String dayKey) {
    final parsed = _parseDayKey(dayKey);
    if (parsed == null) return 'Hoje';
    final local = toNexagoEventLocal(parsed);
    const weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    final weekday = weekdays[local.weekday % 7];
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$weekday $d/$m';
  }

  static String timeLabel(DateTime time) {
    final local = toNexagoEventLocal(time);
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Horário do card (`09:35–10:25`): início e fim reais, como no portal.
  static String matchTimeRange(
    TournamentMatch match, {
    required int defaultDurationMin,
  }) {
    final start = match.scheduleTime;
    if (start == null) return '';
    final end = start.add(
      Duration(
        minutes: matchDurationMinutes(
          match,
          defaultDurationMin: defaultDurationMin,
        ),
      ),
    );
    return '${timeLabel(start)}–${timeLabel(end)}';
  }

  /// Meta do card (`CATEGORIA · fase`). Com [phaseLabel] usa a fase completa
  /// (ex. `Quartas de final`); sem ela, cai no rótulo curto (`QF`).
  static String matchMetaLabel({
    required TournamentMatch match,
    required String categoryCompactLabel,
    String phaseLabel = '',
  }) {
    final category = categoryCompactLabel.trim();
    final round = phaseLabel.trim().isNotEmpty
        ? phaseLabel.trim()
        : roundShortLabel(match);
    if (category.isEmpty && round.isEmpty) return 'Partida';
    if (category.isEmpty) return round;
    if (round.isEmpty) return category;
    return '$category · $round';
  }

  /// Cabeçalho do card na grade: `#3 · MASC · INICIANTE` + fase legível.
  static ({String eyebrow, String phaseLabel}) matchCardHeader({
    required TournamentMatch match,
    required String categoryCompactLabel,
    List<TournamentMatch> categoryMatches = const [],
  }) {
    final category = categoryCompactLabel.trim();
    final number = matchNumberLabelForCard(match);
    final eyebrowParts = <String>[];
    if (number.isNotEmpty) eyebrowParts.add(number);
    if (category.isNotEmpty) eyebrowParts.add(category);
    final eyebrow = eyebrowParts.isEmpty ? 'Partida' : eyebrowParts.join(' · ');
    final phaseLabel = matchPhaseDisplayLabel(
      match,
      categoryMatches: categoryMatches,
    );
    return (eyebrow: eyebrow, phaseLabel: phaseLabel);
  }

  static String roundShortLabel(TournamentMatch match) {
    final label = matchRoundLabel(match);
    final lower = label.toLowerCase();
    if (lower.contains('oitav')) return 'Oit';
    if (lower.contains('quart')) return 'QF';
    if (lower.contains('semi')) return 'SF';
    if (lower.contains('3') && lower.contains('lugar')) return '3º';
    if (lower == 'final' || lower.contains('grand final')) return 'F';
    if (label.length <= 4) return label.toUpperCase();
    return label.length > 6 ? '${label.substring(0, 5)}.' : label;
  }

  static String teamLine({String? description, String teamId = ''}) {
    final raw = description?.trim();
    final label = (raw != null && raw.isNotEmpty) ? raw : teamId.trim();
    if (label.isEmpty) return 'A definir';

    final parts = label
        .split('/')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${_firstToken(parts[0])} / ${_initialToken(parts[1])}';
    }
    // Sem dupla ("A / B"): é placeholder de chave ("Vencedor Jogo #25",
    // "1º Grupo A") ou nome único de equipe. Manter o rótulo inteiro —
    // truncar no primeiro token deixava só "Vencedor"/"1º", impossível
    // saber quem é quem. Compactamos "Vencedor/Perdedor" para caber.
    return _compactBracketPlaceholder(parts.first);
  }

  static String _compactBracketPlaceholder(String label) {
    return label
        .replaceFirst(
          RegExp(r'^vencedor\b', caseSensitive: false),
          'Venc.',
        )
        .replaceFirst(
          RegExp(r'^perdedor\b', caseSensitive: false),
          'Perd.',
        );
  }

  static Map<String, List<TournamentMatch>> matchesByCourtId(
    List<TournamentMatch> matches,
  ) {
    final map = <String, List<TournamentMatch>>{};
    for (final match in matches) {
      if (match.scheduleTime == null) continue;
      final courtId = match.courtId.trim().isNotEmpty
          ? match.courtId.trim()
          : match.effectiveCourtLabel.trim();
      if (courtId.isEmpty) continue;
      map.putIfAbsent(courtId, () => []).add(match);
    }
    for (final list in map.values) {
      list.sort((a, b) {
        final ta = a.scheduleTime;
        final tb = b.scheduleTime;
        if (ta == null || tb == null) return 0;
        return ta.compareTo(tb);
      });
    }
    return map;
  }

  static List<TournamentMatch> scheduledMatches(List<TournamentMatch> matches) {
    return matches
        .where(
          (m) =>
              m.scheduleTime != null &&
              (m.courtId.isNotEmpty || m.effectiveCourtLabel.isNotEmpty),
        )
        .toList();
  }

  static int unscheduledCount(List<TournamentMatch> matches) => matches
      .where(
        (m) =>
            !TournamentMatchStatus.isCompleted(m.status) &&
            (m.scheduleTime == null ||
                (m.courtId.isEmpty && m.effectiveCourtLabel.isEmpty)),
      )
      .length;

  static TournamentMatch? nextUnscheduledMatch(List<TournamentMatch> matches) {
    for (final match in matches) {
      if (match.scheduleTime == null ||
          (match.courtId.isEmpty && match.effectiveCourtLabel.isEmpty)) {
        return match;
      }
    }
    return null;
  }

  static double? nowLineOffset({
    required DateTime gridStart,
    required DateTime gridEnd,
    required ScheduleGridScale scale,
    DateTime? now,
  }) {
    final current = nexagoEventUtcInstant(now ?? nexagoEventNow());
    final gridStartUtc = nexagoEventUtcInstant(gridStart);
    final gridEndUtc = nexagoEventUtcInstant(gridEnd);
    if (current.isBefore(gridStartUtc) || !current.isBefore(gridEndUtc)) {
      return null;
    }
    final minutes = current.difference(gridStartUtc).inSeconds / 60;
    return scale.minuteToY(minutes);
  }

  static DateTime slotDateTime({
    required DateTime gridStart,
    required DateTime slot,
  }) {
    return nexagoEventUtcInstant(slot);
  }

  static String _categoryShortLabel(String categoryLabel) {
    final trimmed = categoryLabel.trim();
    if (trimmed.isEmpty) return '';
    final gender = MatchOpsLogic.categoryGenderShortLabel(trimmed);
    if (gender.isNotEmpty) {
      final lower = trimmed.toLowerCase();
      if (lower.startsWith(gender.toLowerCase())) {
        return _capitalize(gender);
      }
      if (lower.contains('masc')) return 'Masc';
      if (lower.contains('fem')) return 'Fem';
      if (lower.contains('misto')) return 'Misto';
      return _capitalize(gender);
    }
    final first = trimmed.split(RegExp(r'[·\s]+')).first;
    return _capitalize(first);
  }

  static String _capitalize(String value) {
    final v = value.trim();
    if (v.isEmpty) return '';
    if (v.length == 1) return v.toUpperCase();
    return '${v[0].toUpperCase()}${v.substring(1).toLowerCase()}';
  }

  static String _firstToken(String name) {
    final token = name.trim().split(RegExp(r'\s+')).first;
    return token.isEmpty ? '?' : token;
  }

  static String _initialToken(String name) {
    final token = _firstToken(name);
    if (token == '?') return token;
    return '${token[0].toUpperCase()}.';
  }

  static DateTime _mergeTime(
    DateTime day,
    String hhmm, {
    required int fallbackHour,
  }) {
    final local = toNexagoEventLocal(day);
    final parts = hhmm.split(':');
    final hour = parts.isNotEmpty
        ? int.tryParse(parts[0]) ?? fallbackHour
        : fallbackHour;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return nexagoEventDateTime(
      year: local.year,
      month: local.month,
      day: local.day,
      hour: hour,
      minute: minute,
    );
  }

  static DateTime _floorToSlot(DateTime instant) {
    final local = toNexagoEventLocal(instant);
    final minute = local.minute - (local.minute % slotMinutes);
    return nexagoEventDateTime(
      year: local.year,
      month: local.month,
      day: local.day,
      hour: local.hour,
      minute: minute,
    );
  }

  static DateTime _ceilToSlotEnd(DateTime instant) {
    final local = toNexagoEventLocal(instant);
    final remainder = local.minute % slotMinutes;
    if (remainder == 0 && local.second == 0 && local.millisecond == 0) {
      return nexagoEventDateTime(
        year: local.year,
        month: local.month,
        day: local.day,
        hour: local.hour,
        minute: local.minute,
      ).add(const Duration(minutes: slotMinutes));
    }
    final addMin = remainder == 0 ? slotMinutes : slotMinutes - remainder;
    final floored = nexagoEventDateTime(
      year: local.year,
      month: local.month,
      day: local.day,
      hour: local.hour,
      minute: local.minute - (local.minute % slotMinutes),
    );
    return floored.add(Duration(minutes: addMin + slotMinutes));
  }

  static DateTime? _parseDayKey(String dayKey) {
    final key = dayKey.trim();
    if (key.isEmpty) return null;
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return nexagoEventDayKeyAnchor(key);
  }
}
