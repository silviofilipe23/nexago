import 'dart:math' as math;

import 'arena_club_session.dart';

/// Tabuleiro de vagas da sessão do clubinho: o que cada vaga mostra e qual
/// ação a tela oferece.

/// A ação da sessão para o atleta, na ordem em que as regras valem.
enum ClubSessionAction {
  /// Cancelada ou fora de "agendada".
  closed,

  /// Vaga confirmada.
  inList,

  /// PIX pendente segurando a vaga.
  pay,

  full,
  join,
}

ClubSessionAction clubSessionActionFor(
  ArenaClubSession session,
  ClubParticipant? me,
) {
  if (session.isCanceled || !session.isScheduled) {
    return ClubSessionAction.closed;
  }
  if (me?.isConfirmed ?? false) return ClubSessionAction.inList;
  if (me?.isPendingPayment ?? false) return ClubSessionAction.pay;
  return session.isFull ? ClubSessionAction.full : ClubSessionAction.join;
}

enum ClubSlotKind {
  confirmed,

  /// Vaga segura por um PIX que ainda não caiu.
  pending,

  /// Ocupada segundo a sessão, mas a lista de nomes ainda não trouxe quem é.
  taken,
  free,

  /// Vaga vazia de sessão encerrada: não dá para entrar.
  closed,
}

/// Uma vaga do tabuleiro. [number] é só a ordem na tela: ninguém escolhe vaga.
class ClubSlot {
  const ClubSlot({
    required this.number,
    required this.kind,
    this.participant,
    this.isMine = false,
    this.isNext = false,
  });

  final int number;
  final ClubSlotKind kind;

  /// Quem está na vaga. Nulo na pendente de outra pessoa, que é anônima.
  final ClubParticipant? participant;
  final bool isMine;

  /// A próxima livre, oferecida como "Sua vaga".
  final bool isNext;

  bool get isMineConfirmed => isMine && kind == ClubSlotKind.confirmed;

  /// O que vai embaixo da vaga.
  String get label => switch (kind) {
        ClubSlotKind.confirmed =>
          isMine ? 'Você' : participant?.athleteName ?? '',
        ClubSlotKind.pending => 'Aguardando PIX',
        ClubSlotKind.taken => 'Ocupada',
        ClubSlotKind.free => isNext ? 'Sua vaga' : 'Livre',
        ClubSlotKind.closed => '',
      };

  /// Título e linha do balão que abre no toque.
  ({String title, String detail}) get summary => switch (kind) {
        ClubSlotKind.confirmed => (
            title: isMine
                ? '${participant?.athleteName ?? ''} (você)'
                : participant?.athleteName ?? '',
            detail: 'Vaga $number · Confirmado',
          ),
        ClubSlotKind.pending => (
            title: 'Vaga reservada',
            detail: 'Vaga $number · Aguardando PIX',
          ),
        ClubSlotKind.taken => (
            title: 'Vaga ocupada',
            detail: 'Vaga $number',
          ),
        ClubSlotKind.free ||
        ClubSlotKind.closed =>
          (title: 'Vaga livre', detail: 'Vaga $number'),
      };

  /// O que o leitor de tela diz. [canJoin] é falso para quem já está na lista.
  String spokenLabel({required bool canJoin}) {
    final state = switch (kind) {
      ClubSlotKind.confirmed => isMine
          ? '${participant?.athleteName ?? ''}, você, confirmado'
          : '${participant?.athleteName ?? ''}, confirmado',
      ClubSlotKind.pending => isMine
          ? 'sua vaga, aguardando PIX, continuar pagamento'
          : 'aguardando PIX',
      ClubSlotKind.taken => 'ocupada',
      ClubSlotKind.free => canJoin ? 'livre, entrar na lista' : 'livre',
      ClubSlotKind.closed => 'vazia, sessão encerrada',
    };
    return 'Vaga $number, $state';
  }
}

/// As vagas na ordem da tela: quem está na lista ou segurando vaga com PIX, na
/// ordem em que [participants] vem, e depois as livres. Assim o PIX que cai
/// confirma a pessoa na mesma vaga.
///
/// A sessão e a lista de nomes chegam por streams diferentes. Com
/// [participants] nulo (carregando), as vagas ocupadas saem sem nome; se a
/// lista trouxer mais gente que a capacidade, todos aparecem e não sobra livre.
/// [canJoin] marca a primeira livre como "Sua vaga".
List<ClubSlot> buildClubSlots({
  required ArenaClubSession session,
  required List<ClubParticipant>? participants,
  required String? myId,
  required bool canJoin,
}) {
  // Na cancelada ninguém mais segura vaga: só sobram as vazias.
  final holds = !session.isCanceled;
  final seated = [
    for (final p in participants ?? const <ClubParticipant>[])
      if (p.isConfirmed || (holds && p.isPendingPayment)) p,
  ];
  final confirmed = seated.where((p) => p.isConfirmed).length;
  final pending = seated.length - confirmed;
  final takenCount =
      holds ? math.max(0, session.confirmedCount - confirmed) : 0;
  final unlistedPending =
      holds ? math.max(0, session.pendingCount - pending) : 0;
  final rest = math.max(
    0,
    session.capacity - seated.length - takenCount - unlistedPending,
  );
  final freeCount = session.isScheduled ? math.min(rest, session.spotsLeft) : 0;
  final closedCount = session.isScheduled ? 0 : rest;

  var number = 0;
  ClubSlot seat(ClubParticipant p) {
    final isMine = p.athleteId == myId;
    return ClubSlot(
      number: ++number,
      kind: p.isConfirmed ? ClubSlotKind.confirmed : ClubSlotKind.pending,
      participant: p.isConfirmed || isMine ? p : null,
      isMine: isMine,
    );
  }

  return [
    for (final p in seated) seat(p),
    for (var i = 0; i < takenCount; i++)
      ClubSlot(number: ++number, kind: ClubSlotKind.taken),
    for (var i = 0; i < unlistedPending; i++)
      ClubSlot(number: ++number, kind: ClubSlotKind.pending),
    for (var i = 0; i < freeCount; i++)
      ClubSlot(
        number: ++number,
        kind: ClubSlotKind.free,
        isNext: canJoin && i == 0,
      ),
    for (var i = 0; i < closedCount; i++)
      ClubSlot(number: ++number, kind: ClubSlotKind.closed),
  ];
}

/// Confirmados que a contagem mostra. Enquanto a lista de nomes carrega, vale
/// o número da sessão, para a tela não abrir em zero.
int clubConfirmedCount(
  ArenaClubSession session,
  List<ClubParticipant>? participants,
) =>
    participants?.where((p) => p.isConfirmed).length ?? session.confirmedCount;

/// Tom da ficha sem foto, de 0 a [tones] − 1. Conta própria (FNV-1a) porque o
/// `hashCode` não promete o mesmo valor entre aberturas do app.
int clubToneIndex(String seed, int tones) {
  var hash = 0x811c9dc5;
  for (final unit in seed.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  // Os bits baixos do FNV variam pouco em textos curtos: mistura os altos.
  return (hash ^ (hash >> 16)) % tones;
}
