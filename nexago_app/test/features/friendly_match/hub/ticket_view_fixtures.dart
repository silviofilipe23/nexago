import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

/// Os bilhetes das pranchas aprovadas, montados à mão: o desenho do bilhete
/// não depende do construtor.
const _duda = InviteFaceView(uid: 'duda', name: 'Duda');
const _caio = InviteFaceView(uid: 'caio', name: 'Caio');
const _rafa = InviteFaceView(uid: 'rafa', name: 'Rafa');

InviteFaceView face(String name,
        [InviteFaceState state = InviteFaceState.none]) =>
    InviteFaceView(
      uid: name.toLowerCase().replaceAll('é', 'e'),
      name: name,
      state: state,
    );

const viewerFace = InviteFaceView(
  uid: 'eu',
  name: 'Teo',
  state: InviteFaceState.mine,
  isViewer: true,
);

const viewerAcceptedFace = InviteFaceView(
  uid: 'eu',
  name: 'Teo',
  state: InviteFaceState.accepted,
  isViewer: true,
);

/// Grupo de Duda, hoje às 18:00, prazo curto.
final dudaTicket = InviteTicketView(
  matchId: 'duda',
  group: InviteHubGroup.received,
  statusLabel: 'Responda até 17:00',
  statusIcon: InviteTicketStatusIcon.clock,
  tone: InviteTicketTone.urgent,
  urgency: 'restam 2h20',
  dayLabel: 'Hoje',
  timeLabel: '18:00',
  dateLabel: 'sáb, 26 dez',
  weekdayShort: 'sáb',
  dayNumber: '26',
  monthShort: 'dez',
  placeLabel: 'Areia Norte',
  faces: const [_duda],
  title: 'Duda',
  rankHolderUid: 'duda',
  subtitle: 'Amistoso · Beach tennis',
  compatibility: 94,
  message: '“Falta gente pra fechar a quadra. Bora?”',
  slotFaces: [
    face('Léo', InviteFaceState.accepted),
    viewerFace,
    face('Nanda', InviteFaceState.waiting),
  ],
  slotsHeadline: 'Faltam 2 vagas',
  slotsDetail: '1/3 confirmados · Léo vai jogar',
  canRespond: true,
  accepted: InviteTicketAccepted(
    statusLabel: 'Presença confirmada',
    title: 'Presença confirmada!',
    body: 'Falta 1 vaga para fechar o jogo.',
    landsIn: InviteHubGroup.sent,
    slotFaces: [
      face('Léo', InviteFaceState.accepted),
      viewerAcceptedFace,
      face('Nanda', InviteFaceState.waiting),
    ],
    slotsHeadline: 'Falta 1 vaga',
    slotsDetail: 'Você e Léo vão jogar',
  ),
  semanticLabel:
      'Abrir convite, Duda. Amistoso · Beach tennis, sáb, 26 dez às 18:00, '
      'Areia Norte. Responda até 17:00',
);

/// 1:1 de Caio, amanhã às 08:00, com horário alternativo.
final caioTicket = InviteTicketView(
  matchId: 'caio',
  group: InviteHubGroup.received,
  statusLabel: 'Responda até amanhã, 07:00',
  statusIcon: InviteTicketStatusIcon.clock,
  tone: InviteTicketTone.neutral,
  dayLabel: 'Amanhã',
  timeLabel: '08:00',
  dateLabel: 'dom, 27 dez',
  weekdayShort: 'dom',
  dayNumber: '27',
  monthShort: 'dez',
  placeLabel: 'Arena Beira Lago',
  faces: const [_caio],
  title: 'Caio',
  rankHolderUid: 'caio',
  subtitle: 'Formar dupla · Vôlei de praia',
  compatibility: 88,
  message: '“Procuro dupla pro Circuito Cerrado. Topa um treino pra testar?”',
  alternative: InviteTicketAlternative(
    time: DateTime(2026, 12, 27, 10),
    title: 'Também pode dom 10:00',
    subtitle: 'Horário que Caio ofereceu',
    buttonLabel: 'Sugerir 10:00',
  ),
  canRespond: true,
  accepted: const InviteTicketAccepted(
    statusLabel: 'Confirmado',
    title: 'Deu match!',
    body: 'Jogo confirmado',
    landsIn: InviteHubGroup.games,
  ),
  semanticLabel:
      'Abrir convite, Caio. Formar dupla · Vôlei de praia, dom, 27 dez às '
      '08:00, Arena Beira Lago. Responda até amanhã, 07:00',
);

/// O convite de Duda depois de aceito, em Enviados.
final waitingTicket = InviteTicketView(
  matchId: 'duda',
  group: InviteHubGroup.sent,
  statusLabel: 'Aguardando Nanda',
  statusIcon: InviteTicketStatusIcon.hourglass,
  tone: InviteTicketTone.waiting,
  sideNote: '2/3 confirmados',
  dayLabel: 'Hoje',
  timeLabel: '18:00',
  dateLabel: 'sáb, 26 dez',
  weekdayShort: 'sáb',
  dayNumber: '26',
  monthShort: 'dez',
  placeLabel: 'Areia Norte',
  faces: const [_duda],
  title: 'Duda',
  rankHolderUid: 'duda',
  subtitle: 'Amistoso · Beach tennis',
  compatibility: 94,
  slotFaces: [
    face('Léo', InviteFaceState.accepted),
    viewerAcceptedFace,
    face('Nanda', InviteFaceState.waiting),
  ],
  slotsHeadline: 'Falta 1 vaga',
  slotsDetail: 'Você e Léo vão jogar',
  semanticLabel:
      'Abrir convite, Duda. Amistoso · Beach tennis, sáb, 26 dez às 18:00, '
      'Areia Norte. Aguardando Nanda',
);

/// Treino de quem olha com uma vaga a repor.
final openSlotTicket = InviteTicketView(
  matchId: 'vaga',
  group: InviteHubGroup.sent,
  statusLabel: 'Bia recusou',
  statusIcon: InviteTicketStatusIcon.declined,
  tone: InviteTicketTone.declined,
  sideNote: '1/3 confirmados',
  dayLabel: 'Terça',
  timeLabel: '19:30',
  dateLabel: 'ter, 29 dez',
  weekdayShort: 'ter',
  dayNumber: '29',
  monthShort: 'dez',
  placeLabel: 'Arena Cerrado',
  faces: [
    face('Nanda', InviteFaceState.accepted),
    face('Rafa', InviteFaceState.waiting),
    face('Bia', InviteFaceState.declined),
  ],
  title: 'Nanda, Rafa e Bia',
  subtitle: 'Treino · Futevôlei',
  noteStrong: 'Faltam 2 vagas.',
  noteRest: 'Rafa não respondeu.',
  action: const InviteTicketAction(
    kind: InviteTicketActionKind.fillSlot,
    label: 'Repor vaga',
    slotIndex: 2,
  ),
  semanticLabel:
      'Abrir convite, Nanda, Rafa e Bia. Treino · Futevôlei, ter, 29 dez às '
      '19:30, Arena Cerrado. Bia recusou',
);

/// 1:1 para Léo, sem local, esperando resposta.
final leoTicket = InviteTicketView(
  matchId: 'leo',
  group: InviteHubGroup.sent,
  statusLabel: 'Aguardando Léo',
  statusIcon: InviteTicketStatusIcon.hourglass,
  tone: InviteTicketTone.waiting,
  dayLabel: 'Quarta',
  timeLabel: '07:00',
  dateLabel: 'qua, 30 dez',
  weekdayShort: 'qua',
  dayNumber: '30',
  monthShort: 'dez',
  placeLabel: 'Local a combinar',
  placeUndefined: true,
  faces: [face('Léo')],
  title: 'Léo',
  rankHolderUid: 'leo',
  subtitle: 'Amistoso · Beach tennis',
  compatibility: 91,
  semanticLabel:
      'Abrir convite, Léo. Amistoso · Beach tennis, qua, 30 dez às 07:00, '
      'Local a combinar. Aguardando Léo',
);

/// Jogo de hoje com o check-in aberto e Nanda já na arena.
final checkInTicket = InviteTicketView(
  matchId: 'check',
  group: InviteHubGroup.games,
  statusLabel: 'Check-in aberto',
  statusIcon: InviteTicketStatusIcon.checkIn,
  tone: InviteTicketTone.confirmed,
  sideNote: 'em 1h20',
  dayLabel: 'Hoje',
  timeLabel: '16:00',
  dateLabel: 'sáb, 26 dez',
  weekdayShort: 'sáb',
  dayNumber: '26',
  monthShort: 'dez',
  placeLabel: 'Arena Beira Lago',
  faces: [face('Nanda', InviteFaceState.arrived), face('Léo'), face('Duda')],
  title: 'Nanda, Léo e Duda',
  subtitle: 'Amistoso · Beach tennis',
  noteStrong: 'Nanda',
  noteRest: 'já fez check-in.',
  action: const InviteTicketAction(
    kind: InviteTicketActionKind.checkIn,
    label: 'Fazer check-in',
  ),
  semanticLabel:
      'Abrir jogo com Nanda, Léo e Duda. Amistoso · Beach tennis, sáb, 26 dez '
      'às 16:00, Arena Beira Lago. Check-in aberto',
);

/// Treino de quinta com Rafa: falta avaliar.
const rafaTicket = InviteTicketView(
  matchId: 'rafa',
  group: InviteHubGroup.games,
  statusLabel: 'Aguardando avaliação',
  statusIcon: InviteTicketStatusIcon.star,
  tone: InviteTicketTone.review,
  dayLabel: '24 dez',
  timeLabel: '18:00',
  dateLabel: 'qui, 24 dez',
  weekdayShort: 'qui',
  dayNumber: '24',
  monthShort: 'dez',
  placeLabel: 'Areia Norte',
  faces: [_rafa],
  title: 'Rafa',
  rankHolderUid: 'rafa',
  subtitle: 'Treino · Vôlei de praia',
  action: InviteTicketAction(
    kind: InviteTicketActionKind.review,
    label: 'Avaliar Rafa',
    revieweeUid: 'rafa',
  ),
  semanticLabel:
      'Abrir jogo com Rafa. Treino · Vôlei de praia, qui, 24 dez às 18:00, '
      'Areia Norte. Aguardando avaliação',
);

/// O grupo de Duda quando quem olha é a última vaga: aceitar fecha o jogo e
/// não sobra vaga para contar.
final lastSlotTicket = InviteTicketView(
  matchId: 'ultima',
  group: InviteHubGroup.received,
  statusLabel: 'Responda até 17:00',
  statusIcon: InviteTicketStatusIcon.clock,
  tone: InviteTicketTone.urgent,
  urgency: 'restam 2h20',
  dayLabel: 'Hoje',
  timeLabel: '18:00',
  dateLabel: 'sáb, 26 dez',
  weekdayShort: 'sáb',
  dayNumber: '26',
  monthShort: 'dez',
  placeLabel: 'Areia Norte',
  faces: const [_duda],
  title: 'Duda',
  rankHolderUid: 'duda',
  subtitle: 'Amistoso · Beach tennis',
  slotFaces: [face('Léo', InviteFaceState.accepted), viewerFace],
  slotsHeadline: 'Falta 1 vaga',
  slotsDetail: '1/2 confirmados · Léo vai jogar',
  canRespond: true,
  accepted: InviteTicketAccepted(
    statusLabel: 'Confirmado',
    title: 'Deu match!',
    body: 'Jogo confirmado',
    landsIn: InviteHubGroup.games,
    slotFaces: [face('Léo', InviteFaceState.accepted), viewerAcceptedFace],
    slotsDetail: 'Você e Léo vão jogar',
  ),
  semanticLabel: 'Abrir convite, Duda.',
);

InviteTicketView _history({
  required String id,
  required String statusLabel,
  required InviteTicketStatusIcon icon,
  required InviteTicketTone tone,
  required String weekday,
  required String day,
  required String time,
  required String title,
  required String subtitle,
  required String place,
}) =>
    InviteTicketView(
      matchId: id,
      group: InviteHubGroup.history,
      statusLabel: statusLabel,
      statusIcon: icon,
      tone: tone,
      dayLabel: '$day dez',
      timeLabel: time,
      dateLabel: '$weekday, $day dez',
      weekdayShort: weekday,
      dayNumber: day,
      monthShort: 'dez',
      placeLabel: place,
      faces: const [],
      title: title,
      subtitle: subtitle,
      semanticLabel:
          'Abrir jogo com $title. $subtitle, $weekday, $day dez às $time, '
          '$place. $statusLabel',
    );

final historyTickets = [
  _history(
    id: 'h-bia',
    statusLabel: 'Concluído',
    icon: InviteTicketStatusIcon.checkCircle,
    tone: InviteTicketTone.confirmed,
    weekday: 'sáb',
    day: '19',
    time: '17:00',
    title: 'Bia',
    subtitle: 'Amistoso · Beach tennis',
    place: 'Arena Beira Lago',
  ),
  _history(
    id: 'h-caio-leo',
    statusLabel: 'Cancelado',
    icon: InviteTicketStatusIcon.declined,
    tone: InviteTicketTone.declined,
    weekday: 'ter',
    day: '15',
    time: '19:00',
    title: 'Caio e Léo',
    subtitle: 'Treino · Futevôlei',
    place: 'Praia do Lago',
  ),
  _history(
    id: 'h-nanda',
    statusLabel: 'Não fechou',
    icon: InviteTicketStatusIcon.clock,
    tone: InviteTicketTone.muted,
    weekday: 'dom',
    day: '13',
    time: '09:00',
    title: 'Nanda',
    subtitle: 'Formar dupla · Padel',
    place: 'Local a combinar',
  ),
];

/// Tudo no limite ao mesmo tempo: nome, local, recado e vagas longos.
final crowdedTicket = InviteTicketView(
  matchId: 'cheio',
  group: InviteHubGroup.received,
  statusLabel: 'Responda até amanhã, 07:00',
  statusIcon: InviteTicketStatusIcon.clock,
  tone: InviteTicketTone.urgent,
  urgency: 'restam 5h45',
  dayLabel: 'Segunda',
  timeLabel: '20:30',
  dateLabel: 'seg, 28 dez',
  weekdayShort: 'seg',
  dayNumber: '28',
  monthShort: 'dez',
  placeLabel: 'Centro Esportivo Municipal Professora Maria Aparecida',
  faces: [face('Maximiliano')],
  title: 'Maximiliano Albuquerque Vasconcelos de Oliveira',
  rankHolderUid: 'maximiliano',
  subtitle: 'Formar dupla · Vôlei de praia',
  compatibility: 100,
  message: '“${'Vamos jogar sem falta neste horário. ' * 4}”',
  slotFaces: [
    for (final name in ['Ana', 'Bruno', 'Cris', 'Davi', 'Elisa', 'Fábio'])
      face(name, InviteFaceState.accepted),
    viewerFace,
    for (final name in ['Gil', 'Helena', 'Igor'])
      face(name, InviteFaceState.waiting),
  ],
  slotsHeadline: 'Faltam 10 vagas',
  slotsDetail: '6/10 confirmados · Você, Ana, Bruno e mais 4 vão jogar',
  alternative: InviteTicketAlternative(
    time: DateTime(2026, 12, 29, 10),
    title: 'Também pode amanhã 10:00',
    subtitle: 'Horário que Maximiliano ofereceu',
    buttonLabel: 'Sugerir 10:00',
  ),
  canRespond: true,
  accepted: const InviteTicketAccepted(
    statusLabel: 'Presença confirmada',
    title: 'Presença confirmada!',
    body: 'Faltam 10 vagas para fechar o jogo.',
    landsIn: InviteHubGroup.sent,
  ),
  semanticLabel: 'Abrir convite, Maximiliano.',
);

/// Pilha grande de quem organiza, com nota longa e botão.
final crowdedOrganizerTicket = InviteTicketView(
  matchId: 'pilha',
  group: InviteHubGroup.sent,
  statusLabel: 'Aguardando Maximiliano e Bartolomeu',
  statusIcon: InviteTicketStatusIcon.hourglass,
  tone: InviteTicketTone.waiting,
  sideNote: '1/10 confirmados',
  dayLabel: 'Amanhã',
  timeLabel: '20:30',
  dateLabel: 'dom, 27 dez',
  weekdayShort: 'dom',
  dayNumber: '27',
  monthShort: 'dez',
  placeLabel: 'Centro Esportivo Municipal Professora Maria Aparecida',
  faces: [
    for (final name in ['Maximiliano', 'Bartolomeu', 'Cris', 'Davi', 'Elisa'])
      face(name, InviteFaceState.waiting),
  ],
  title: 'Maximiliano, Bartolomeu e mais 3',
  subtitle: 'Formar dupla · Vôlei de praia Quarteto Misto',
  noteStrong: 'Faltam 10 vagas.',
  noteRest: 'Maximiliano, Bartolomeu e Cristiana ainda não responderam.',
  action: const InviteTicketAction(
    kind: InviteTicketActionKind.review,
    label: 'Avaliar Maximiliano Bartolomeu de Vasconcelos',
  ),
  semanticLabel: 'Abrir convite, Maximiliano, Bartolomeu e mais 3.',
);
