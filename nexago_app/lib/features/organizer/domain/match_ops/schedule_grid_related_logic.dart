import '../../../tournaments/domain/tournament_match.dart';
import '../../../tournaments/domain/tournament_match_status.dart';

/// Atleta do elenco de uma equipe: o uid casa a mesma pessoa em duas
/// categorias (ali as equipes são outras).
class ScheduleGridRosterMember {
  const ScheduleGridRosterMember({required this.uid, required this.name});

  final String uid;
  final String name;
}

/// Outra partida de quem joga a selecionada e quem as duas têm em comum.
class ScheduleGridRelatedMatch {
  const ScheduleGridRelatedMatch({
    required this.match,
    required this.sharedNames,
  });

  final TournamentMatch match;

  /// Atletas em comum quando o elenco é conhecido; senão, a equipe.
  final List<String> sharedNames;

  bool get scheduled => match.scheduleTime != null;
}

/// "Também jogam" da partida selecionada — `relatedMatches` do portal
/// (`agenda-filters.ts`): onde as mesmas pessoas já estão antes de escolher o
/// horário.
abstract final class ScheduleGridRelatedLogic {
  ScheduleGridRelatedLogic._();

  /// Quem joga a partida, por chave estável: `t:<equipe>` sempre e
  /// `u:<uid>` para cada atleta do elenco já conhecido. A equipe entra junto
  /// para casar com outra partida da mesma equipe cujo elenco não chegou.
  static Map<String, String> participants(
    TournamentMatch match, {
    required Map<String, List<ScheduleGridRosterMember>> rosterByTeamId,
    required String Function(TournamentMatch match, String teamId) teamLabel,
  }) {
    final out = <String, String>{};
    for (final teamId in match.scheduleTeamIds) {
      out['t:$teamId'] = teamLabel(match, teamId);
      for (final member in rosterByTeamId[teamId] ?? const []) {
        final uid = member.uid.trim();
        if (uid.isEmpty) continue;
        out['u:$uid'] = member.name.trim().isNotEmpty ? member.name : uid;
      }
    }
    return out;
  }

  /// Outros jogos de quem joga [target], menos encerrados e cancelados. Com
  /// horário primeiro, em ordem de relógio; sem horário depois, pelo número.
  static List<ScheduleGridRelatedMatch> related({
    required TournamentMatch target,
    required List<TournamentMatch> allMatches,
    required Map<String, List<ScheduleGridRosterMember>> rosterByTeamId,
    required String Function(TournamentMatch match, String teamId) teamLabel,
  }) {
    final mine = participants(
      target,
      rosterByTeamId: rosterByTeamId,
      teamLabel: teamLabel,
    );
    if (mine.isEmpty) return const [];
    final out = <ScheduleGridRelatedMatch>[];
    for (final match in allMatches) {
      if (match.id == target.id) continue;
      if (match.isCanceled || TournamentMatchStatus.isCompleted(match.status)) {
        continue;
      }
      final theirs = participants(
        match,
        rosterByTeamId: rosterByTeamId,
        teamLabel: teamLabel,
      );
      final athletes = <String>[];
      final teams = <String>[];
      for (final entry in theirs.entries) {
        if (!mine.containsKey(entry.key)) continue;
        (entry.key.startsWith('u:') ? athletes : teams).add(entry.value);
      }
      final shared = athletes.isNotEmpty ? athletes : teams;
      if (shared.isNotEmpty) {
        out.add(ScheduleGridRelatedMatch(match: match, sharedNames: shared));
      }
    }
    out.sort(_compare);
    return out;
  }

  /// Os relacionados que já têm horário — contornados na grade (`relatedIds`
  /// do portal): é onde o horário novo não pode cair.
  static Set<String> highlightIds(List<ScheduleGridRelatedMatch> related) => {
        for (final item in related)
          if (item.scheduled) item.match.id,
      };

  /// A partida tem alguém da equipe em foco — a própria equipe ou um atleta
  /// do elenco dela, que pode estar em outra categoria (`sharesTeam` do
  /// portal, o filtro do "Ver jogos").
  static bool sharesTeam(
    TournamentMatch match,
    String teamId, {
    required Map<String, List<ScheduleGridRosterMember>> rosterByTeamId,
  }) {
    final focus = teamId.trim();
    if (focus.isEmpty) return false;
    final ids = match.scheduleTeamIds;
    if (ids.contains(focus)) return true;
    final uids = {
      for (final member in rosterByTeamId[focus] ?? const [])
        if (member.uid.trim().isNotEmpty) member.uid.trim(),
    };
    if (uids.isEmpty) return false;
    return ids.any(
      (id) => (rosterByTeamId[id] ?? const []).any(
        (member) => uids.contains(member.uid.trim()),
      ),
    );
  }

  /// Ids das partidas da equipe em foco — o recorte do "Ver jogos".
  static Set<String> teamMatchIds(
    List<TournamentMatch> allMatches,
    String teamId, {
    required Map<String, List<ScheduleGridRosterMember>> rosterByTeamId,
  }) =>
      {
        for (final match in allMatches)
          if (sharesTeam(match, teamId, rosterByTeamId: rosterByTeamId))
            match.id,
      };

  /// Texto do chip do filtro: `Jogos de Ana / Bia`.
  static String teamFilterLabel(String teamLabel) {
    final label = teamLabel.trim();
    return 'Jogos de ${label.isEmpty ? 'equipe' : label}';
  }

  /// Título da linha (`matchLabel` do portal): "A vs B"; na rodada KOTC, o
  /// tamanho do elenco ou das vagas.
  static String title(
    TournamentMatch match, {
    required String labelA,
    required String labelB,
  }) {
    if (match.isKingOfCourt) {
      final teams = match.kocTeamIds.where((id) => id.trim().isNotEmpty);
      if (teams.isNotEmpty) {
        return teams.length == 1 ? '1 dupla' : '${teams.length} duplas';
      }
      final slots = match.kocQualifierSlots.length;
      if (slots > 0) return slots == 1 ? '1 vaga' : '$slots vagas';
      return 'Elenco a definir';
    }
    return '${labelA.trim()} vs ${labelB.trim()}';
  }

  /// Linha de apoio: quem está nas duas, `#N`, fase e categoria.
  static String meta({
    required List<String> sharedNames,
    required String numberLabel,
    String phaseLabel = '',
    String categoryName = '',
  }) {
    final details = [
      numberLabel.trim().isEmpty ? '#—' : numberLabel.trim(),
      phaseLabel.trim(),
      categoryName.trim(),
    ].where((part) => part.isNotEmpty).join(' · ');
    final shared = sharedNames.join(', ');
    return shared.isEmpty ? details : '$shared · $details';
  }

  static int _compare(ScheduleGridRelatedMatch a, ScheduleGridRelatedMatch b) {
    final ta = a.match.scheduleTime;
    final tb = b.match.scheduleTime;
    if (ta != null && tb != null) {
      final byTime = ta.compareTo(tb);
      return byTime != 0
          ? byTime
          : a.match.matchNumber.compareTo(b.match.matchNumber);
    }
    if (ta != null) return -1;
    if (tb != null) return 1;
    return a.match.matchNumber.compareTo(b.match.matchNumber);
  }
}
