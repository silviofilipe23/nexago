/// Hub de convites no desenho "Bilhete": tudo que a tela mostra, já em texto.
///
/// O construtor ([buildInviteTicket]) lê o jogo e devolve um
/// [InviteTicketView]; os widgets só desenham. Widget nenhum faz conta de
/// vaga, escolhe palavra ou decide ação.
library;

/// Os quatro grupos do hub, na ordem do controle segmentado.
enum InviteHubGroup {
  received('Recebidos'),
  sent('Enviados'),
  games('Jogos'),
  history('Histórico');

  const InviteHubGroup(this.label);

  final String label;
}

/// Tom da linha de estado do canhoto (texto, ícone e luz do bilhete).
enum InviteTicketTone {
  /// Prazo curto para responder.
  urgent,

  /// Sem pressa: prazo folgado, avaliação enviada.
  neutral,

  /// Esperando outra pessoa.
  waiting,

  /// Alguém recusou ou a vaga venceu.
  declined,

  /// Confirmado, check-in aberto ou feito.
  confirmed,

  /// Falta avaliar.
  review,

  /// Estados terminais sem valor (não fechou, não realizado, expirado).
  muted,
}

/// Ícone da linha de estado. A forma diz o estado; a cor só reforça.
enum InviteTicketStatusIcon {
  clock,
  hourglass,
  declined,
  checkCircle,
  checkIn,
  star,
}

/// Selo sobre o rosto de uma pessoa.
enum InviteFaceState {
  /// Sem selo.
  none,

  /// Aceitou a vaga.
  accepted,

  /// Convidada, ainda não respondeu.
  waiting,

  /// A vaga de quem olha, ainda sem resposta.
  mine,

  /// Recusou ou deixou vencer: rosto apagado.
  declined,

  /// Já fez check-in.
  arrived,
}

class InviteFaceView {
  const InviteFaceView({
    required this.uid,
    required this.name,
    this.photoUrl,
    this.state = InviteFaceState.none,
    this.isViewer = false,
  });

  final String uid;

  /// Primeiro nome, para a inicial e para a leitura de tela.
  final String name;
  final String? photoUrl;
  final InviteFaceState state;

  /// O rosto de quem olha: o disco diz "Você" em vez da inicial.
  final bool isViewer;
}

enum InviteTicketActionKind { fillSlot, checkIn, review }

/// O botão único do bilhete (repor vaga, check-in, avaliar).
class InviteTicketAction {
  const InviteTicketAction({
    required this.kind,
    required this.label,
    this.slotIndex,
    this.revieweeUid,
  });

  final InviteTicketActionKind kind;

  /// "Repor vaga", "Fazer check-in", "Avaliar Rafa".
  final String label;

  /// Vaga a repor ([InviteTicketActionKind.fillSlot]).
  final int? slotIndex;

  /// Quem avaliar ([InviteTicketActionKind.review]).
  final String? revieweeUid;

  /// Laranja para o que destrava o jogo; avaliar é neutro.
  bool get isPrimary => kind != InviteTicketActionKind.review;
}

/// Horário alternativo que o organizador ofereceu (só no convite 1:1).
class InviteTicketAlternative {
  const InviteTicketAlternative({
    required this.time,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
  });

  /// Horário local, para abrir a folha de contraproposta nele.
  final DateTime time;

  /// "Também pode dom 10:00".
  final String title;

  /// "Horário que Caio ofereceu".
  final String subtitle;

  /// "Sugerir 10:00".
  final String buttonLabel;
}

/// O que o bilhete mostra no lugar dos botões depois de "Aceitar".
class InviteTicketAccepted {
  const InviteTicketAccepted({
    required this.statusLabel,
    required this.title,
    required this.body,
    required this.landsIn,
    this.slotFaces = const [],
    this.slotsHeadline,
    this.slotsDetail,
  });

  /// Linha de estado do canhoto: "Presença confirmada" ou "Confirmado".
  final String statusLabel;

  /// "Presença confirmada!" ou "Deu match!".
  final String title;

  /// "Falta 1 vaga para fechar o jogo." ou "Jogo confirmado".
  final String body;

  /// Para onde o bilhete vai depois: Enviados (ainda monta) ou Jogos.
  final InviteHubGroup landsIn;

  /// As vagas já contando o aceite de quem olha, para a linha das vagas não
  /// contradizer a confirmação: o selo de "Você" vira aceito, "Falta 1 vaga"
  /// (nulo se o jogo fechou) e "Você e Léo vão jogar". Vazio no 1:1.
  final List<InviteFaceView> slotFaces;
  final String? slotsHeadline;
  final String? slotsDetail;
}

class InviteTicketView {
  const InviteTicketView({
    required this.matchId,
    required this.group,
    required this.statusLabel,
    required this.statusIcon,
    required this.tone,
    this.urgency,
    this.sideNote,
    required this.dayLabel,
    required this.timeLabel,
    required this.dateLabel,
    required this.weekdayShort,
    required this.dayNumber,
    required this.monthShort,
    required this.placeLabel,
    this.placeUndefined = false,
    required this.faces,
    required this.title,
    this.rankHolderUid,
    required this.subtitle,
    this.compatibility,
    this.message,
    this.slotFaces = const [],
    this.slotsHeadline,
    this.slotsDetail,
    this.noteStrong,
    this.noteRest,
    this.alternative,
    this.canRespond = false,
    this.accepted,
    this.action,
    required this.semanticLabel,
  });

  final String matchId;
  final InviteHubGroup group;

  // ── Canhoto ───────────────────────────────────────────────────────────

  /// "Responda até 17:00", "Aguardando Nanda", "Check-in aberto".
  final String statusLabel;
  final InviteTicketStatusIcon statusIcon;
  final InviteTicketTone tone;

  /// Selo de prazo à direita do estado: "restam 2h20". Só com prazo curto.
  final String? urgency;

  /// Nota à direita do estado quando não há [urgency]: "2/3 confirmados",
  /// "em 1h20", "contraproposta".
  final String? sideNote;

  /// "Hoje", "Amanhã", "Terça", ou "12 jan" quando passa de uma semana.
  final String dayLabel;

  /// "18:00".
  final String timeLabel;

  /// "sáb, 26 dez".
  final String dateLabel;

  /// Canhoto do histórico: "sáb", "19", "dez".
  final String weekdayShort;
  final String dayNumber;
  final String monthShort;

  /// Nome da arena, texto livre ou "Local a combinar".
  final String placeLabel;

  /// Sem arena nem texto: o local aparece apagado.
  final bool placeUndefined;

  // ── Corpo ─────────────────────────────────────────────────────────────

  /// Rostos ao lado do título: um (quem chamou, ou a outra pessoa) ou a
  /// pilha do grupo, já com o selo de cada um.
  final List<InviteFaceView> faces;

  /// "Duda", "Nanda e Rafa", "Nanda, Rafa e Bia", "Nanda, Rafa e mais 2".
  final String title;

  /// De quem mostrar o elo ao lado do título. Nulo com mais de um rosto.
  final String? rankHolderUid;

  /// "Amistoso · Beach Tennis".
  final String subtitle;

  /// Compatibilidade calculada no envio, de 0 a 100.
  final int? compatibility;

  /// Recado de quem chamou, já entre aspas curvas. Só em Recebidos.
  final String? message;

  /// Vagas do grupo vistas por um convidado, na ordem do jogo. Vazio no 1:1
  /// e quando [faces] já é a pilha do grupo.
  final List<InviteFaceView> slotFaces;

  /// Ao lado de [slotFaces]: "Faltam 2 vagas".
  final String? slotsHeadline;

  /// Embaixo de [slotsHeadline]: "1/3 confirmados · Léo vai jogar".
  final String? slotsDetail;

  /// Linha de apoio: o trecho forte ("Faltam 2 vagas.") e o resto
  /// ("Rafa não respondeu."). O resto pode vir sozinho.
  final String? noteStrong;
  final String? noteRest;

  final InviteTicketAlternative? alternative;

  /// É a vez de quem olha responder: mostra Recusar e Aceitar convite, e o
  /// bilhete abre a bandeja no arrasto.
  final bool canRespond;

  /// Confirmação no lugar depois de aceitar. Presente sempre que
  /// [canRespond].
  final InviteTicketAccepted? accepted;

  final InviteTicketAction? action;

  /// Leitura do bilhete inteiro como um botão: "Abrir convite, Duda.
  /// Amistoso · Beach Tennis, sáb, 26 dez às 18:00, Areia Norte. Responda
  /// até 17:00".
  final String semanticLabel;

  /// Espera uma ação de quem olha.
  bool get isPending => canRespond || action != null;
}

/// Um item da fila "esperam você", do mais urgente ao menos.
class InviteHubPendingItem {
  const InviteHubPendingItem({required this.matchId, required this.group});

  final String matchId;
  final InviteHubGroup group;
}
