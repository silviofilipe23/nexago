import '../tournament_match.dart';

/// As partidas da categoria sob uma chave só.
///
/// A mesma categoria pode ter o grupo gravado com o nome (legado) e o
/// mata-mata com o id. O story da campanha filtra de novo por `categoryId`:
/// sem isto, metade da campanha some.
List<TournamentMatch> matchesUnderCategoryKey(
  List<TournamentMatch> categoryMatches,
  String categoryId,
) => [
  for (final match in categoryMatches)
    match.categoryId == categoryId ? match : _withCategory(match, categoryId),
];

TournamentMatch _withCategory(TournamentMatch match, String categoryId) =>
    TournamentMatch(
      id: match.id,
      tournamentId: match.tournamentId,
      categoryId: categoryId,
      round: match.round,
      matchType: match.matchType,
      poolId: match.poolId,
      teamAId: match.teamAId,
      teamBId: match.teamBId,
      status: match.status,
      resultA: match.resultA,
      resultB: match.resultB,
      isGroupMatch: match.isGroupMatch,
      matchNumber: match.matchNumber,
      sets: match.sets,
      lastActions: match.lastActions,
      currentSetIndex: match.currentSetIndex,
      winnerId: match.winnerId,
      scheduleTime: match.scheduleTime,
      matchStartedAt: match.matchStartedAt,
      matchEndedAt: match.matchEndedAt,
      teamADescription: match.teamADescription,
      teamBDescription: match.teamBDescription,
      courtName: match.courtName,
      description: match.description,
      courtId: match.courtId,
      scheduleEndTime: match.scheduleEndTime,
      dayKey: match.dayKey,
      queueOrder: match.queueOrder,
      queueStatus: match.queueStatus,
      checkInTeamAStatus: match.checkInTeamAStatus,
      checkInTeamBStatus: match.checkInTeamBStatus,
      servingTeamId: match.servingTeamId,
      servingPlayerSlot: match.servingPlayerSlot,
      servingPlayers: match.servingPlayers,
      medicalTimeout: match.medicalTimeout,
      medicalTimeoutPlayers: match.medicalTimeoutPlayers,
      sanctions: match.sanctions,
      kitColorA: match.kitColorA,
      kitColorB: match.kitColorB,
      liveElapsedSec: match.liveElapsedSec,
      pointEventSeq: match.pointEventSeq,
      reportStatus: match.reportStatus,
      reportedByUid: match.reportedByUid,
      teamAConfirmed: match.teamAConfirmed,
      teamBConfirmed: match.teamBConfirmed,
      bestOf: match.bestOf,
      winnerAdvanceMatchNumber: match.winnerAdvanceMatchNumber,
      winnerAdvanceSlot: match.winnerAdvanceSlot,
      loserAdvanceMatchNumber: match.loserAdvanceMatchNumber,
      loserAdvanceSlot: match.loserAdvanceSlot,
      liveScore: match.liveScore,
      scoringProfile: match.scoringProfile,
      currentGame: match.currentGame,
      kocStandingTeamIds: match.kocStandingTeamIds,
      kocTeamIds: match.kocTeamIds,
      kocDurationSec: match.kocDurationSec,
      kocQualifierSlots: match.kocQualifierSlots,
      kob: match.kob,
    );
