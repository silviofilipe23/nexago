import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_evaluations.dart';

/// Os dados do canvas aprovado (C · Treino do mês), com pessoas inventadas.

/// Qua 30/12/2026 12:00 em São Paulo.
final evolutionNow = DateTime.utc(2026, 12, 30, 15);

/// Notas na ordem dos fundamentos do esporte.
ProfessorEvaluation evaluation(
  String period,
  List<double> scores,
  double overall, {
  String sport = 'beachVolleyball',
  String professor = 'Camila Duarte',
  String comment = '',
  List<String> focus = const [],
  String? level,
}) => ProfessorEvaluation(
  id: '${professor}_$period',
  professorUid: professor,
  professorName: professor,
  athleteId: 'me',
  period: period,
  sport: sport,
  scores: {
    for (final (i, f) in evaluationFundamentals(sport).indexed) f.$1: scores[i],
  },
  overall: overall,
  comment: comment,
  focus: focus,
  suggestedLevel: level,
  status: ProfessorEvaluationStatus.sent,
);

final december = evaluation(
  '2026-12',
  const [7.5, 6.5, 7, 8, 5.5, 7],
  6.9,
  level: 'intermediario',
  comment:
      'Bia, o ataque está mais solto e o levantamento evoluiu muito. '
      'O bloqueio caiu um pouco: você está saltando cedo. Em janeiro vamos '
      'trabalhar o tempo do salto.',
  focus: const [
    'Tempo de salto no bloqueio',
    'Levantamento de costas',
    'Comunicação com a dupla',
  ],
);

/// Mais recente primeiro, como o provider entrega.
final sixMonths = [
  december,
  evaluation(
    '2026-11',
    const [7, 6.5, 6, 7.5, 6, 6.5],
    6.6,
    comment: 'Saque virou arma. Falta soltar o levantamento.',
    focus: const ['Levantamento de costas'],
  ),
  evaluation(
    '2026-10',
    const [6.5, 6.5, 6, 7, 6, 6],
    6.3,
    comment: 'Nenhuma falta no mês, e aparece no jogo.',
    focus: const ['Ataque na diagonal'],
  ),
  evaluation(
    '2026-09',
    const [6, 5.5, 5.5, 6.5, 5.5, 6],
    5.8,
    comment: 'A defesa deu um salto. Continue assim.',
    focus: const ['Recepção de saque flutuante'],
  ),
  evaluation(
    '2026-08',
    const [5.5, 5.5, 5, 6, 5, 5],
    5.3,
    comment: 'Saque e recepção mais firmes.',
    focus: const ['Defesa em pé'],
  ),
  evaluation(
    '2026-07',
    const [5, 5, 4.5, 5.5, 4.5, 5],
    4.9,
    comment: 'Boa base para começar.',
    focus: const ['Postura no levantamento'],
  ),
];

final footvolley = evaluation(
  '2026-12',
  const [6, 5.5, 5, 6.5, 5.5, 6],
  5.8,
  sport: 'footvolley',
  professor: 'Rafael Costa',
  comment: 'Primeiro mês no futevôlei. Bom domínio de peito.',
  focus: const ['Saque longo'],
);

ClassAgendaEntry trainingClass(String date, String mark) => ClassAgendaEntry(
  sessionId: date,
  arenaId: 'a1',
  arenaName: 'Arena Modelo',
  classId: 'c1',
  className: 'Intermediário B',
  teacherName: 'Camila Duarte',
  courtName: 'Quadra 2',
  date: date,
  startTime: '19:00',
  endTime: '20:00',
  startAt: null,
  status: 'scheduled',
  role: 'student',
  kind: 'regular',
  myMark: mark,
);

/// 6 seguidos, recorde de 14 e, em dezembro, 7 de 8 aulas.
final trainingHistory = [
  for (var d = 1; d <= 14; d++)
    trainingClass('2026-10-${'$d'.padLeft(2, '0')}', 'present'),
  trainingClass('2026-10-20', 'absent'),
  trainingClass('2026-12-01', 'present'),
  trainingClass('2026-12-03', 'absent'),
  for (final d in [8, 10, 15, 17, 22, 24])
    trainingClass('2026-12-${'$d'.padLeft(2, '0')}', 'present'),
];
