import 'package:flutter/foundation.dart';

import '../../../professor_mode/domain/professor_lesson_plans.dart';
import 'class_agenda_entry.dart';

/// O que o Ingresso (detalhe da aula) escreve e oferece, já decidido por
/// `buildClassTicket`. Os widgets só desenham.

/// O momento da aula para o atleta: a cor da faixa do alto.
enum ClassTicketTone {
  /// Marcada, sem resposta.
  waiting,

  /// "Vou", check-in feito ou presença na chamada.
  confirmed,

  /// Janela do check-in aberta.
  checkIn,

  /// Avisou que não vai, ou faltou.
  away,
  canceled,

  /// Passou sem chamada, ou não é aula de aluno.
  neutral,
}

@immutable
class ClassTicket {
  const ClassTicket({
    required this.entry,
    required this.tone,
    required this.band,
    required this.dateLabel,
    required this.typeLabel,
    required this.spoken,
    required this.attendance,
    required this.stub,
    required this.back,
    required this.stamped,
    required this.showsShortcuts,
    required this.showsStory,
    required this.reviewKey,
  });

  final ClassAgendaEntry entry;
  final ClassTicketTone tone;

  /// "AGENDADA", "CHECK-IN ABERTO"…
  final String band;

  /// "SEG · 28 DEZ".
  final String dateLabel;
  final String typeLabel;

  /// O bilhete numa frase, para o leitor de tela.
  final String spoken;

  /// O estado da chamada, no alto do canhoto. `null` quando o canhoto já o
  /// diz por extenso.
  final String? attendance;
  final ClassTicketStub stub;

  /// `null` = nada no verso: o bilhete não vira.
  final ClassTicketBack? back;

  /// Leva o carimbo "PRESENTE".
  final bool stamped;

  /// "Como chegar" e "Calendário".
  final bool showsShortcuts;
  final bool showsStory;

  /// Chave de "Avaliar aula"; `null` = nada a avaliar.
  final String? reviewKey;

  bool get isCanceled => entry.isCanceled;
  bool get isPresent => entry.myMark == 'present';
}

/// O canhoto: a presença do atleta neste momento.
@immutable
sealed class ClassTicketStub {
  const ClassTicketStub();
}

/// "Vou" / "Não vou".
final class TicketStubAsk extends ClassTicketStub {
  const TicketStubAsk({required this.hint});

  final ClassTicketHint hint;
}

/// Confirmou que vai; ainda dá para desistir.
final class TicketStubGoing extends ClassTicketStub {
  const TicketStubGoing({required this.checkInOpens, required this.hint});

  /// "Check-in abre às 18:00".
  final String checkInOpens;
  final ClassTicketHint hint;
}

/// Janela do check-in aberta: ganha de qualquer resposta.
final class TicketStubCheckIn extends ClassTicketStub {
  const TicketStubCheckIn({
    required this.title,
    required this.note,
    required this.isConfirmed,
    required this.canDecline,
  });

  /// "Aula começa em 36 min".
  final String title;
  final String note;

  /// [note] é a presença confirmada.
  final bool isConfirmed;

  /// Ainda dá para avisar "Não vou".
  final bool canDecline;
}

/// Avisou que não vai (ou a falta foi justificada) e há o que fazer.
final class TicketStubAway extends ClassTicketStub {
  const TicketStubAway({
    required this.title,
    required this.note,
    required this.creditId,
    required this.canReturn,
    this.isLate = false,
  });

  final String title;
  final String note;

  /// Crédito ganho com este aviso, ainda livre: "Escolher horário".
  final String? creditId;

  /// Ainda dá para voltar atrás com "Vou".
  final bool canReturn;

  /// Avisou tarde: [note] diz que não há crédito.
  final bool isLate;
}

/// Os três números do treino.
final class TicketStubNumbers extends ClassTicketStub {
  const TicketStubNumbers();
}

/// Só o estado, sem ação.
final class TicketStubInfo extends ClassTicketStub {
  const TicketStubInfo({
    required this.title,
    this.note,
    this.isPositive = false,
  });

  final String title;
  final String? note;

  /// Check-in feito ou presença: leva o "✓" verde.
  final bool isPositive;
}

final class TicketStubCanceled extends ClassTicketStub {
  const TicketStubCanceled({required this.title});

  final String title;
}

/// O que acontece com o crédito se o atleta não for.
@immutable
class ClassTicketHint {
  const ClassTicketHint({
    required this.lead,
    this.strong,
    this.isCredit = false,
  });

  final String lead;
  final String? strong;

  /// [strong] é uma vantagem (azul), e não um aviso.
  final bool isCredit;
}

/// O verso: a prévia do plano ou, depois da aula, o feedback do professor.
@immutable
class ClassTicketBack {
  const ClassTicketBack({
    required this.view,
    required this.cornerLabel,
    required this.peekLabel,
    required this.peekText,
    required this.openLabel,
    this.feedbackAgo,
  });

  final LessonPlanView view;

  /// Na faixa, ao lado do canto dobrado: "VER PLANO" / "VER FEEDBACK".
  final String cornerLabel;

  /// A linha da frente que chama para o verso.
  final String peekLabel;
  final String peekText;

  /// Botão que abre a tela inteira.
  final String openLabel;

  /// "há 20 min"; `null` sem feedback ou sem a hora do envio.
  final String? feedbackAgo;

  LessonViewFeedback? get feedback => view.feedback;
  bool get showsFeedback => view.feedback != null;
  bool get showsPlan => view.planVisible;
}
