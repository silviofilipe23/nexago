import 'athlete_match_history_models.dart';

class AthleteTournamentPartner {
  const AthleteTournamentPartner({
    required this.initials,
    required this.avatarColor,
    required this.name,
    required this.monthsTogetherLabel,
  });

  final String initials;
  final int avatarColor;
  final String name;
  final String monthsTogetherLabel;
}

/// O card que ocupa o lugar da dupla quando ela não existe: no Rei/Rainha da
/// Praia o atleta joga com um parceiro diferente a cada rodada.
class AthleteTournamentFormatInfo {
  const AthleteTournamentFormatInfo({required this.name, required this.note});

  /// "Rainha da Praia".
  final String name;
  final String note;
}

class AthleteTournamentCampaignMatch {
  const AthleteTournamentCampaignMatch({
    required this.id,
    this.matchId,
    required this.stageLabel,
    required this.playedAt,
    required this.opponentLabel,
    required this.scoreDisplay,
    required this.result,
    this.partnerLabel,
    this.isFinal = false,
  });

  final String id;
  final String? matchId;
  final String stageLabel;
  final DateTime playedAt;
  final String opponentLabel;
  final String scoreDisplay;
  final AthleteMatchResult result;

  /// Rei/Rainha da Praia: "com Ana", quem jogou ao lado neste jogo.
  final String? partnerLabel;
  final bool isFinal;

  bool get isWin => result == AthleteMatchResult.win;
}

class AthleteTournamentDetail {
  const AthleteTournamentDetail({
    required this.tournamentId,
    required this.name,
    required this.championBadgeLabel,
    required this.metaLabel,
    required this.gamesCount,
    required this.wins,
    required this.losses,
    required this.xpEarned,
    required this.venueName,
    required this.venueCity,
    required this.partner,
    required this.campaignTag,
    required this.matches,
    this.formatInfo,
  });

  final String tournamentId;
  final String name;
  final String championBadgeLabel;
  final String metaLabel;
  final int gamesCount;
  final int wins;
  final int losses;

  /// `null` quando nada do que foi jogado dá XP.
  final int? xpEarned;
  final String venueName;
  final String venueCity;
  final AthleteTournamentPartner partner;

  /// Preenchido, é ele que aparece no lugar de [partner].
  final AthleteTournamentFormatInfo? formatInfo;
  final String campaignTag;
  final List<AthleteTournamentCampaignMatch> matches;

  bool get isUndefeated => losses == 0 && wins > 0;
}
