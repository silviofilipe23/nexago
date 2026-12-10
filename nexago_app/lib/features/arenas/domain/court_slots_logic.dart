import 'arena_booking_waitlist_entry.dart';
import 'arena_court.dart';
import 'arena_detail_agenda_labels.dart';
import 'arena_peak_rule.dart';
import 'arena_slot.dart';
import 'capacity_slots_logic.dart';
import 'court_pricing.dart';
import 'slots_page_logic.dart';

/// Tela "Reservar horário" com escolha de quadra (canvas Q2): o atleta escolhe
/// primeiro a duração e o horário; as quadras aparecem embaixo do horário
/// escolhido, livres na frente.

/// Maior duração oferecida, em minutos.
const int courtMaxDurationMinutes = 180;

/// Situação de uma quadra num horário (início + duração).
enum CourtTimeState {
  /// Livre pela duração inteira.
  free,

  /// Livre, mas a regra de horário de pico pede uma reserva maior.
  peakMinimum,

  /// Reservada ou bloqueada em algum trecho.
  occupied,
}

/// Uma quadra num horário da grade.
class CourtTimeRow {
  const CourtTimeRow({
    required this.court,
    required this.state,
    required this.endTime,
    required this.slotStartTimes,
    this.priceReais,
    this.freeUntil,
    this.peakMinMinutes,
    this.canJoinWaitlist = false,
  });

  final ArenaCourt court;
  final CourtTimeState state;
  final String endTime;

  /// Inícios dos slots cobertos (vão em `selectedSlotStartTimes`).
  final List<String> slotStartTimes;

  /// Soma dos slots, promoção já aplicada; `null` sem preço.
  final double? priceReais;

  /// Até quando a quadra segue livre a partir do início (só quando livre).
  final String? freeUntil;

  /// Reserva mínima da regra de pico, em minutos (só em [peakMinimum]).
  final int? peakMinMinutes;

  /// A fila só aceita horário reservado por inteiro: com uma hora ainda
  /// livre, ou com bloqueio da arena, o servidor recusa a entrada.
  final bool canJoinWaitlist;

  bool get isFree => state == CourtTimeState.free;
}

/// Um horário da grade, com a situação de cada quadra que o oferece.
class CourtTime {
  const CourtTime({
    required this.startTime,
    required this.endTime,
    required this.rows,
  });

  final String startTime;
  final String endTime;

  /// Quadras livres, depois as que pedem o mínimo do pico, depois as ocupadas.
  final List<CourtTimeRow> rows;

  int get freeCourts => rows.where((r) => r.isFree).length;

  /// Resta uma quadra só, numa arena com mais de uma no horário.
  bool get isLastCourt => freeCourts == 1 && rows.length > 1;

  /// Nenhuma quadra livre nem liberável aumentando a duração.
  bool get isFull => rows.every((r) => r.state == CourtTimeState.occupied);

  /// Sem quadra livre na duração escolhida, mas com quadra que abre numa
  /// reserva maior: o menor mínimo entre elas. `null` nos outros casos.
  int? get peakMinMinutes {
    if (freeCourts > 0) return null;
    int? lowest;
    for (final row in rows) {
      final minutes = row.peakMinMinutes;
      if (minutes == null) continue;
      if (lowest == null || minutes < lowest) lowest = minutes;
    }
    return lowest;
  }
}

/// Quadras que aparecem na tela: fora de manutenção, em ordem de nome.
List<ArenaCourt> bookableCourts(List<ArenaCourt> courts) {
  return [
    for (final c in courts)
      if (!c.isMaintenance) c,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

int _slotStep(ArenaCourt court) => court.slotDurationMinutes > 0
    ? court.slotDurationMinutes
    : defaultSlotDurationMinutes;

String _hm(String raw) {
  final t = raw.trim();
  return t.length >= 5 ? t.substring(0, 5) : t;
}

/// Horários do dia para [durationMinutes]: cada início ainda reservável que
/// alguma quadra oferece pela duração inteira, com a situação de cada quadra.
List<CourtTime> buildCourtTimes({
  required List<ArenaSlot> daySlots,
  required List<ArenaCourt> courts,
  required int durationMinutes,
  required DateTime day,
  required DateTime now,
  List<ArenaPeakRule> peakRules = const [],
}) {
  final open = bookableCourts(courts);
  if (open.isEmpty) return const [];

  final byCourt = <String, List<ArenaSlot>>{
    for (final c in open) c.id: <ArenaSlot>[],
  };
  for (final s in daySlots) {
    final list = byCourt[s.courtId];
    if (list != null && sameCalendarDay(s.date, day)) list.add(s);
  }
  final starts = <String>{};
  for (final list in byCourt.values) {
    list.sort(
      (a, b) => slotStartMinutes(a.startTime)
          .compareTo(slotStartMinutes(b.startTime)),
    );
    for (final s in list) {
      if (isPastBookableSlot(selectedDay: day, slot: s, now: now)) continue;
      starts.add(_hm(s.startTime));
    }
  }
  final ordered = starts.toList()
    ..sort((a, b) => slotStartMinutes(a).compareTo(slotStartMinutes(b)));

  final out = <CourtTime>[];
  for (final start in ordered) {
    final free = <CourtTimeRow>[];
    final peak = <CourtTimeRow>[];
    final occupied = <CourtTimeRow>[];
    for (final court in open) {
      final row = _rowFor(
        court: court,
        slots: byCourt[court.id] ?? const [],
        start: start,
        durationMinutes: durationMinutes,
        day: day,
        now: now,
        peakRules: peakRules,
      );
      if (row == null) continue;
      switch (row.state) {
        case CourtTimeState.free:
          free.add(row);
        case CourtTimeState.peakMinimum:
          peak.add(row);
        case CourtTimeState.occupied:
          occupied.add(row);
      }
    }
    final rows = [...free, ...peak, ...occupied];
    if (rows.isEmpty) continue;
    out.add(
      CourtTime(startTime: start, endTime: rows.first.endTime, rows: rows),
    );
  }
  return out;
}

/// A quadra em [start] por [durationMinutes]; `null` quando a grade dela não
/// fecha a duração a partir dali (buraco, fim do dia, passo diferente).
CourtTimeRow? _rowFor({
  required ArenaCourt court,
  required List<ArenaSlot> slots,
  required String start,
  required int durationMinutes,
  required DateTime day,
  required DateTime now,
  required List<ArenaPeakRule> peakRules,
}) {
  final chain = slotChainFrom(slots, start, durationMinutes);
  if (chain == null) return null;
  final first = slots.indexWhere((s) => _hm(s.startTime) == start);
  final last = first + chain.starts.length - 1;

  if (!chain.allAvailable) {
    var allBooked = true;
    for (var i = first; i <= last; i++) {
      if (!slots[i].isBooked || slots[i].isBlocked) allBooked = false;
    }
    return CourtTimeRow(
      court: court,
      state: CourtTimeState.occupied,
      endTime: chain.endTime,
      slotStartTimes: chain.starts,
      canJoinWaitlist: allBooked,
    );
  }

  final step = _slotStep(court);
  final check = peakCheckForRange(
    rules: peakRules,
    courtId: court.id,
    slots: slots,
    selectedDay: day,
    start: first,
    end: last,
    slotDurationMinutes: step,
    now: now,
  );
  if (check.minSlots > chain.starts.length) {
    return CourtTimeRow(
      court: court,
      state: CourtTimeState.peakMinimum,
      endTime: chain.endTime,
      slotStartTimes: chain.starts,
      peakMinMinutes: check.minSlots * step,
    );
  }

  return CourtTimeRow(
    court: court,
    state: CourtTimeState.free,
    endTime: chain.endTime,
    slotStartTimes: chain.starts,
    priceReais: chain.priceReais,
    freeUntil: _freeUntil(slots, first),
  );
}

/// Fim do último slot livre e contíguo a partir de [from].
String _freeUntil(List<ArenaSlot> slots, int from) {
  var end = slots[from].endTime;
  for (var i = from + 1; i < slots.length; i++) {
    final s = slots[i];
    if (!s.isSelectable || _hm(s.startTime) != _hm(end)) break;
    end = s.endTime;
  }
  return _hm(end);
}

/// Quadra escolhida no horário: a preferida (a última que o atleta tocou, ou
/// a que veio no link) enquanto estiver livre; senão, a primeira livre.
CourtTimeRow? selectedCourtRow(CourtTime time, String? preferredCourtId) {
  CourtTimeRow? firstFree;
  for (final row in time.rows) {
    if (!row.isFree) continue;
    if (row.court.id == preferredCourtId) return row;
    firstFree ??= row;
  }
  return firstFree;
}

/// Durações oferecidas: múltiplos do passo da grade de cada quadra, até 3h.
List<int> courtDurationOptions(List<ArenaCourt> courts) {
  final out = <int>{};
  for (final court in bookableCourts(courts)) {
    final step = _slotStep(court);
    for (var m = step; m <= courtMaxDurationMinutes; m += step) {
      out.add(m);
    }
  }
  if (out.isEmpty) return const [60, 120, 180];
  return out.toList()..sort();
}

/// Duração que já vem escolhida: 1h quando existe; senão, a menor.
int defaultCourtDuration(List<int> options) {
  if (options.isEmpty || options.contains(60)) return 60;
  return options.first;
}

/// Preço de [minutes] no cartão da duração: o da quadra mais barata, pelo
/// valor da hora. [varies] avisa que há quadra mais cara ("desde R$ 70").
/// `null` quando nenhuma quadra tem preço.
({double priceReais, bool varies})? courtDurationPrice({
  required List<ArenaCourt> courts,
  required double? arenaFallbackPerHourReais,
  required int minutes,
}) {
  double? lowest;
  var varies = false;
  for (final court in bookableCourts(courts)) {
    final hourly = CourtPricing.resolveHourlyBase(
      court: court,
      arenaFallbackPerHourReais: arenaFallbackPerHourReais,
    );
    if (hourly == null) continue;
    if (lowest != null && hourly != lowest) varies = true;
    if (lowest == null || hourly < lowest) lowest = hourly;
  }
  if (lowest == null || minutes <= 0) return null;
  final price = (lowest * minutes / 60 * 100).roundToDouble() / 100;
  return (priceReais: price, varies: varies);
}

/// Linha de baixo do horário na grade: quantas quadras estão livres, o
/// mínimo do horário de pico ("mín. 2h") ou "Lotado".
String courtTimeChipSubtitle(CourtTime time) {
  final free = time.freeCourts;
  if (free > 0) return free == 1 ? '1 quadra' : '$free quadras';
  final peakMinutes = time.peakMinMinutes;
  if (peakMinutes != null) return 'mín. ${agendaDurationLabel(peakMinutes)}';
  return 'Lotado';
}

/// Linha de baixo da quadra: "Areia · livre até 19:00", o mínimo do horário
/// de pico ou "Ocupada neste horário".
String courtRowSubtitle(CourtTimeRow row, {String? surface}) {
  switch (row.state) {
    case CourtTimeState.free:
      final until = row.freeUntil ?? row.endTime;
      final label = surface?.trim() ?? '';
      return [if (label.isNotEmpty) label, 'livre até $until'].join(' · ');
    case CourtTimeState.peakMinimum:
      final minutes = row.peakMinMinutes;
      if (minutes == null) return 'Horário concorrido';
      return 'Horário concorrido · mínimo de ${agendaDurationLabel(minutes)}';
    case CourtTimeState.occupied:
      return 'Ocupada neste horário';
  }
}

/// O atleta já está na fila (esperando ou com a vaga oferecida) deste
/// horário exato nesta quadra.
bool isOnCourtWaitlist(
  Iterable<ArenaBookingWaitlistEntry> entries, {
  required String arenaId,
  required String courtId,
  required String dateKey,
  required String startTime,
  required String endTime,
}) {
  for (final e in entries) {
    if (!e.isActive || e.arenaId != arenaId || e.courtId != courtId) continue;
    if (!e.dateKey.startsWith(dateKey)) continue;
    if (_hm(e.startTime) == _hm(startTime) && _hm(e.endTime) == _hm(endTime)) {
      return true;
    }
  }
  return false;
}
