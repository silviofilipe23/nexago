import '../../../tournaments/domain/tournament_match.dart';
import '../../../tournaments/domain/tournament_match_status.dart';
import 'match_ops_models.dart';
import 'schedule_grid_logic.dart';
import 'schedule_logic.dart';

/// Fila de partidas ao lado da grade — as mesmas regras da fila do portal
/// (`fila` em `agendamento.component.ts`).
abstract final class ScheduleGridQueueLogic {
  ScheduleGridQueueLogic._();

  /// Largura da fila ao lado da grade (`grid-template-columns: 1fr 300px`).
  static const double panelWidth = 300;

  /// Espaço entre a grade e a fila.
  static const double panelGap = 16;

  /// Grade mínima para a fila caber ao lado: a calha das horas e duas
  /// quadras. Abaixo disso a fila desce para baixo da grade, como o portal faz
  /// no estreito.
  static const double minGridWidthBeside = ScheduleGridLogic.timeColumnWidth +
      ScheduleGridLogic.courtColumnWidth * 2;

  /// A fila vai ao lado da grade quando a área de conteúdo comporta os dois.
  static bool fitsBeside(double contentWidth) =>
      contentWidth >= minGridWidthBeside + panelGap + panelWidth;

  /// Partidas que aguardam horário no dia escolhido: tudo que não está na
  /// grade desse dia, menos encerradas e canceladas. Partida agendada em
  /// outro dia também entra — dá pra trazê-la para este. Ordem: número do
  /// jogo.
  static List<TournamentMatch> queue({
    required List<TournamentMatch> allMatches,
    required Set<String> onGridIds,
    bool onlyReady = false,
  }) {
    final list = allMatches
        .where(
          (m) =>
              !onGridIds.contains(m.id) &&
              !TournamentMatchStatus.isCompleted(m.status) &&
              !m.isCanceled &&
              (!onlyReady || isReady(m)),
        )
        .toList()
      ..sort((a, b) => a.matchNumber.compareTo(b.matchNumber));
    return list;
  }

  /// As duas equipes definidas. Rodada King of the Court não tem lados e
  /// sempre conta como pronta, como no portal.
  static bool isReady(TournamentMatch match) {
    if (match.isKingOfCourt) return true;
    return match.teamAId.trim().isNotEmpty && match.teamBId.trim().isNotEmpty;
  }

  static String title(int count) =>
      count > 0 ? 'Fila de partidas ($count)' : 'Fila de partidas';

  static String emptyLabel({required bool onlyReady}) => onlyReady
      ? 'Nenhuma partida neste filtro'
      : 'Nenhuma partida aguardando horário';

  /// Dia da JORNADA da partida (o gravado), não o do calendário do horário.
  static String matchDayKey(TournamentMatch match) {
    final stored = match.dayKey.trim();
    if (stored.isNotEmpty) return stored;
    final start = match.scheduleTime;
    return start == null ? '' : ScheduleLogic.dayKeyFromDate(start);
  }

  /// `agendada 16/06 às 09:30` — partida com horário em outro dia.
  static String scheduledElsewhereLabel(TournamentMatch match) {
    final start = match.scheduleTime;
    if (start == null) return '';
    final day = ScheduleGridLogic.dayNumericLabel(matchDayKey(match));
    return 'agendada $day às ${ScheduleGridLogic.timeLabel(start)}';
  }

  /// Nome da quadra já definida (sem horário), quando há.
  static String courtName(TournamentMatch match, List<TournamentCourt> courts) {
    final id = match.courtId.trim();
    if (id.isEmpty) return (match.courtName ?? '').trim();
    for (final court in courts) {
      if (court.id == id) return court.name;
    }
    return (match.courtName ?? '').trim().isNotEmpty
        ? match.courtName!.trim()
        : id;
  }

  /// `16/06 · 09:30 · Quadra 1` — quando a partida selecionada está marcada.
  static String scheduleLabel(
    TournamentMatch match,
    List<TournamentCourt> courts,
  ) {
    final start = match.scheduleTime;
    if (start == null) return '';
    return [
      ScheduleGridLogic.dayNumericLabel(matchDayKey(match)),
      ScheduleGridLogic.timeLabel(start),
      courtName(match, courts),
    ].where((part) => part.isNotEmpty).join(' · ');
  }

  /// Dá pra escolher só a quadra (sem horário)? Mesmas regras da callable
  /// `assignMatchCourt`: nem encerrada nem cancelada, ainda sem horário — e,
  /// em andamento, só quando ainda não tem quadra (dizer onde ela está).
  static bool canAssignCourtOnly(TournamentMatch match) {
    if (TournamentMatchStatus.isCompleted(match.status) || match.isCanceled) {
      return false;
    }
    if (match.scheduleTime != null) return false;
    final live =
        TournamentMatchStatus.isInProgress(match.status) || match.isOnCourt;
    return !(live && match.courtId.trim().isNotEmpty);
  }

  /// Dá pra remover o horário? Só de partida marcada que ainda não começou —
  /// a callable `unscheduleMatch` recusa encerrada e em andamento.
  static bool canUnschedule(TournamentMatch match) {
    if (match.scheduleTime == null) return false;
    if (TournamentMatchStatus.isCompleted(match.status) || match.isCanceled) {
      return false;
    }
    return !TournamentMatchStatus.isInProgress(match.status) &&
        !match.isOnCourt;
  }

  /// Aviso depois de remover o horário (o do portal).
  static const unscheduleFeedback =
      'Horário removido — partida de volta à fila.';

  /// Texto abaixo das quadras na partida selecionada.
  static String courtOnlyHint({required bool hasCourt}) => hasCourt
      ? 'As atletas já veem a quadra. O horário pode vir depois.'
      : 'Dá pra definir a quadra agora e o horário depois.';

  /// Aviso depois de gravar: a quadra escolhida ou a quadra removida.
  static String courtOnlyFeedback(String? courtName) {
    final name = courtName?.trim() ?? '';
    return name.isNotEmpty
        ? '$name definida — as atletas já veem a quadra. Falta o horário.'
        : 'Quadra removida da partida.';
  }

  /// Dica no pé da fila: como agendar e a duração que o bloco vai ter.
  static String hint({
    required TournamentMatch? selected,
    required int defaultDurationMin,
  }) {
    const how =
        'Toque numa partida da fila e depois num horário livre da grade pra '
        'agendar — ou segure e arraste até o horário.';
    if (selected != null && selected.isKingOfCourt) {
      final minutes = selected.scheduleSlotMin(defaultDurationMin);
      return '$how Rodada King of the Court: $minutes min (jogo + troca).';
    }
    return '$how Duração padrão: $defaultDurationMin min.';
  }
}
