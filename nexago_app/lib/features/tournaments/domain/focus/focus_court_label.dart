/// O nome curto da quadra, sem a palavra "Quadra" que a tela já escreve ao
/// lado: "Quadra 3", "Q3" e "3" viram "3"; "Quadra Central" vira "Central".
/// `null` sem quadra marcada.
String? focusCourtShortLabelOf(String? courtLabel) {
  final raw = (courtLabel ?? '').trim();
  if (raw.isEmpty) return null;
  final short = raw
      .replaceFirst(
        RegExp(r'^quadra\b[\s:.-]*(?:n[º°.]\s*)?', caseSensitive: false),
        '',
      )
      .trim();
  if (short.isEmpty) return null;
  final numbered = RegExp(r'^q\s*(\d+)$', caseSensitive: false);
  return numbered.firstMatch(short)?.group(1) ?? short;
}
