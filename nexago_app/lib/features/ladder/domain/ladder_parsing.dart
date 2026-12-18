/// Leitura tolerante dos docs do Ranking Escada: campo ausente ou de tipo
/// errado vira o vazio do tipo, nunca exceção. Datas chegam como [DateTime]
/// (a infraestrutura troca o `Timestamp`) ou em ms.
library;

String readString(Object? raw) => raw is String ? raw.trim() : '';

String? readOptionalString(Object? raw) {
  final value = readString(raw);
  return value.isEmpty ? null : value;
}

int? readOptionalInt(Object? raw) =>
    raw is num && raw == raw.roundToDouble() ? raw.toInt() : null;

int readInt(Object? raw, {int fallback = 0}) =>
    readOptionalInt(raw) ?? fallback;

DateTime? readDate(Object? raw) {
  if (raw is DateTime) return raw;
  if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
  return null;
}

Map<Object?, Object?> readMap(Object? raw) =>
    raw is Map ? Map<Object?, Object?>.from(raw) : const {};

List<Map<Object?, Object?>> readMapList(Object? raw) {
  if (raw is! List) return const [];
  return List.unmodifiable(
    raw.whereType<Map>().map(Map<Object?, Object?>.from),
  );
}

List<String> readStringList(Object? raw) {
  if (raw is! List) return const [];
  return List.unmodifiable(
    raw.whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty),
  );
}
