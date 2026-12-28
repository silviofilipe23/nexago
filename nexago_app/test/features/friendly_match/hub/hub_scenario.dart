import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';

/// Cenário do desenho "Bilhete", o mesmo das pranchas aprovadas: quem olha é
/// [viewerUid], num sábado, 26 de dezembro de 2026, às 14h40 (hora local).
///
/// Horários em hora local de propósito: os rótulos ("Hoje", "18:00") não
/// podem depender do fuso de quem roda o teste.
const viewerUid = 'eu';
const viewerName = 'Teo';

final scenarioNow = DateTime(2026, 12, 26, 14, 40);

DateTime _at(int day, int hour, [int minute = 0]) =>
    DateTime(2026, 12, day, hour, minute);

FriendlyMatchSlot _slot(
  int index,
  String uid,
  String name,
  FriendlySlotStatus status, {
  DateTime? expiresAt,
  int? score,
}) =>
    FriendlyMatchSlot(
      index: index,
      uid: uid,
      name: name,
      status: status,
      expiresAt: expiresAt,
      scoreAtSend: score,
    );

List<String> _pending(List<FriendlyMatchSlot> slots) => [
      for (final slot in slots)
        if (slot.status.isPending) slot.uid,
    ];

List<String> _accepted(String organizer, List<FriendlyMatchSlot> slots) => [
      organizer,
      for (final slot in slots)
        if (slot.status == FriendlySlotStatus.accepted) slot.uid,
    ];

// ── Recebidos ───────────────────────────────────────────────────────────

/// Duda chama para um amistoso em grupo hoje às 18:00. Léo já aceitou, a
/// vaga de quem olha vence às 17:00 (restam 2h20) e Nanda não respondeu.
final dudaInvite = () {
  final slots = [
    _slot(0, 'leo', 'Léo', FriendlySlotStatus.accepted),
    _slot(
      1,
      viewerUid,
      viewerName,
      FriendlySlotStatus.invited,
      expiresAt: _at(26, 17),
      score: 94,
    ),
    _slot(2, 'nanda', 'Nanda', FriendlySlotStatus.invited),
  ];
  return FriendlyMatch(
    id: 'duda',
    organizerUid: 'duda',
    organizerName: 'Duda',
    slotsTotal: 3,
    slots: slots,
    participantUids: _accepted('duda', slots),
    pendingSlotUids: _pending(slots),
    sport: 'BEACH_TENNIS',
    objective: FriendlyMatchObjective.friendly,
    status: FriendlyMatchStatus.filling,
    scheduledAt: _at(26, 18),
    location: const FriendlyMatchLocation(
      arenaId: 'areia-norte',
      arenaName: 'Areia Norte',
    ),
    message: 'Falta gente pra fechar a quadra. Bora?',
    createdAt: _at(26, 10),
  );
}();

/// Caio procura dupla: 1:1 amanhã às 08:00, com 10:00 de alternativa. O
/// prazo vence amanhã às 07:00, sem pressa.
final caioInvite = () {
  final slots = [
    _slot(
      0,
      viewerUid,
      viewerName,
      FriendlySlotStatus.invited,
      expiresAt: _at(27, 7),
      score: 88,
    ),
  ];
  return FriendlyMatch(
    id: 'caio',
    organizerUid: 'caio',
    organizerName: 'Caio',
    slots: slots,
    participantUids: _accepted('caio', slots),
    pendingSlotUids: _pending(slots),
    sport: 'VOLEI_PRAIA',
    objective: FriendlyMatchObjective.partner,
    status: FriendlyMatchStatus.filling,
    scheduledAt: _at(27, 8),
    alternativeTimes: [_at(27, 10)],
    location: const FriendlyMatchLocation(
      arenaId: 'beira-lago',
      arenaName: 'Arena Beira Lago',
    ),
    message: 'Procuro dupla pro Circuito Cerrado. Topa um treino pra testar?',
    createdAt: _at(26, 9),
  );
}();

// ── Enviados ────────────────────────────────────────────────────────────

/// Treino que quem olha organiza: Nanda aceitou, Rafa não respondeu e Bia
/// recusou. Há uma vaga a repor.
final openSlotMatch = () {
  final slots = [
    _slot(0, 'nanda', 'Nanda', FriendlySlotStatus.accepted),
    _slot(1, 'rafa', 'Rafa', FriendlySlotStatus.invited),
    _slot(2, 'bia', 'Bia', FriendlySlotStatus.declined),
  ];
  return FriendlyMatch(
    id: 'vaga',
    organizerUid: viewerUid,
    organizerName: viewerName,
    slotsTotal: 3,
    slots: slots,
    participantUids: _accepted(viewerUid, slots),
    pendingSlotUids: _pending(slots),
    sport: 'FUTEVOLEI',
    objective: FriendlyMatchObjective.training,
    status: FriendlyMatchStatus.filling,
    scheduledAt: _at(29, 19, 30),
    location: const FriendlyMatchLocation(
      arenaId: 'cerrado',
      arenaName: 'Arena Cerrado',
    ),
    createdAt: _at(25, 20),
  );
}();

/// Convite 1:1 para Léo, sem local definido, aguardando resposta.
final leoInvite = () {
  final slots = [
    _slot(0, 'leo', 'Léo', FriendlySlotStatus.invited, score: 91),
  ];
  return FriendlyMatch(
    id: 'leo',
    organizerUid: viewerUid,
    organizerName: viewerName,
    slots: slots,
    participantUids: _accepted(viewerUid, slots),
    pendingSlotUids: _pending(slots),
    sport: 'BEACH_TENNIS',
    objective: FriendlyMatchObjective.friendly,
    status: FriendlyMatchStatus.filling,
    scheduledAt: _at(30, 7),
    location: const FriendlyMatchLocation(),
    createdAt: _at(25, 18),
  );
}();

// ── Jogos ───────────────────────────────────────────────────────────────

/// Jogo confirmado hoje às 16:00, com a janela de check-in aberta e Nanda
/// já na arena.
final checkInGame = () {
  final slots = [
    _slot(0, viewerUid, viewerName, FriendlySlotStatus.accepted),
    _slot(1, 'leo', 'Léo', FriendlySlotStatus.accepted),
    _slot(2, 'duda', 'Duda', FriendlySlotStatus.accepted),
  ];
  return FriendlyMatch(
    id: 'check',
    organizerUid: 'nanda',
    organizerName: 'Nanda',
    slotsTotal: 3,
    slots: slots,
    participantUids: _accepted('nanda', slots),
    sport: 'BEACH_TENNIS',
    objective: FriendlyMatchObjective.friendly,
    status: FriendlyMatchStatus.confirmed,
    scheduledAt: _at(26, 16),
    confirmedTime: _at(26, 16),
    location: const FriendlyMatchLocation(
      arenaId: 'beira-lago',
      arenaName: 'Arena Beira Lago',
    ),
    checkInOpenAt: _at(26, 14),
    checkInCloseAt: _at(27, 16),
    checkIns: {'nanda': _at(26, 14, 30)},
    createdAt: _at(22, 12),
  );
}();

/// Treino de quinta com Rafa, já jogado: falta avaliar.
final reviewGame = () {
  final slots = [
    _slot(0, viewerUid, viewerName, FriendlySlotStatus.accepted),
  ];
  return FriendlyMatch(
    id: 'rafa',
    organizerUid: 'rafa',
    organizerName: 'Rafa',
    slots: slots,
    participantUids: _accepted('rafa', slots),
    sport: 'VOLEI_PRAIA',
    objective: FriendlyMatchObjective.training,
    status: FriendlyMatchStatus.completed,
    scheduledAt: _at(24, 18),
    confirmedTime: _at(24, 18),
    location: const FriendlyMatchLocation(
      arenaId: 'areia-norte',
      arenaName: 'Areia Norte',
    ),
    checkInOpenAt: _at(24, 17, 30),
    checkInCloseAt: _at(25, 18),
    checkIns: {'rafa': _at(24, 17, 50), viewerUid: _at(24, 17, 55)},
    completedAt: _at(24, 20),
    createdAt: _at(21, 9),
  );
}();

// ── Histórico ───────────────────────────────────────────────────────────

FriendlyMatch _past(
  String id, {
  required String organizerUid,
  required String organizerName,
  required List<FriendlyMatchSlot> slots,
  required String sport,
  required FriendlyMatchObjective objective,
  required FriendlyMatchStatus status,
  required DateTime scheduledAt,
  required FriendlyMatchLocation location,
}) =>
    FriendlyMatch(
      id: id,
      organizerUid: organizerUid,
      organizerName: organizerName,
      slotsTotal: slots.length,
      slots: slots,
      participantUids: _accepted(organizerUid, slots),
      sport: sport,
      objective: objective,
      status: status,
      scheduledAt: scheduledAt,
      location: location,
      createdAt: scheduledAt.subtract(const Duration(days: 3)),
    );

final historyDone = _past(
  'h-bia',
  organizerUid: 'bia',
  organizerName: 'Bia',
  slots: [_slot(0, viewerUid, viewerName, FriendlySlotStatus.accepted)],
  sport: 'BEACH_TENNIS',
  objective: FriendlyMatchObjective.friendly,
  status: FriendlyMatchStatus.reviewed,
  scheduledAt: _at(19, 17),
  location: const FriendlyMatchLocation(
    arenaId: 'beira-lago',
    arenaName: 'Arena Beira Lago',
  ),
);

final historyCancelled = _past(
  'h-caio-leo',
  organizerUid: viewerUid,
  organizerName: viewerName,
  slots: [
    _slot(0, 'caio', 'Caio', FriendlySlotStatus.accepted),
    _slot(1, 'leo', 'Léo', FriendlySlotStatus.accepted),
  ],
  sport: 'FUTEVOLEI',
  objective: FriendlyMatchObjective.training,
  status: FriendlyMatchStatus.cancelled,
  scheduledAt: _at(15, 19),
  location: const FriendlyMatchLocation(freeText: 'Praia do Lago'),
);

final historyUnfilled = _past(
  'h-nanda',
  organizerUid: 'nanda',
  organizerName: 'Nanda',
  slots: [_slot(0, viewerUid, viewerName, FriendlySlotStatus.invited)],
  sport: 'PADEL',
  objective: FriendlyMatchObjective.partner,
  status: FriendlyMatchStatus.unfilled,
  scheduledAt: _at(13, 9),
  location: const FriendlyMatchLocation(),
);

/// Os quatro grupos, na ordem em que a tela mostra.
final scenarioReceived = [dudaInvite, caioInvite];
final scenarioSent = [openSlotMatch, leoInvite];
final scenarioGames = [checkInGame, reviewGame];
final scenarioHistory = [historyDone, historyCancelled, historyUnfilled];
