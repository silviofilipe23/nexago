/// Regras puras da ilha "Como foi jogar na arena?" da Agenda: o dia relativo,
/// a nota sob o dedo, os textos e as medidas da cápsula.
library;

import 'dart:ui' show Offset, Size;

import '../arena_review.dart';
import '../arena_review_pulso_logic.dart';

// ── Textos ────────────────────────────────────────────────────────────────

/// "HOJE", "ONTEM" ou "HÁ N DIAS" (a reserva do convite sempre já passou);
/// vazio quando a data não dá para ler.
String agendaReviewDayLabel(String dateRaw, {required DateTime now}) {
  final date = dateRaw.length >= 10
      ? DateTime.tryParse(dateRaw.substring(0, 10))
      : null;
  if (date == null) return '';
  // Em UTC todo dia tem 24 horas: horário de verão não rouba um dia da conta.
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (days <= 0) return 'HOJE';
  if (days == 1) return 'ONTEM';
  return 'HÁ $days DIAS';
}

/// "18:00 – 19:00", sem o que a reserva não disser.
String agendaReviewHours(PendingArenaReview review) => [
  review.startTime.trim(),
  review.endTime.trim(),
].where((time) => time.isNotEmpty).join(' – ');

/// Até aqui o nome da arena cabe inteiro numa linha só dele.
const int _shortArenaName = 14;

bool agendaReviewShortName(String arenaName) =>
    _nameOf(arenaName).length <= _shortArenaName;

String _nameOf(String arenaName) =>
    arenaName.trim().isEmpty ? 'arena' : arenaName.trim();

/// A pergunta como a cápsula a escreve: nome curto vai inteiro para a segunda
/// linha; o longo quebra onde couber.
String agendaReviewQuestion(String arenaName) {
  final name = _nameOf(arenaName);
  return agendaReviewShortName(arenaName)
      ? 'Como foi jogar na\n${name.replaceAll(' ', '\u00a0')}?'
      : 'Como foi jogar na $name?';
}

/// A pergunta e a reserva, para o leitor de tela.
String agendaReviewSpoken(PendingArenaReview review, {required DateTime now}) {
  final day = agendaReviewDayLabel(review.dateRaw, now: now).toLowerCase();
  final booking = [
    if (day.isNotEmpty) '${day[0].toUpperCase()}${day.substring(1)}',
    review.courtName.trim(),
    agendaReviewHours(review),
  ].where((part) => part.isNotEmpty).join(', ');
  return 'Como foi jogar na ${_nameOf(review.arenaName)}? $booking'.trim();
}

// ── Gesto ─────────────────────────────────────────────────────────────────

/// Quanto o dedo pode sair antes da primeira estrela, e para cima ou para
/// baixo do meio delas, sem desistir.
const double _startSlack = 14;
const double _crossSlack = 64;

/// Nota sob o dedo em [position], dentro da faixa das estrelas de tamanho
/// [track]; `null` quando ele saiu dela (soltar ali desiste). Passar do fim
/// continua valendo 5: quem quer a última estrela costuma ir além dela.
int? agendaReviewRatingAt(Offset position, Size track) {
  final left = position.dx < -_startSlack;
  final away = (position.dy - track.height / 2).abs() > _crossSlack;
  if (left || away) return null;
  return arenaPulsoRatingAt(position.dx, track.width);
}

// ── Medidas ───────────────────────────────────────────────────────────────

/// Medidas da ilha para a coluna em que ela está. Os números são os do desenho
/// (358 de largura num celular de 390).
class AgendaReviewIslandMetrics {
  AgendaReviewIslandMetrics({
    required this.width,
    required double textFactor,
    required this.belowPendencies,
  }) : textFactor = textFactor.clamp(1, maxTextFactor).toDouble();

  final double width;

  /// Escala de fonte do sistema, com o mesmo teto da pílula e do passe.
  final double textFactor;

  /// Dividindo o alto da tela com "Precisa de você", cede altura ao passe.
  final bool belowPendencies;

  static const double maxTextFactor = 1.3;

  static const double _alone = 88;
  static const double _shared = 80;

  /// Duas linhas da pergunta: o que cresce com a fonte.
  static const double _growing = 36;

  static const double photoWidth = 104;
  static const double textLeft = 106;
  static const double starsHeight = 44;
  static const double starsLeft = 96;

  /// Alvo de cada estrela. Abaixo de [_touch] só em tela de 320, onde os cinco
  /// não cabem ao lado da foto.
  static const double _touch = 44;
  static const double _minCell = 36;
  static const double _maxCell = 52;

  /// O "+10 XP" embaixo do X, ou só a folga da borda.
  static const double _xpColumn = 42;
  static const double _edge = 6;

  static const double _notice = 52;
  static const double _noticeText = 33;
  static const double _hintLine = 15;
  static const double _hintWidth = 212;
  static const double _undoWidth = 124;

  double get height =>
      (belowPendencies ? _shared : _alone) + _growing * (textFactor - 1);

  /// Cabe o "+10 XP" na linha das estrelas; senão ele vai para a foto.
  bool get xpBesideStars => width >= starsLeft + _touch * 5 + _xpColumn;

  double get cell =>
      ((width - starsLeft - (xpBesideStars ? _xpColumn : _edge)) / 5)
          .clamp(_minCell, _maxCell)
          .toDouble();

  double get starsWidth => cell * arenaPulsoStars;

  /// "Dá para avaliar no detalhe da reserva" não cabe numa linha.
  bool get wrapsHint => width - _undoWidth < _hintWidth * textFactor;

  double get dismissedHeight =>
      _notice +
      _noticeText * (textFactor - 1) +
      (wrapsHint ? _hintLine * textFactor : 0);

  double get sentHeight => _notice;

  /// Vão entre a pílula "Precisa de você" e a ilha.
  double get gapAbove => belowPendencies ? 2 : 0;

  /// Quanto a página reserva para uma cápsula de altura [capsule], com os vãos.
  double slotHeight(double capsule) {
    final tight = belowPendencies && capsule >= height;
    return gapAbove + capsule + (tight ? 2 : 4);
  }
}
