/// Regras puras do formulário "Avaliar a arena": opções que mudam com a nota,
/// régua com frases e a data do "Jogar de novo".
library;

import 'arena_review.dart';

/// O que as opções pedem: elogio (4 e 5) ou o que melhorar (1 a 3).
enum ArenaReviewTone { praise, improve }

ArenaReviewTone arenaReviewToneFor(int rating) =>
    rating >= 4 ? ArenaReviewTone.praise : ArenaReviewTone.improve;

/// Destaques de nota alta, com a cara da quadra de areia. Pontualidade fica de
/// fora: tem pergunta própria ([arenaReviewOnTimeQuestion]).
const List<String> arenaReviewPraiseTags = <String>[
  'Areia fofa e limpa',
  'Rede bem armada',
  'Iluminação',
  'Atendimento',
  'Vestiário',
  'Bar e água',
  'Estacionamento',
];

/// O que melhorar em nota de 1 a 3.
const List<String> arenaReviewImprovementTags = <String>[
  'Areia dura ou com pedras',
  'Rede ou antenas',
  'Iluminação fraca',
  'Atendimento',
  'Vestiário',
  'Falta de água',
  'Estacionamento',
];

/// Pergunta objetiva, respondida com Sim/Atrasou (gravada em `onTime`).
const String arenaReviewOnTimeQuestion = 'A quadra foi liberada no horário?';

/// Opções para a nota; sem nota, nenhuma (a pergunta só aparece depois).
List<String> arenaReviewTagsFor(int? rating) {
  if (rating == null) return const [];
  return switch (arenaReviewToneFor(rating)) {
    ArenaReviewTone.praise => arenaReviewPraiseTags,
    ArenaReviewTone.improve => arenaReviewImprovementTags,
  };
}

/// Título das opções, conforme o tom da nota.
String arenaReviewTagsTitle(ArenaReviewTone tone) => switch (tone) {
      ArenaReviewTone.praise => 'O que se destacou?',
      ArenaReviewTone.improve => 'O que pode melhorar?',
    };

/// Contagem ao lado do título: "Opcional" até marcar a primeira.
String arenaReviewTagsCount(int selected) => switch (selected) {
      0 => 'Opcional',
      1 => '1 marcada',
      _ => '$selected marcadas',
    };

/// Ao trocar a nota: no mesmo tom as opções ficam; se o tom vira (elogio ↔ o que
/// melhorar), a seleção zera. "Vestiário" marcado como destaque não pode ir a público
/// como "A melhorar: Vestiário" sem o atleta escolher.
Set<String> keepArenaReviewTags(
  Set<String> selected, {
  required int? from,
  required int to,
}) {
  if (from == null || arenaReviewToneFor(from) != arenaReviewToneFor(to)) {
    return const {};
  }
  return selected;
}

/// Uma frase por nota, para todo mundo usar a mesma régua.
String arenaReviewHint(int? rating) => switch (rating) {
      1 => 'Não dá para voltar',
      2 => 'Teve problema que atrapalhou o jogo',
      3 => 'Deu para jogar, mas pode melhorar',
      4 => 'Jogaria de novo aqui',
      5 => 'Quero voltar',
      _ => 'Só a nota é obrigatória; o resto é opcional',
    };

/// Próximo dia com o mesmo dia da semana do jogo, sempre depois de hoje.
DateTime arenaReviewRebookDate({
  required DateTime playedOn,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  var candidate = DateTime(playedOn.year, playedOn.month, playedOn.day + 7);
  while (!candidate.isAfter(today)) {
    candidate = DateTime(candidate.year, candidate.month, candidate.day + 7);
  }
  return candidate;
}

const _weekdayShort = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

/// "Sáb 22/11", para o cartão "Jogar de novo".
String arenaReviewRebookLabel(DateTime date) {
  final dd = date.day.toString().padLeft(2, '0');
  final mm = date.month.toString().padLeft(2, '0');
  return '${_weekdayShort[date.weekday - 1]} $dd/$mm';
}

/// Dia do jogo em `YYYY-MM-DD…`; null quando não dá para ler.
DateTime? _playedOn(PendingArenaReview target) => target.dateRaw.length >= 10
    ? DateTime.tryParse(target.dateRaw.substring(0, 10))
    : null;

String _joined(Iterable<String> parts, String separator) =>
    parts.map((p) => p.trim()).where((p) => p.isNotEmpty).join(separator);

/// "Quadra 2 · Sáb 26/12 · 18:00 – 19:00", sem o que a reserva não disser.
String arenaReviewBookingLine(PendingArenaReview target) {
  final day = _playedOn(target);
  return _joined([
    target.courtName,
    if (day != null) arenaReviewRebookLabel(day),
    _joined([target.startTime, target.endTime], ' – '),
  ], ' · ');
}

/// Até aqui o nome da arena fica inteiro na mesma linha da pergunta.
const int _shortArenaName = 14;

/// "Como foi jogar na Arena CFC?"; nome curto não quebra no meio.
String arenaReviewQuestion(String arenaName) {
  final name = arenaName.trim().isEmpty ? 'arena' : arenaName.trim();
  if (name.length >= _shortArenaName) return 'Como foi jogar na $name?';
  return 'Como foi jogar na\u00a0${name.replaceAll(' ', '\u00a0')}?';
}

/// Frase do "Avaliação enviada".
String arenaReviewSentMessage(String arenaName, int rating) {
  final arena = arenaName.trim().isEmpty ? 'A arena' : arenaName.trim();
  return switch (arenaReviewToneFor(rating)) {
    ArenaReviewTone.praise => '$arena vai ver o que se destacou.',
    ArenaReviewTone.improve =>
      '$arena recebe sua nota e o que pode melhorar. A resposta dela aparece '
          'no perfil da arena.',
  };
}

/// Próxima reserva sugerida depois de uma nota boa: mesmo dia da semana, horário e
/// quadra. A disponibilidade não é conferida aqui; os horários da arena mostram.
class ArenaReviewRebookSuggestion {
  const ArenaReviewRebookSuggestion({
    required this.date,
    required this.startTime,
    required this.courtName,
  });

  final DateTime date;
  final String startTime;
  final String courtName;

  /// "Sáb 02/01 · 18:00".
  String get whenLabel =>
      _joined([arenaReviewRebookLabel(date), startTime], ' · ');

  /// "Quadra 2 · mesmo horário".
  String get whereLabel => _joined([courtName, 'mesmo horário'], ' · ');
}

/// Sugestão do "Jogar de novo"; null em nota de 1 a 3 ou sem data e horário.
ArenaReviewRebookSuggestion? arenaReviewRebookFor(
  PendingArenaReview target, {
  required int rating,
  required DateTime now,
}) {
  if (arenaReviewToneFor(rating) != ArenaReviewTone.praise) return null;
  final played = _playedOn(target);
  final startTime = target.startTime.trim();
  if (played == null || startTime.isEmpty) return null;
  return ArenaReviewRebookSuggestion(
    date: arenaReviewRebookDate(playedOn: played, now: now),
    startTime: startTime,
    courtName: target.courtName,
  );
}

/// Campos em que a reserva e a arena guardam a capa, na ordem do app.
const _coverKeys = [
  'coverUrl',
  'arenaCoverUrl',
  'coverImageUrl',
  'imageUrl',
  'heroImageUrl',
];

/// Capa num documento de reserva ou de arena; null quando não há.
String? arenaReviewCoverFrom(Map<String, dynamic>? data) {
  for (final key in _coverKeys) {
    final value = data?[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}
