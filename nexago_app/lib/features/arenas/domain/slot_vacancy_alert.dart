import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/formatting/app_date_format.dart';

/// Alerta em `users/{uid}/slotVacancyAlerts/{alertId}` quando uma quadra lota.
///
/// Sem [startTime] é o aviso do dia inteiro ("Este dia lotou"); com ele, o
/// aviso de um horário ("Avise-me se abrir vaga às 19:00"), que o servidor só
/// dispara quando a reserva liberada cruza [startTime]–[endTime].
class SlotVacancyAlert {
  const SlotVacancyAlert({
    required this.id,
    required this.arenaId,
    required this.courtId,
    required this.dateKey,
    this.startTime,
    this.endTime,
    this.arenaName,
    this.courtName,
    this.active = true,
    this.createdAt,
  });

  final String id;
  final String arenaId;
  final String courtId;
  final String dateKey;

  /// "HH:MM"; `null` no aviso do dia inteiro.
  final String? startTime;
  final String? endTime;
  final String? arenaName;
  final String? courtName;
  final bool active;
  final DateTime? createdAt;

  bool get isTimeAlert => startTime != null;

  /// Id do documento. O do dia inteiro segue `arena_quadra_data` (o mesmo de
  /// sempre); o por horário acrescenta `_HHMM`.
  static String documentId({
    required String arenaId,
    required String courtId,
    required String dateKey,
    String? startTime,
  }) {
    final base = '${arenaId.trim()}_${courtId.trim()}_$dateKey';
    final time = startTime?.trim() ?? '';
    if (time.isEmpty) return base;
    return '${base}_${time.replaceAll(':', '')}';
  }

  static String dateKeyFrom(DateTime day) => calendarDateKey(day);

  static String? _time(Object? raw) {
    if (raw is! String) return null;
    final t = raw.trim();
    return t.isEmpty ? null : t;
  }

  factory SlotVacancyAlert.fromFirestore(
      String docId, Map<String, dynamic> data) {
    final created = data['createdAt'];
    DateTime? at;
    if (created is Timestamp) at = created.toDate();
    return SlotVacancyAlert(
      id: docId,
      arenaId: (data['arenaId'] as String?)?.trim() ?? '',
      courtId: (data['courtId'] as String?)?.trim() ?? '',
      dateKey: (data['date'] as String?)?.trim() ?? '',
      startTime: _time(data['startTime']),
      endTime: _time(data['endTime']),
      arenaName: (data['arenaName'] as String?)?.trim(),
      courtName: (data['courtName'] as String?)?.trim(),
      active: data['active'] as bool? ?? true,
      createdAt: at,
    );
  }

  Map<String, dynamic> toFirestore() => <String, dynamic>{
        'arenaId': arenaId,
        'courtId': courtId,
        'date': dateKey,
        if (startTime != null && startTime!.isNotEmpty) 'startTime': startTime,
        if (endTime != null && endTime!.isNotEmpty) 'endTime': endTime,
        if (arenaName != null && arenaName!.isNotEmpty) 'arenaName': arenaName,
        if (courtName != null && courtName!.isNotEmpty) 'courtName': courtName,
        'active': active,
        'createdAt': FieldValue.serverTimestamp(),
      };
}

/// Chave para providers de alerta. Com [startTime], é o aviso de um horário;
/// [endTime] só vai para o documento (não muda a identidade do aviso).
class SlotVacancyAlertKey {
  const SlotVacancyAlertKey({
    required this.arenaId,
    required this.courtId,
    required this.date,
    this.startTime,
    this.endTime,
  });

  final String arenaId;
  final String courtId;
  final DateTime date;
  final String? startTime;
  final String? endTime;

  String get dateKey => SlotVacancyAlert.dateKeyFrom(date);

  String get documentId => SlotVacancyAlert.documentId(
        arenaId: arenaId,
        courtId: courtId,
        dateKey: dateKey,
        startTime: startTime,
      );

  @override
  bool operator ==(Object other) {
    return other is SlotVacancyAlertKey &&
        other.arenaId == arenaId &&
        other.courtId == courtId &&
        other.dateKey == dateKey &&
        other.startTime == startTime;
  }

  @override
  int get hashCode => Object.hash(arenaId, courtId, dateKey, startTime);
}

/// Avisos de um atleta numa arena e num dia (chave do provider da agenda).
typedef SlotVacancyDayQuery = ({String arenaId, String dateKey});

/// Inícios ("HH:MM") com aviso por horário ativo em alguma das [courtIds].
Set<String> activeAlertStartTimes(
  Iterable<SlotVacancyAlert> alerts,
  Set<String> courtIds,
) {
  return {
    for (final a in alerts)
      if (a.active && a.startTime != null && courtIds.contains(a.courtId))
        a.startTime!,
  };
}

/// Um aviso por quadra para o horário [startTime]–[endTime] do dia: abrir
/// vaga em qualquer uma das [courtIds] serve (o atleta quer o horário, não a
/// quadra; na arena que define a quadra, são as quadras do esporte).
List<SlotVacancyAlertKey> timeAlertKeys({
  required String arenaId,
  required Iterable<String> courtIds,
  required DateTime day,
  required String startTime,
  required String endTime,
}) {
  return List.unmodifiable([
    for (final courtId in courtIds)
      SlotVacancyAlertKey(
        arenaId: arenaId,
        courtId: courtId,
        date: day,
        startTime: startTime,
        endTime: endTime,
      ),
  ]);
}
