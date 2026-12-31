import 'package:flutter/foundation.dart';

import '../tournament_uniform_selection.dart';

/// Quantas pessoas cabem numa inscrição: muda as palavras e o desenho.
enum CredentialKind {
  individual,
  duo,
  team;

  static CredentialKind of(int size) => switch (size) {
    1 => CredentialKind.individual,
    2 => CredentialKind.duo,
    _ => CredentialKind.team,
  };
}

/// Alguém desta inscrição.
@immutable
class CredentialPerson {
  const CredentialPerson({
    required this.uid,
    required this.name,
    required this.initials,
    this.photoUrl,
    this.isMe = false,
    this.hasPaid = false,
    this.uniform = const TournamentUniformSelection(),
    this.hasUniform = false,
  });

  final String uid;

  /// Vazio enquanto o perfil não chega, ou se ele não tiver nome.
  final String name;
  final String initials;
  final String? photoUrl;
  final bool isMe;
  final bool hasPaid;
  final TournamentUniformSelection uniform;

  /// O uniforme está completo para as regras da categoria.
  final bool hasUniform;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  /// O nome curto, com um substituto para quem ainda não tem nome na tela.
  String get label => firstName.isNotEmpty
      ? firstName
      : isMe
      ? 'Você'
      : 'Atleta';
}

/// O que a categoria pede no uniforme.
@immutable
class CredentialUniformRules {
  const CredentialUniformRules({
    required this.hasShorts,
    required this.hasNumber,
    required this.hasName,
    required this.shirtSizes,
    required this.shortsSizes,
  });

  final bool hasShorts;
  final bool hasNumber;
  final bool hasName;
  final List<String> shirtSizes;
  final List<String> shortsSizes;
}

/// O jogo que vem agora, já no horário do evento.
@immutable
class CredentialMatch {
  const CredentialMatch({
    required this.id,
    required this.at,
    required this.court,
    required this.phase,
    required this.opponents,
    this.isFirst = true,
    this.isLive = false,
    this.isCalled = false,
  });

  final String id;
  final DateTime? at;
  final String? court;
  final String? phase;

  /// Vazio enquanto o outro lado não está definido.
  final List<CredentialPerson> opponents;

  /// Ninguém daqui jogou ainda nesta categoria.
  final bool isFirst;
  final bool isLive;
  final bool isCalled;
}

/// Pedido de cancelamento feito ao organizador.
@immutable
class CredentialRequest {
  const CredentialRequest({required this.isPending, this.answer = ''});

  final bool isPending;
  final String answer;
}

/// Troca de atleta que espera resposta.
@immutable
class CredentialSwap {
  const CredentialSwap({
    required this.inviteId,
    required this.inName,
    this.outName = '',
  });

  final String inviteId;
  final String inName;

  /// Quem sai; vazio se o perfil não chegou.
  final String outName;
}

/// Troca que já aconteceu.
@immutable
class CredentialPastSwap {
  const CredentialPastSwap({
    required this.inName,
    required this.outName,
    this.at,
  });

  final String inName;
  final String outName;
  final DateTime? at;
}

/// Convite para o lugar aberto, ainda sem resposta.
@immutable
class CredentialInvite {
  const CredentialInvite({required this.id, required this.name});

  final String id;
  final String name;
}

/// Tudo o que a tela sabe de uma inscrição. Nada aqui é inventado: o que não
/// se sabe é nulo ou vazio, e o texto muda.
@immutable
class RegistrationCredential {
  const RegistrationCredential({
    required this.registrationId,
    required this.tournamentId,
    required this.tournamentName,
    required this.categoryId,
    required this.categoryName,
    required this.size,
    required this.entryFee,
    required this.people,
    this.dateLabel = '',
    this.start,
    this.end,
    this.venue = '',
    this.city = '',
    this.teamName = '',
    this.isPaid = false,
    this.isPartnerPending = false,
    this.isWaitlist = false,
    this.isTournamentCancelled = false,
    this.isTournamentOver = false,
    this.hasLeft = false,
    this.isBracketPublished = false,
    this.awaitsOrganizerCheck = false,
    this.holdExpiresAt,
    this.canExpire = false,
    this.request,
    this.swap,
    this.canSwap = false,
    this.canCancel = true,
    this.canLeaveTeam = false,
    this.history = const [],
    this.invite,
    this.uniformRules,
    this.match,
  });

  final String registrationId;
  final String tournamentId;
  final String tournamentName;
  final String categoryId;
  final String categoryName;

  /// Quantas pessoas a categoria pede.
  final int size;

  /// O valor da inscrição inteira, em reais.
  final double entryFee;

  /// Quem já está na inscrição.
  final List<CredentialPerson> people;

  final String dateLabel;

  /// Dias do torneio, no horário do evento.
  final DateTime? start;
  final DateTime? end;
  final String venue;
  final String city;
  final String teamName;

  final bool isPaid;
  final bool isPartnerPending;
  final bool isWaitlist;
  final bool isTournamentCancelled;

  /// Encerrado pelo organizador.
  final bool isTournamentOver;

  /// Cancelada aqui, nesta tela.
  final bool hasLeft;
  final bool isBracketPublished;

  /// Pagamento direto: declarado, mas o organizador ainda vai conferir.
  final bool awaitsOrganizerCheck;

  /// Até quando a vaga espera o pagamento; nulo quando não há contagem.
  final DateTime? holdExpiresAt;

  /// A vaga ainda pode vencer, mesmo sem contagem na tela: com convite no ar,
  /// o prazo segue o convite. Declarar a própria parte não garante a vaga.
  final bool canExpire;
  final CredentialRequest? request;
  final CredentialSwap? swap;
  final bool canSwap;
  final bool canCancel;
  final bool canLeaveTeam;
  final List<CredentialPastSwap> history;
  final CredentialInvite? invite;

  /// Nulo quando a categoria não tem uniforme.
  final CredentialUniformRules? uniformRules;
  final CredentialMatch? match;

  /// A mesma inscrição, depois de cancelada nesta tela.
  RegistrationCredential asLeft() => RegistrationCredential(
    registrationId: registrationId,
    tournamentId: tournamentId,
    tournamentName: tournamentName,
    categoryId: categoryId,
    categoryName: categoryName,
    size: size,
    entryFee: entryFee,
    people: people,
    dateLabel: dateLabel,
    start: start,
    end: end,
    venue: venue,
    city: city,
    teamName: teamName,
    isWaitlist: isWaitlist,
    isPartnerPending: isPartnerPending,
    hasLeft: true,
    canCancel: false,
    history: history,
  );

  CredentialKind get kind => CredentialKind.of(size);

  CredentialPerson? get me {
    for (final person in people) {
      if (person.isMe) return person;
    }
    return null;
  }

  List<CredentialPerson> get others => [
    for (final person in people)
      if (!person.isMe) person,
  ];

  /// Quem está com o aparelho vem primeiro.
  List<CredentialPerson> get ordered => [?me, ...others];

  List<CredentialPerson> get unpaidOthers => [
    for (final person in others)
      if (!person.hasPaid) person,
  ];

  int get openSeats => (size - people.length).clamp(0, size);

  /// A parte de cada um.
  double get share => entryFee / size;

  int get paidCount => people.where((p) => p.hasPaid).length;

  /// Alguém pagou, ou confirmou numa categoria grátis.
  bool get hasAnyPayment => isPaid || paidCount > 0;

  bool get isFree => entryFee <= 0;

  /// Houve dinheiro de verdade.
  bool get hasMoney => hasAnyPayment && !isFree;

  double get paidAmount => isPaid ? entryFee : share * paidCount;
}
