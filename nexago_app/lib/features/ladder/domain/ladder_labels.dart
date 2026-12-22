import '../../../core/time/nexago_event_timezone.dart';
import 'ladder.dart';
import 'ladder_calendar.dart';
import 'ladder_group.dart';
import 'ladder_group_logic.dart';

/// Textos do Ranking Escada no app. Datas sempre no horário de Brasília.

const List<String> _weekdays = [
  'seg',
  'ter',
  'qua',
  'qui',
  'sex',
  'sáb',
  'dom'
];

String _two(int n) => n.toString().padLeft(2, '0');

/// "sáb, 06/02 às 19:00".
String ladderDateTimeLabel(DateTime instant) {
  final d = toNexagoEventLocal(instant);
  return '${_weekdays[d.weekday - 1]}, ${_two(d.day)}/${_two(d.month)} '
      'às ${_two(d.hour)}:${_two(d.minute)}';
}

/// "sáb, 06/02".
String ladderDayLabel(DateTime instant) {
  final d = toNexagoEventLocal(instant);
  return '${_weekdays[d.weekday - 1]}, ${_two(d.day)}/${_two(d.month)}';
}

/// Último dia de um prazo que vence às 00:00 (fim do dia anterior):
/// "sex, 05/02".
String ladderDeadlineDayLabel(DateTime endOfDay) =>
    ladderDayLabel(endOfDay.subtract(const Duration(minutes: 1)));

/// "01/02 – 21/02": o período de uma etapa.
String ladderWindowLabel(LadderRoundWindow window) {
  String day(DateTime instant) {
    final d = toNexagoEventLocal(instant);
    return '${_two(d.day)}/${_two(d.month)}';
  }

  return '${day(window.startsAt)} – '
      '${day(window.endsAt.subtract(const Duration(minutes: 1)))}';
}

/// "seg, 01/02" a partir de `AAAA-MM-DD`.
String ladderDayKeyLabel(String key) {
  final anchor = nexagoEventDayKeyAnchor(key);
  return anchor == null ? '' : ladderDayLabel(anchor);
}

String ladderStatusLabel(LadderStatus status) => switch (status) {
      LadderStatus.draft => 'Começa em breve',
      LadderStatus.running => 'Em andamento',
      LadderStatus.closed => 'Encerrado',
      LadderStatus.cancelled => 'Cancelado',
    };

const Map<String, String> _sportLabels = {
  'padel': 'Padel',
  'beachTennis': 'Beach tennis',
  'tennis': 'Tênis',
};

String ladderSportLabel(String code) => _sportLabels[code] ?? code;

String walkoverReasonLabel(LadderWalkoverReason reason) => switch (reason) {
      LadderWalkoverReason.noProposal => 'não propôs data no prazo',
      LadderWalkoverReason.noAnswer => 'não respondeu às propostas',
      LadderWalkoverReason.refusedFixedDate => 'recusou a data fixada',
      LadderWalkoverReason.organizer => 'marcado pelo organizador',
    };

String fixedByLabel(LadderFixedBy by) => switch (by) {
      LadderFixedBy.consensus => 'todos aceitaram',
      LadderFixedBy.first => 'fixada pelo 1º do grupo',
      LadderFixedBy.server => 'fixada pelo prazo (mais aceites)',
      LadderFixedBy.organizer => 'fixada pelo organizador',
    };

/// "▲ 2", "▼ 1", "=".
String deltaLabel(int delta) {
  if (delta < 0) return '▲ ${-delta}';
  if (delta > 0) return '▼ $delta';
  return '=';
}

/// Movimento da última rodada fechada na lista, ou `null` sem histórico.
String? lastMoveLabel(LadderEntry entry) {
  final last = entry.lastRound;
  if (last == null) return null;
  if (last.outcome == LadderRoundOutcome.idle) return 'sem grupo';
  if (last.walkover) return 'W.O. ${deltaLabel(last.delta ?? 0)}';
  return deltaLabel(last.delta ?? 0);
}

/// Cartão de cima do grupo: o que fazer agora e até quando.
({String title, String detail}) groupStepCopy({
  required LadderGroupStep step,
  required LadderGroup group,
  required LadderRoundWindow? window,
}) {
  final responsible = group.firstNameOf(group.responsibleId);
  final first = firstOfGroup(group);
  final fixed = fixedProposalOf(group);
  final fixedWhen =
      fixed?.startsAt == null ? '' : ladderDateTimeLabel(fixed!.startsAt!);
  final proposeBy = window == null
      ? ''
      : ' até ${ladderDeadlineDayLabel(window.proposalDeadline)}';
  final answerBy = window == null
      ? ''
      : ' até ${ladderDeadlineDayLabel(window.scheduleDeadline)}';
  final contestBy = contestDeadline(group);
  switch (step) {
    case LadderGroupStep.closed:
      return (
        title: 'Rodada fechada',
        detail: 'Veja abaixo a classificação final do grupo.',
      );
    case LadderGroupStep.walkover:
      final entry = group.walkovers.entries.first;
      return (
        title: 'Grupo com W.O.',
        detail: '${group.firstNameOf(entry.key)} levou W.O. '
            '(${walkoverReasonLabel(entry.value)}). O grupo não joga nesta '
            'rodada: quem levou W.O. desce 2 grupos e os outros ficam.',
      );
    case LadderGroupStep.proposeDate:
      return (
        title: 'Você marca o jogo',
        detail: 'Proponha dia, hora e lugar$proposeBy. Sem proposta no '
            'prazo, quem marca leva W.O.',
      );
    case LadderGroupStep.waitProposal:
      return (
        title: 'Aguardando a data',
        detail: '$responsible marca o jogo e tem$proposeBy para propor. '
            'Você também pode sugerir uma data.',
      );
    case LadderGroupStep.answer:
      return (
        title: 'Responda à proposta',
        detail: 'Diga se pode jogar$answerBy. Quem não responde a nenhuma '
            'proposta leva W.O.',
      );
    case LadderGroupStep.fixDate:
      return (
        title: 'Você fixa a data',
        detail: 'Sem consenso até aqui, o 1º do grupo escolhe uma das datas '
            'propostas$answerBy. Quem não puder ir leva W.O.',
      );
    case LadderGroupStep.waitSchedule:
      final who = first == null ? 'o 1º do grupo' : group.firstNameOf(first);
      return (
        title: 'Aguardando os outros',
        detail: 'Falta todo mundo aceitar a mesma data. Sem consenso, $who '
            'fixa uma delas no 6º e no 7º dia.',
      );
    case LadderGroupStep.waitGame:
      return (
        title: 'Jogo marcado',
        detail:
            '$fixedWhen${fixed?.place.isNotEmpty == true ? ' · ${fixed!.place}' : ''}. '
            'Depois do jogo, qualquer um do grupo lança o placar.',
      );
    case LadderGroupStep.reportResult:
      return (
        title: 'Lance o placar',
        detail: 'Os ${group.games.length} jogos de uma vez. Os outros têm '
            '24h para conferir.',
      );
    case LadderGroupStep.checkResult:
      return (
        title: 'Confira o placar',
        detail: '${group.firstNameOf(group.reportedBy ?? '')} lançou o '
            'placar. Se algo estiver errado, conteste'
            '${contestBy == null ? '' : ' até ${ladderDateTimeLabel(contestBy)}'}.',
      );
    case LadderGroupStep.resultReported:
      return (
        title: 'Placar lançado',
        detail: 'Sem contestação em 24h, o placar fica confirmado.',
      );
    case LadderGroupStep.contested:
      return (
        title: 'Placar contestado',
        detail: 'O organizador confere e confirma ou corrige até o fechamento.',
      );
    case LadderGroupStep.confirmed:
      return (
        title: 'Placar confirmado',
        detail: 'A classificação vale no fechamento da rodada.',
      );
  }
}
