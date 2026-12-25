import '../../../../../core/time/nexago_event_timezone.dart';
import '../../../domain/podium/podium_match_reading.dart';
import '../../../domain/tournament_bracket_trail.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_row.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_match_display.dart';

/// Textos da "Minha trilha": o que cada partida diz na ótica do atleta.
///
/// Só escolhe palavras. Placar, hora e quadra vêm dos helpers do domínio, que
/// já tratam o fuso do evento e as regras de cada esporte.

/// Tudo que a trilha recebe da tela, num pacote só para descer aos pedaços.
class TrailData {
  const TrailData({
    required this.trail,
    required this.cardsById,
    required this.athleteTeamIds,
    required this.now,
  });

  final BracketTrail trail;
  final Map<String, TournamentMatchCardViewModel> cardsById;
  final Set<String> athleteTeamIds;
  final DateTime now;

  /// Ids do atleta com a equipe da trilha garantida entre eles.
  Set<String> get _mine => {trail.teamId, ...athleteTeamIds};

  /// O card enriquecido ou, enquanto ele não chega, um montado só com o que
  /// está gravado na partida: a trilha não pode sumir por falta de avatar.
  TournamentMatchCardViewModel cardOf(TournamentMatch match) {
    final card = cardsById[match.id];
    if (card != null) return card;
    TournamentMatchCardTeamViewModel team(String? description) =>
        TournamentMatchCardTeamViewModel(
          displayName: (description ?? '').trim(),
          players: const [],
        );
    return TournamentMatchCardViewModel(
      match: match,
      teamA: team(match.teamADescription),
      teamB: team(match.teamBDescription),
    );
  }

  TournamentMatchRow rowOf(TournamentMatch match) => buildTournamentMatchRow(
        viewModel: cardOf(match),
        athleteTeamIds: _mine,
        reference: now,
      );

  /// O lado do atleta em [match]: `true` = A, `false` = B, `null` = não dá
  /// para saber.
  ///
  /// Num passo projetado a vaga ainda está vazia; aí vale a fiação da partida
  /// anterior e, em chave antiga sem fiação, o número citado na descrição da
  /// vaga ("Vencedor Jogo #25").
  bool? athleteIsSideA(TournamentMatch match) {
    for (final id in _mine) {
      final side = match.sideOfTeam(id);
      if (side != null) return side == 'A';
    }
    if (match.matchNumber > 0) {
      for (final step in trail.steps) {
        final from = step.match;
        if (from.winnerAdvanceMatchNumber == match.matchNumber &&
            from.winnerAdvanceSlot != null) {
          return from.winnerAdvanceSlot == 'A';
        }
        if (from.loserAdvanceMatchNumber == match.matchNumber &&
            from.loserAdvanceSlot != null) {
          return from.loserAdvanceSlot == 'A';
        }
      }
    }
    for (final step in trail.steps) {
      if (step.match.id == match.id || step.match.matchNumber <= 0) continue;
      final cites = RegExp('#?\\b${step.match.matchNumber}\\b');
      if (_isSlot(match.teamADescription, cites)) return true;
      if (_isSlot(match.teamBDescription, cites)) return false;
    }
    return null;
  }

  /// Ainda há jogo da categoria por terminar.
  bool get categoryIsOpen {
    final category = trail.steps.firstOrNull?.match.categoryId;
    return cardsById.values.any(
      (card) =>
          (category == null || card.match.categoryId == category) &&
          !card.match.isCompleted &&
          !card.match.isCanceled,
    );
  }

  static bool _isSlot(String? description, RegExp cites) =>
      description != null &&
      _slotPattern.hasMatch(description.trim()) &&
      cites.hasMatch(description);

  TrailSide athleteOf(TournamentMatch match) {
    final card = cardOf(match);
    final team = (athleteIsSideA(match) ?? true) ? card.teamA : card.teamB;
    return TrailSide(name: team.displayName, players: team.players);
  }

  TrailSide opponentOf(BracketTrailStep step) {
    final match = step.match;
    final mineIsA = athleteIsSideA(match);
    if (mineIsA != null) {
      final card = cardOf(match);
      final id = (mineIsA ? match.teamBId : match.teamAId).trim();
      final team = mineIsA ? card.teamB : card.teamA;
      if (id.isNotEmpty) {
        final name = team.displayName.trim();
        return TrailSide(
          name: name.isEmpty ? 'Adversário' : name,
          players: team.players,
        );
      }
      final description =
          (mineIsA ? match.teamBDescription : match.teamADescription)?.trim() ??
              '';
      if (description.isNotEmpty && description.toUpperCase() != 'TBD') {
        return TrailSide.undefined(trailSlotLabel(description));
      }
    }
    final feeder = step.opponentFeeder;
    if (feeder != null && feeder.matchNumber > 0) {
      final byLoss = feeder.loserAdvanceMatchNumber != null &&
          feeder.loserAdvanceMatchNumber == match.matchNumber;
      return TrailSide.undefined(
        trailSlotOf(
          byLoss ? 'Perdedor' : 'Vencedor',
          '${feeder.matchNumber}',
        ),
      );
    }
    return const TrailSide.undefined('Adversário a definir');
  }

  /// "6–4 × Paiva / Sena": como a equipe chegou aqui. `null` se ela vem de
  /// derrota ou se este é o primeiro jogo.
  String? lastWinOf(String teamId, TournamentMatch before) {
    final id = teamId.trim();
    if (id.isEmpty) return null;
    final past = [
      for (final card in cardsById.values)
        if (card.match.id != before.id &&
            card.match.categoryId == before.categoryId &&
            wasPlayedBy(card.match, id))
          card.match,
    ]..sort(compareMatchesChronologicallyDesc);
    if (past.isEmpty || !wasWonBy(past.first, id)) return null;
    final match = past.first;
    final score = trailScoreOf(match, id);
    final rival =
        match.sideOfTeam(id) == 'A' ? cardOf(match).teamB : cardOf(match).teamA;
    if (score.isEmpty || rival.displayName.trim().isEmpty) return null;
    return '$score × ${rival.displayName.trim()}';
  }
}

class TrailSide {
  const TrailSide({required this.name, required this.players}) : defined = true;

  const TrailSide.undefined(this.name)
      : players = const [],
        defined = false;

  final String name;
  final List<TournamentMatchCardPlayerViewModel> players;

  /// `false` enquanto a vaga não tem equipe: [name] diz de onde ela sai.
  final bool defined;

  /// O nome no meio de uma frase: "o vencedor do jogo #30".
  String get inSentence => defined
      ? name
      : _slotPattern.hasMatch(name)
          ? 'o ${name[0].toLowerCase()}${name.substring(1)}'
          : name == 'Adversário a definir'
              ? 'adversário a definir'
              : name;
}

final _slotPattern = RegExp(
  r'^(vencedor|perdedor)\s+(?:d[oa]\s+)?jogo\s*#?\s*(\d+)$',
  caseSensitive: false,
);

/// Com espaço rígido antes do número: "#30" sozinho na linha de baixo não diz
/// nada.
String trailSlotOf(String who, String number) => '$who do jogo\u00A0#$number';

/// "Vencedor Jogo #26" (como o gerador grava) → "Vencedor do jogo #26".
String trailSlotLabel(String description) {
  final match = _slotPattern.firstMatch(description.trim());
  if (match == null) return description.trim();
  final who = match[1]!.toLowerCase() == 'perdedor' ? 'Perdedor' : 'Vencedor';
  return trailSlotOf(who, match[2]!);
}

/// "Quartas de final" → "Quartas": o atleta joga UMA semifinal, e a linha do
/// tempo precisa da fase curta para caber ao lado da hora.
String trailPhaseShort(String label) => label.trim() == 'Semifinais'
    ? 'Semifinal'
    : label.trim().replaceFirst(RegExp(r' de final$'), '');

/// Placar final na ótica de [teamId]: "6–3", "2–1", "W.O.". Vazio sem placar.
String trailScoreOf(TournamentMatch match, String teamId) {
  final raw = podiumScoreFor(match, teamId);
  if (raw == '–') return '';
  return raw.replaceAll(' × ', '–').replaceAll('-', '–');
}

/// Parciais de uma partida de mais de um set: "21–15  18–21  15–12".
String trailPartialsOf(TournamentMatch match, {required bool sideA}) {
  if (playedDisplaySets(match).length < 2) return '';
  return trailClosedSetsOf(match, sideA: sideA);
}

String trailClosedSetsOf(TournamentMatch match, {required bool sideA}) =>
    matchClosedSetTextsForSide(match, sideA: sideA)
        .where((text) => text != '0-0')
        .map((text) => text.replaceAll('-', '–'))
        .join('  ');

/// Só a hora de parede do evento ("10:40"); vazia sem horário.
String trailHourOf(TournamentMatch match) =>
    matchTimeLabelForCard(match, reference: matchTimeForCard(match));

/// "13:00 · Quadra 1", com a data na frente quando não é hoje.
String trailWhenWhere(TournamentMatch match, DateTime now) {
  final time = matchTimeLabelForCard(match, reference: now);
  final court = matchCourtLabelForCard(match);
  return [
    time.isEmpty ? 'Horário a definir' : time,
    if (court.isNotEmpty) court,
  ].join(' · ');
}

/// Quando começa o próximo jogo, já nas palavras do herói.
enum TrailClockKind { countdown, now, late, otherDay, unscheduled }

class TrailClock {
  const TrailClock._(this.kind, {this.caption, this.parts = const []});

  final TrailClockKind kind;

  /// A linha pequena em cima do número: "Começa em", "Amanhã".
  final String? caption;

  /// Números e unidades alternados: `['2', 'h', '10']`, `['25', 'min']`.
  final List<String> parts;

  /// Por quanto tempo depois da hora marcada ainda dizemos "Agora". Passou
  /// disso a quadra está atrasada: a tela volta a mostrar a hora prevista.
  static const nowWindow = Duration(minutes: 10);

  factory TrailClock.of(TournamentMatch match, DateTime now) {
    final schedule = match.scheduleTime;
    if (schedule == null) {
      return const TrailClock._(TrailClockKind.unscheduled);
    }
    final left = schedule.difference(now);
    if (left <= -nowWindow) {
      return TrailClock._(
        TrailClockKind.late,
        caption: 'Aguardando início, previsto',
        parts: [trailHourOf(match)],
      );
    }
    if (left <= Duration.zero) return const TrailClock._(TrailClockKind.now);

    // Para cima: faltando 24min30 ainda são "25 min", e nunca aparece "0 min".
    final minutes = (left.inSeconds / 60).ceil();
    final today = nexagoEventDayKey(now);
    final day = nexagoEventDayKey(schedule);
    // Jogo das 00:10 visto às 23:50 é "em 20 min", não "amanhã".
    if (minutes >= 60 && day != today) {
      final tomorrow = nexagoEventDayKey(now.add(const Duration(days: 1)));
      return TrailClock._(
        TrailClockKind.otherDay,
        caption: day == tomorrow
            ? 'Amanhã'
            : matchScheduleFooterLabelPt(match).split(' · ').first,
        parts: [trailHourOf(match)],
      );
    }
    final rest = minutes % 60;
    return TrailClock._(
      TrailClockKind.countdown,
      caption: 'Começa em',
      parts: minutes < 60
          ? ['$minutes', 'min']
          : ['${minutes ~/ 60}', 'h', if (rest > 0) '$rest'.padLeft(2, '0')],
    );
  }

  /// Quando este texto deixa de valer; `null` se ele não muda sozinho.
  static DateTime? nextChange(TournamentMatch match, DateTime now) {
    final schedule = match.scheduleTime;
    if (schedule == null || match.isInProgress || match.isOnCourt) return null;
    final left = schedule.difference(now);
    if (left <= -nowWindow) return null;
    if (left <= Duration.zero) return schedule.add(nowWindow);
    // O próximo minuto cheio contado a partir da hora do jogo.
    final toMinute = left.inMicroseconds % Duration.microsecondsPerMinute;
    return now.add(
      toMinute == 0
          ? const Duration(minutes: 1)
          : Duration(microseconds: toMinute),
    );
  }

  String get spoken => switch (kind) {
        TrailClockKind.countdown => 'começa em ${parts.join(' ')}',
        TrailClockKind.now => 'agora',
        TrailClockKind.late => 'aguardando início, previsto ${parts.first}',
        TrailClockKind.otherDay => '$caption, ${parts.first}',
        TrailClockKind.unscheduled => 'horário a definir',
      };
}
