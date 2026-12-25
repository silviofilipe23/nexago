import '../../../core/time/nexago_event_timezone.dart';
import 'extra_qualifiers_logic.dart';
import 'overall_qualifiers_logic.dart';
import 'tournament_group_standings_logic.dart';
import 'tournament_match.dart';
import 'tournament_match_card_view_model.dart';
import 'tournament_match_display.dart';
import 'tournament_match_sequence_logic.dart';
import 'tournament_matches_logic.dart';

/// Vista "Deslize" da fase de grupos: um grupo por página, com a capa dizendo
/// em uma frase o que importa agora. Módulo puro, sem Flutter — a tela só
/// desenha o que sai daqui.

/// O número que a classificação mostra ao lado de cada dupla. Substitui a
/// tabela de nove colunas: uma lente por vez, na mesma escala dentro do grupo.
enum GroupsDeckLens { campaign, diff, sets, points }

enum GroupsDeckGroupState { waiting, running, complete }

/// Cor de uma linha da capa.
enum GroupsDeckTone { neutral, brand, win }

/// Para onde vão os classificados, já flexionado: "às quartas", "das
/// quartas", "nas quartas", "para as quartas". [when] é o primeiro horário da
/// rodada ("domingo, 09:00") ou vazio.
class GroupsDeckDestination {
  const GroupsDeckDestination({
    required this.to,
    required this.from,
    required this.at,
    required this.toward,
    this.when = '',
  });

  static const knockout = GroupsDeckDestination(
    to: 'ao mata-mata',
    from: 'do mata-mata',
    at: 'no mata-mata',
    toward: 'para o mata-mata',
  );

  final String to;
  final String from;
  final String at;
  final String toward;
  final String when;

  String get whenSuffix => when.isEmpty ? '' : ', $when';

  GroupsDeckDestination withWhen(String value) => GroupsDeckDestination(
        to: to,
        from: from,
        at: at,
        toward: toward,
        when: value,
      );
}

class GroupsDeckTeam {
  const GroupsDeckTeam({
    required this.row,
    required this.shortName,
    required this.fullName,
    required this.players,
    required this.form,
    required this.onCourt,
    required this.confirmed,
    required this.debut,
  });

  final TournamentPoolStandingsRow row;

  /// "Prado / Moura": o que cabe na linha. O nome inteiro fica em [fullName].
  final String shortName;

  /// "Lucas Prado e Rafael Moura".
  final String fullName;
  final List<TournamentMatchCardPlayerViewModel> players;

  /// Resultados na ordem em que a dupla jogou; `true` = vitória.
  final List<bool> form;

  /// Está em quadra agora, numa partida do grupo.
  final bool onCourt;

  /// Vaga garantida: na zona com o grupo encerrado, ou já escalada no
  /// mata-mata.
  final bool confirmed;

  /// Primeiro jogo da dupla no grupo, para o grupo que ainda não começou.
  final TournamentMatch? debut;
}

/// O alto da página. Só um dos blocos vem preenchido: o título ([title1] e
/// [title2]), o relógio ([clock]) ou a partida ao vivo ([live]).
class GroupsDeckCover {
  const GroupsDeckCover({
    required this.eyebrow,
    this.title1 = '',
    this.title1Tone = GroupsDeckTone.neutral,
    this.title2 = '',
    this.title2Tone = GroupsDeckTone.neutral,
    this.clock = '',
    this.sub = '',
    this.live,
    this.liveWhere = '',
  });

  final String eyebrow;
  final String title1;
  final GroupsDeckTone title1Tone;
  final String title2;
  final GroupsDeckTone title2Tone;
  final String clock;
  final String sub;
  final TournamentMatch? live;

  /// "Jogo 14, Quadra 3, 1º set".
  final String liveWhere;
}

/// A faixa dentro da linha da dupla do atleta: o jogo que ela tem pela frente
/// (ou o que está jogando agora).
class GroupsDeckMyNext {
  const GroupsDeckMyNext({
    required this.match,
    required this.isLive,
    required this.big,
    required this.line1,
    required this.line2,
  });

  final TournamentMatch match;
  final bool isLive;

  /// O número grande: a hora prevista, o placar ao vivo ou, sem horário, o
  /// número do jogo.
  final String big;
  final String line1;
  final String line2;
}

class GroupsDeckSection {
  const GroupsDeckSection({
    required this.title,
    required this.trailing,
    required this.matches,
  });

  final String title;
  final String trailing;
  final List<TournamentMatch> matches;
}

class GroupsDeckPage {
  const GroupsDeckPage({
    required this.poolId,
    required this.label,
    required this.letter,
    required this.state,
    required this.doneMatches,
    required this.liveMatches,
    required this.totalMatches,
    required this.isMine,
    required this.isGames,
    required this.teams,
    required this.cutAfter,
    required this.cutLabel,
    required this.waitingLegend,
    required this.cover,
    required this.myNext,
    required this.sections,
  });

  final String poolId;

  /// "Grupo B".
  final String label;

  /// "B": a letra gigante da capa e a do trilho.
  final String letter;
  final GroupsDeckGroupState state;
  final int doneMatches;
  final int liveMatches;
  final int totalMatches;
  final bool isMine;

  /// Grupo de games (beach tennis): a lente fala em games, não em pontos.
  final bool isGames;
  final List<GroupsDeckTeam> teams;

  /// Índice da linha depois da qual passa a linha de corte; `null` quando a
  /// posição no grupo não decide a vaga (ou o grupo nem começou).
  final int? cutAfter;
  final String cutLabel;

  /// A legenda do grupo que ainda não começou: quantas duplas e a regra.
  final String waitingLegend;
  final GroupsDeckCover cover;
  final GroupsDeckMyNext? myNext;
  final List<GroupsDeckSection> sections;

  /// Com um jogo encerrado já existe classificação para mostrar.
  bool get started => doneMatches > 0;

  bool get isLive => liveMatches > 0;
}

class GroupsDeckView {
  const GroupsDeckView({
    required this.pages,
    required this.initialPage,
    required this.myPage,
    required this.doneMatches,
    required this.totalMatches,
    required this.shortNames,
  });

  final List<GroupsDeckPage> pages;

  /// Nome curto de cada dupla dos grupos, pelo id gravado nas partidas.
  final Map<String, String> shortNames;

  /// O grupo do atleta; sem ele, o que está ao vivo; sem nenhum, o primeiro.
  final int initialPage;

  /// Página do grupo do atleta, ou -1 para o visitante.
  final int myPage;

  /// Jogos encerrados e total da fase de grupos da categoria.
  final int doneMatches;
  final int totalMatches;
}

/// Legenda de cada lente; [isGames] troca pontos por games.
String groupsDeckLensLegend(GroupsDeckLens lens, {required bool isGames}) {
  final unit = isGames ? 'Games' : 'Pontos';
  return switch (lens) {
    GroupsDeckLens.campaign =>
      'Vitórias e derrotas. Cada vitória vale 2 pontos.',
    GroupsDeckLens.diff => isGames
        ? 'Games feitos menos tomados. Desempata depois dos sets.'
        : 'Pontos feitos menos tomados. É o que desempata.',
    GroupsDeckLens.sets => 'Sets ganhos e sets perdidos.',
    GroupsDeckLens.points =>
      '$unit feitos na barra de cima, tomados na de baixo.',
  };
}

String groupsDeckLensLabel(GroupsDeckLens lens, {required bool isGames}) =>
    switch (lens) {
      GroupsDeckLens.campaign => 'Campanha',
      GroupsDeckLens.diff => 'Saldo',
      GroupsDeckLens.sets => 'Sets',
      GroupsDeckLens.points => isGames ? 'Games' : 'Pontos',
    };

/// O valor da lente para uma dupla: "2–0", "+14", "4–1", "95–81".
String groupsDeckLensValue(GroupsDeckLens lens, TournamentPoolStandingsRow r) =>
    switch (lens) {
      GroupsDeckLens.campaign => '${r.wins}–${r.losses}',
      GroupsDeckLens.diff => groupsDeckSigned(r.pointsDiff),
      GroupsDeckLens.sets => '${r.setsWon}–${r.setsLost}',
      GroupsDeckLens.points => '${r.gamesWon}–${r.gamesLost}',
    };

/// "+4", "−4" (com o sinal de menos tipográfico) ou "0".
String groupsDeckSigned(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');

String groupsDeckPlural(int n, String one, String many) =>
    '$n ${n == 1 ? one : many}';

/// "Lucas Prado / Rafael Moura" → "Prado / Moura". Nome de equipe ("Sacadas
/// do Cerrado") e atleta sozinho ficam como estão.
String groupsDeckShortTeamName(String displayName) {
  final parts = [
    for (final part in displayName.split(' / '))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  if (parts.length < 2) return displayName.trim();
  final whole = parts.join(' / ');
  // Nome que já cabe na linha fica como a dupla se inscreveu: cortar
  // "Gato morto / Sabrina" pelo último nome daria "morto / Sabrina".
  if (whole.length <= groupsDeckShortNameBudget) return whole;
  return [for (final part in parts) _lastWord(part)].join(' / ');
}

/// Quantos caracteres do nome da dupla cabem na linha da classificação, ao
/// lado da posição, das fotos e do número da lente, num celular de 390 pt.
const groupsDeckShortNameBudget = 20;

String _lastWord(String text) =>
    text.split(' ').where((word) => word.isNotEmpty).lastOrNull ?? '';

/// "Lucas Prado / Rafael Moura" → "Lucas Prado e Rafael Moura".
String groupsDeckFullTeamName(String displayName) {
  final parts = [
    for (final part in displayName.split(' / '))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  if (parts.length < 2) return displayName.trim();
  return '${parts.sublist(0, parts.length - 1).join(', ')} e ${parts.last}';
}

/// "A" para "Grupo A"; a primeira letra do que vier em outro formato.
String groupsDeckLetter(TournamentPoolStandingsGroup group) {
  final label = group.poolLabel.trim();
  final last = _lastWord(label);
  final source = last.isNotEmpty
      ? last
      : (group.poolId.trim().isNotEmpty ? group.poolId.trim() : label);
  if (source.isEmpty) return '?';
  return source.length <= 2 ? source.toUpperCase() : source[0].toUpperCase();
}

String _poolKeyOf(TournamentMatch match) =>
    match.poolId.trim().isEmpty ? 'Geral' : match.poolId.trim();

bool _involves(TournamentMatch match, String teamId) =>
    match.teamAId.trim() == teamId || match.teamBId.trim() == teamId;

const _weekdays = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// "15:40" no fuso do evento; vazio sem horário marcado.
String groupsDeckClock(DateTime? instant) {
  if (instant == null) return '';
  final local = toNexagoEventLocal(instant);
  return '${_two(local.hour)}:${_two(local.minute)}';
}

/// O que vai embaixo da hora prevista: "previsto" no dia do jogo, "dom 12/01"
/// em outro dia — a fase de grupos de um torneio longo atravessa a noite.
String groupsDeckClockNote(DateTime? instant, {required DateTime now}) {
  if (instant == null) return 'sem horário';
  if (nexagoEventDayKey(instant) == nexagoEventDayKey(now)) return 'previsto';
  final local = toNexagoEventLocal(instant);
  final weekday = _weekdays[local.weekday - 1].substring(0, 3);
  return '$weekday ${_two(local.day)}/${_two(local.month)}';
}

String _whenLabel(DateTime? instant, {required DateTime now}) {
  if (instant == null) return '';
  final clock = groupsDeckClock(instant);
  if (nexagoEventDayKey(instant) == nexagoEventDayKey(now)) {
    return 'hoje, $clock';
  }
  // Rodada que já passou não tem "quando": a linha fica só com a rodada.
  if (instant.isBefore(now)) return '';
  final local = toNexagoEventLocal(instant);
  // Dia da semana só vale para a semana que vem; mais longe, a data.
  if (instant.difference(now) > const Duration(days: 6)) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}, $clock';
  }
  return '${_weekdays[local.weekday - 1]}, $clock';
}

/// Primeira rodada do mata-mata da categoria, para a frase da linha de corte.
/// Sem chave gerada não dá para afirmar a rodada: fica "ao mata-mata".
GroupsDeckDestination groupsDeckDestinationOf(
  List<TournamentMatch> categoryMatches, {
  required DateTime now,
}) {
  final bracket = [
    for (final m in categoryMatches)
      if (m.isBracketMatch) m,
  ];
  if (bracket.isEmpty) return GroupsDeckDestination.knockout;
  final rounds = groupBracketMatchesByRound(bracket);
  if (rounds.isEmpty) return GroupsDeckDestination.knockout;
  final first = rounds.first;
  final label = first.roundLabel.toLowerCase();
  final base = label.contains('quartas')
      ? const GroupsDeckDestination(
          to: 'às quartas',
          from: 'das quartas',
          at: 'nas quartas',
          toward: 'para as quartas',
        )
      : label.contains('oitavas')
          ? const GroupsDeckDestination(
              to: 'às oitavas',
              from: 'das oitavas',
              at: 'nas oitavas',
              toward: 'para as oitavas',
            )
          : label.contains('semi')
              ? const GroupsDeckDestination(
                  to: 'às semifinais',
                  from: 'das semifinais',
                  at: 'nas semifinais',
                  toward: 'para as semifinais',
                )
              : label == 'final'
                  ? const GroupsDeckDestination(
                      to: 'à final',
                      from: 'da final',
                      at: 'na final',
                      toward: 'para a final',
                    )
                  : GroupsDeckDestination.knockout;
  DateTime? earliest;
  for (final m in first.matches) {
    final t = m.scheduleTime;
    if (t != null && (earliest == null || t.isBefore(earliest))) earliest = t;
  }
  return base.withWhen(_whenLabel(earliest, now: now));
}

/// Jogos encerrados e total (sem os cancelados) de uma lista de partidas.
({int done, int total}) groupsDeckProgress(List<TournamentMatch> matches) {
  var done = 0;
  var total = 0;
  for (final m in matches) {
    if (m.isCanceled) continue;
    total++;
    if (m.isCompleted) done++;
  }
  return (done: done, total: total);
}

GroupsDeckView buildGroupsDeck({
  required List<TournamentPoolStandingsGroup> groups,
  required List<TournamentMatch> categoryMatches,
  required Map<String, TournamentMatchCardViewModel> cardsById,
  required Set<String> athleteTeamIds,
  required int qualifiersPerGroup,
  int overallQualifiers = 0,
  int extraQualifiers = 0,
  String unitPlural = 'duplas',
  DateTime? now,
}) {
  final clockNow = now ?? DateTime.now();
  final pool = [
    for (final m in categoryMatches)
      if (m.isPoolMatch) m,
  ];
  final destination = groupsDeckDestinationOf(categoryMatches, now: clockNow);
  final playersByTeam = _playersByTeam(cardsById);
  final shortNames = <String, String>{
    for (final group in groups)
      for (final row in group.rows)
        row.teamId: groupsDeckShortTeamName(row.displayName),
  };
  final knockoutIds = knockoutTeamIdsOf(categoryMatches);
  final allComplete = isGroupStageCompleteForCategory(groups);
  final knockoutFilled = knockoutFirstRoundFilled(categoryMatches);
  final rule = groupQualificationRuleText(
    qualifiersPerGroup: qualifiersPerGroup,
    overallQualifiers: overallQualifiers,
    extraQualifiers: extraQualifiers,
  );
  final isExtra = isExtraQualifiersMode(
    qualifiersPerGroup: qualifiersPerGroup,
    extraQualifiers: extraQualifiers,
    overallQualifiers: overallQualifiers,
  );

  final pages = <GroupsDeckPage>[];
  for (final group in groups) {
    final matches = [
      for (final m in pool)
        if (_poolKeyOf(m) == group.poolId && !m.isCanceled) m,
    ]..sort(compareMatchSequence);
    final live = [
      for (final m in matches)
        if (m.isInProgress) m,
    ];
    final finished = [
      for (final m in matches)
        if (m.isCompleted) m,
    ];
    final upcoming = [
      for (final m in matches)
        if (!m.isCompleted && !m.isInProgress) m,
    ];
    final state = group.isComplete
        ? GroupsDeckGroupState.complete
        : (finished.isEmpty && live.isEmpty
            ? GroupsDeckGroupState.waiting
            : GroupsDeckGroupState.running);
    final started = finished.isNotEmpty;

    final teams = <GroupsDeckTeam>[
      for (final row in group.rows)
        GroupsDeckTeam(
          row: row,
          shortName: shortNames[row.teamId] ?? row.displayName,
          fullName: groupsDeckFullTeamName(row.displayName),
          players: playersByTeam[row.teamId] ?? const [],
          form: [
            for (final m in finished)
              if (_involves(m, row.teamId) &&
                  (m.winnerId?.trim().isNotEmpty ?? false))
                m.winnerId!.trim() == row.teamId,
          ],
          onCourt: live.any((m) => _involves(m, row.teamId)),
          confirmed: row.qualifies &&
              (group.isComplete || knockoutIds.contains(row.teamId)),
          debut: matches.where((m) => _involves(m, row.teamId)).firstOrNull,
        ),
    ];

    final mine = teams.where((t) => t.row.isAthleteTeam).firstOrNull;
    final cutAfter = started ? _cutAfter(group.rows) : null;
    final qualifying = group.rows.where((r) => r.qualifies).length;
    final cutLabel = group.isComplete || overallQualifiers > 0
        ? 'Classificados ${destination.toward}${destination.whenSuffix}'
        : '${groupsDeckPlural(qualifying, 'passa', 'passam')}'
            '${isExtra ? ' direto' : ''} '
            '${destination.to}${destination.whenSuffix}';

    final cover = _coverOf(
      group: group,
      teams: teams,
      mine: mine,
      live: live,
      upcoming: upcoming,
      finishedCount: finished.length,
      total: matches.length,
      destination: destination,
      shortNames: shortNames,
      qualifiersPerGroup: qualifiersPerGroup,
      overallQualifiers: overallQualifiers,
      extraQualifiers: extraQualifiers,
      isExtra: isExtra,
      allComplete: allComplete,
      knockoutFilled: knockoutFilled,
      rule: rule,
      now: clockNow,
    );

    // O jogo ao vivo que já está no alto da página não se repete na lista.
    final liveListed = cover.live == null
        ? live
        : [
            for (final m in live)
              if (m.id != cover.live!.id) m,
          ];
    final sections = [
      if (liveListed.isNotEmpty)
        GroupsDeckSection(
          title: 'Em quadra agora',
          trailing: liveListed.first.matchStartedAt == null
              ? ''
              : 'desde ${groupsDeckClock(liveListed.first.matchStartedAt)}',
          matches: liveListed,
        ),
      if (upcoming.isNotEmpty)
        GroupsDeckSection(
          title: started ? 'Por vir' : 'Ordem dos jogos',
          trailing: groupsDeckPlural(upcoming.length, 'jogo', 'jogos'),
          matches: upcoming,
        ),
      if (finished.isNotEmpty)
        GroupsDeckSection(
          title: 'Encerrados',
          trailing: groupsDeckPlural(finished.length, 'jogo', 'jogos'),
          matches: finished.reversed.toList(),
        ),
    ];

    pages.add(
      GroupsDeckPage(
        poolId: group.poolId,
        label: group.poolLabel,
        letter: groupsDeckLetter(group),
        state: state,
        doneMatches: finished.length,
        liveMatches: live.length,
        totalMatches: matches.length,
        isMine: mine != null,
        isGames: group.isGames,
        teams: teams,
        cutAfter: cutAfter,
        cutLabel: cutLabel,
        waitingLegend: 'As ${group.rows.length} $unitPlural do grupo. $rule',
        cover: cover,
        myNext: mine == null
            ? null
            : _myNextOf(
                teamId: mine.row.teamId,
                categoryMatches: categoryMatches,
                shortNames: shortNames,
                now: clockNow,
              ),
        sections: sections,
      ),
    );
  }

  final myPage = pages.indexWhere((p) => p.isMine);
  final livePage = pages.indexWhere((p) => p.isLive);
  final progress = groupsDeckProgress(pool);
  return GroupsDeckView(
    pages: pages,
    initialPage: myPage >= 0 ? myPage : (livePage >= 0 ? livePage : 0),
    myPage: myPage,
    doneMatches: progress.done,
    totalMatches: progress.total,
    shortNames: shortNames,
  );
}

/// A linha de corte só existe quando a zona de classificação é um bloco no
/// topo da tabela. Em "melhores campanhas" a vaga não segue a posição no
/// grupo, e uma linha no meio da tabela afirmaria o que não é verdade.
int? _cutAfter(List<TournamentPoolStandingsRow> rows) {
  final last = rows.lastIndexWhere((r) => r.qualifies);
  if (last < 0) return null;
  for (var i = 0; i < last; i++) {
    if (!rows[i].qualifies) return null;
  }
  return last;
}

Map<String, List<TournamentMatchCardPlayerViewModel>> _playersByTeam(
  Map<String, TournamentMatchCardViewModel> cardsById,
) {
  final players = <String, List<TournamentMatchCardPlayerViewModel>>{};
  void collect(String rawId, TournamentMatchCardTeamViewModel side) {
    final id = rawId.trim();
    if (id.isEmpty) return;
    final known = players[id];
    // Partida que ainda não resolveu a equipe não apaga o elenco de outra.
    if (known == null || side.players.length > known.length) {
      players[id] = side.players;
    }
  }

  for (final card in cardsById.values) {
    collect(card.match.teamAId, card.teamA);
    collect(card.match.teamBId, card.teamB);
  }
  return players;
}

String _matchPlace(TournamentMatch match) {
  final court = matchCourtLabelForCard(match);
  return court.isEmpty ? '' : ', $court';
}

GroupsDeckCover _coverOf({
  required TournamentPoolStandingsGroup group,
  required List<GroupsDeckTeam> teams,
  required GroupsDeckTeam? mine,
  required List<TournamentMatch> live,
  required List<TournamentMatch> upcoming,
  required int finishedCount,
  required int total,
  required GroupsDeckDestination destination,
  required Map<String, String> shortNames,
  required int qualifiersPerGroup,
  required int overallQualifiers,
  required int extraQualifiers,
  required bool isExtra,
  required bool allComplete,
  required bool knockoutFilled,
  required String rule,
  required DateTime now,
}) {
  final eyebrow = '${group.poolLabel}, $finishedCount de '
      '${groupsDeckPlural(total, 'jogo', 'jogos')}';
  final next = upcoming.firstOrNull;

  if (mine != null && finishedCount > 0) {
    final row = mine.row;
    final String status;
    var tone = GroupsDeckTone.neutral;
    var sub = '';
    final disputedPlace =
        isExtra && row.rank == qualifiersPerGroup && !row.qualifies;
    if (mine.confirmed) {
      status = 'Classificado';
      tone = GroupsDeckTone.win;
    } else if (overallQualifiers > 0) {
      // A posição no grupo não decide: só o mata-mata montado fecha a conta.
      if (group.isComplete && knockoutFilled) {
        status = 'Fora ${destination.from}';
        sub = overallQualificationClosedText(overallQualifiers);
      } else {
        status = 'Vaga em aberto';
        sub = kOverallQualificationOpenText;
      }
    } else if (disputedPlace) {
      if (allComplete) {
        status = 'Fora ${destination.from}';
        sub = extraQualificationClosedText(
          qualifiersPerGroup: qualifiersPerGroup,
          extraQualifiers: extraQualifiers,
        );
      } else {
        status = 'Vaga em disputa';
        sub = 'A vaga sai da comparação entre os '
            '$qualifiersPerGroupºs dos grupos.';
      }
    } else if (group.isComplete) {
      status = 'Fora ${destination.from}';
    } else if (row.qualifies) {
      status = 'Passando hoje';
      tone = GroupsDeckTone.win;
    } else {
      status = 'Fora da zona hoje';
    }
    return GroupsDeckCover(
      eyebrow: eyebrow,
      title1: 'Você está em ${row.rank}º',
      title1Tone: GroupsDeckTone.brand,
      title2: status,
      title2Tone: tone,
      sub: sub.isNotEmpty
          ? sub
          : _neighborLine(
              mine: row,
              rows: group.rows,
              isGames: group.isGames,
            ),
    );
  }

  if (live.isNotEmpty) {
    final match = live.first;
    final set = matchLiveCurrentSet(match)?.setNumber;
    return GroupsDeckCover(
      eyebrow: eyebrow,
      live: match,
      liveWhere: 'Jogo ${match.matchNumber}${_matchPlace(match)}'
          '${set == null ? '' : ', $setº set'}',
    );
  }

  if (group.isComplete) {
    final through = [
      for (final t in teams)
        if (t.confirmed) t.shortName.replaceAll(' ', '\u00a0'),
    ];
    final at = destination.at;
    return GroupsDeckCover(
      eyebrow: eyebrow,
      title1: 'Encerrado',
      sub: through.isEmpty
          ? rule
          : '${at[0].toUpperCase()}${at.substring(1)}: '
              '${_joinWithAnd(through)}',
    );
  }

  if (finishedCount == 0) {
    final clock = groupsDeckClock(next?.scheduleTime);
    if (next == null || clock.isEmpty) {
      return GroupsDeckCover(
        eyebrow: group.poolLabel,
        title1: 'Aguardando',
        sub: 'Os horários ainda não foram publicados.',
      );
    }
    return GroupsDeckCover(
      eyebrow: '${group.poolLabel}, começa',
      clock: clock,
      sub: '${groupsDeckClockNote(next.scheduleTime, now: now)}'
          '${_matchPlace(next)}',
    );
  }

  final left = total - finishedCount;
  final clock = groupsDeckClock(next?.scheduleTime);
  return GroupsDeckCover(
    eyebrow: eyebrow,
    title1: left == 1 ? 'Falta 1 jogo' : 'Faltam $left jogos',
    sub: next == null
        ? ''
        : 'O próximo é o jogo ${next.matchNumber}'
            '${clock.isEmpty ? '' : ', previsto $clock'}'
            '${_matchPlace(next)}',
  );
}

String _joinWithAnd(List<String> names) {
  if (names.length <= 1) return names.join();
  return '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';
}

/// A dupla contra a vizinha que importa: quem está na zona olha para baixo,
/// quem está fora olha para cima.
String _neighborLine({
  required TournamentPoolStandingsRow mine,
  required List<TournamentPoolStandingsRow> rows,
  required bool isGames,
}) {
  final index = rows.indexWhere((r) => r.teamId == mine.teamId);
  final neighborIndex = mine.qualifies ? index + 1 : index - 1;
  if (index < 0 || neighborIndex < 0 || neighborIndex >= rows.length) {
    return 'Vitórias: ${mine.wins}';
  }
  final other = rows[neighborIndex];
  if (other.wins != mine.wins) {
    return 'Vitórias: ${mine.wins} contra ${other.wins} do ${other.rank}º';
  }
  final lead = neighborIndex > index ? 'Na frente do' : 'Atrás do';
  final mySets = mine.setsWon - mine.setsLost;
  final otherSets = other.setsWon - other.setsLost;
  if (isGames && mySets != otherSets) {
    return '$lead ${other.rank}º no saldo de sets: '
        '${groupsDeckSigned(mySets)}\u00a0contra\u00a0${groupsDeckSigned(otherSets)}';
  }
  if (mine.pointsDiff != other.pointsDiff) {
    return '$lead ${other.rank}º no saldo: '
        '${groupsDeckSigned(mine.pointsDiff)}\u00a0contra\u00a0'
        '${groupsDeckSigned(other.pointsDiff)}';
  }
  return '$lead ${other.rank}º no confronto direto';
}

GroupsDeckMyNext? _myNextOf({
  required String teamId,
  required List<TournamentMatch> categoryMatches,
  required Map<String, String> shortNames,
  required DateTime now,
}) {
  final open = [
    for (final m in categoryMatches)
      if (!m.isCompleted && !m.isCanceled && _involves(m, teamId)) m,
  ]..sort(compareMatchSequence);
  if (open.isEmpty) return null;
  final match = open.where((m) => m.isInProgress).firstOrNull ?? open.first;
  final rivalId = match.teamAId.trim() == teamId
      ? match.teamBId.trim()
      : match.teamAId.trim();
  final rivalDescription = match.teamAId.trim() == teamId
      ? match.teamBDescription
      : match.teamADescription;
  final rival = shortNames[rivalId] ??
      (rivalDescription?.trim().isNotEmpty == true
          ? groupsDeckShortTeamName(rivalDescription!)
          : '');
  final court = matchCourtLabelForCard(match);
  final where = [
    if (court.isNotEmpty) court,
    if (rival.isNotEmpty) 'contra $rival' else 'adversário a definir',
  ].join(', ');
  final line2 = '${where[0].toUpperCase()}${where.substring(1)}';

  if (match.isInProgress) {
    final score = matchLiveSideScore(
      match,
      sideA: match.teamAId.trim() == teamId,
    );
    return GroupsDeckMyNext(
      match: match,
      isLive: true,
      big: score == null ? '0–0' : '${score.mine}–${score.theirs}',
      line1: 'Seu jogo ${match.matchNumber} está ao vivo',
      line2: line2,
    );
  }
  final clock = groupsDeckClock(match.scheduleTime);
  final note = groupsDeckClockNote(match.scheduleTime, now: now);
  return GroupsDeckMyNext(
    match: match,
    isLive: false,
    big: clock.isEmpty ? '#${match.matchNumber}' : clock,
    line1: clock.isEmpty
        ? 'Seu próximo jogo, sem horário'
        : 'Seu próximo é o jogo ${match.matchNumber}, $note',
    line2: line2,
  );
}
