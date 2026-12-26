import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../domain/predictions/duel/prediction_duel_providers.dart';
import '../../../domain/predictions/duel/prediction_duel_session.dart';
import '../../../domain/predictions/duel/prediction_duel_source.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../../../domain/predictions/duel/prediction_duel_view_logic.dart';
import '../../../domain/predictions/tournament_predictions_logic.dart';
import '../../../domain/predictions/tournament_predictions_providers.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../predictions_ranking/ranking_rules_sheet.dart';
import '../predictions_ranking/ranking_section_message.dart';
import 'duel_queue_sheet.dart';
import 'duel_results_sheet.dart';
import 'duel_section_draft.dart';
import 'duel_section_save_message.dart';
import 'duel_section_skeleton.dart';
import 'duel_stage.dart';

/// "Meus palpites": um jogo por vez no palco e a folha "Resultados" no pé.
///
/// O palpite grava ao tocar no lado, sem botão "Salvar". O rascunho e o lugar
/// na fila moram aqui: a página mantém a seção montada com o Ranking à vista.
class PredictionsDuelSection extends ConsumerStatefulWidget {
  const PredictionsDuelSection({
    super.key,
    required this.tournamentId,
    required this.topInset,
    required this.bottomInset,
    required this.onSaved,
    required this.onOpenRanking,
  });

  /// O tempo de ver o palpite cair antes de o palco seguir sozinho.
  static const Duration advanceDelay = Duration(seconds: 1);

  final String tournamentId;

  /// Do alto da tela até a base da barra do topo.
  final double topInset;

  /// Área segura de baixo ou, no Modo Focus, a folga da navegação de vidro.
  final double bottomInset;

  /// Um palpite acabou de ser gravado.
  final VoidCallback onSaved;
  final VoidCallback onOpenRanking;

  @override
  ConsumerState<PredictionsDuelSection> createState() =>
      _PredictionsDuelSectionState();
}

class _PredictionsDuelSectionState
    extends ConsumerState<PredictionsDuelSection> {
  /// A folha aberta não encosta na barra do topo.
  static const double _sheetGap = 11;

  /// Nulos até os jogos e o palpite salvo chegarem.
  DuelSectionDraft? _draft;
  PredictionDuelSession? _session;

  /// Correndo entre um palpite novo e o avanço do palco.
  Timer? _advance;
  String? _advancingFrom;

  /// O que a lista "Ver os N" mostra. Nulo com ela fechada.
  ValueNotifier<PredictionDuelQueueList>? _openQueue;

  /// Falso com a seção montada fora da vista, atrás do Ranking ou de outra aba
  /// do Focus: o palco não anda sozinho e a folha sai da árvore, senão aberta
  /// ela tomaria o voltar da tela que está na frente.
  bool _isInView = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isInView = Visibility.of(context);
    if (!_isInView) _cancelAdvance();
  }

  @override
  void dispose() {
    _advance?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sourceAsync = ref.watch(
      predictionDuelSourceProvider(widget.tournamentId),
    );
    final entryAsync = ref.watch(
      myTournamentPredictionEntryProvider(widget.tournamentId),
    );
    final source = sourceAsync.valueOrNull;
    if (source == null) {
      return sourceAsync.hasError ? _failure() : _skeleton();
    }
    // Só a primeira leitura: a ordem da fila depende dela, e o rascunho do
    // aparelho é a verdade daí em diante.
    if (_draft == null && entryAsync.isLoading && !entryAsync.hasValue) {
      return _skeleton();
    }
    final picks = (_draft ??= _newDraft(entryAsync.valueOrNull?.picks)).picks;
    final session = _session =
        _session?.synced(source, picks) ??
        PredictionDuelSession.start(source, picks);
    final view = buildPredictionDuelView(
      source: source,
      picks: picks,
      session: session,
    );
    _refreshOpenQueue(view.queueList);
    return _sections(context, source, view);
  }

  Widget _sections(
    BuildContext context,
    PredictionDuelSource source,
    PredictionDuelView view,
  ) => Stack(
    fit: StackFit.expand,
    children: [
      DuelStage(
        view: view,
        sport: source.tournament?.sport ?? '',
        topInset: widget.topInset,
        bottomInset: DuelResultsSheet.peekHeight(context) + widget.bottomInset,
        actions: DuelStageActions(
          onPick: _pick,
          onGoTo: _goTo,
          onNext: () => _move((session, s, p) => session.next(s, p)),
          onBack: () => _move((session, s, p) => session.previous(s, p)),
          onFinish: () => _move((session, s, p) => session.cheer(s, p)),
          onOpenQueue: () => unawaited(_showQueue(view.queueList)),
          onOpenRules: _showRules,
          onLockedTap: _warnLocked,
        ),
      ),
      if (_isInView)
        DuelResultsSheet(
          results: view.results,
          topInset: widget.topInset + _sheetGap,
          bottomInset: widget.bottomInset,
          onOpenRanking: widget.onOpenRanking,
          onChangePick: _goTo,
          // Sem jogo e sem resultado, o recado do palco é tudo o que há.
          startExpanded: view.games.isEmpty && !view.results.isEmpty,
        ),
    ],
  );

  Widget _skeleton() => DuelSectionSkeleton(
    topInset: widget.topInset,
    bottomInset: widget.bottomInset,
  );

  Widget _failure() => RankingSectionMessage(
    message: 'Não foi possível carregar as partidas do torneio.',
    actionLabel: 'Tentar de novo',
    onAction: () =>
        ref.invalidate(tournamentMatchCardsProvider(widget.tournamentId)),
    topInset: widget.topInset,
    bottomInset: widget.bottomInset,
  );

  // Palco

  PredictionDuelSource? get _source =>
      ref.read(predictionDuelSourceProvider(widget.tournamentId)).valueOrNull;

  /// Toda navegação do atleta cancela o avanço que estava por vir.
  void _move(
    PredictionDuelSession Function(
      PredictionDuelSession session,
      PredictionDuelSource source,
      Map<String, String> picks,
    )
    transition,
  ) {
    _cancelAdvance();
    if (!mounted) return;
    final (source, draft, session) = (_source, _draft, _session);
    if (source == null || draft == null || session == null) return;
    setState(() => _session = transition(session, source, draft.picks));
  }

  void _goTo(String matchId) => _move((session, s, p) {
    return session.goTo(s, p, matchId);
  });

  void _cancelAdvance() {
    _advance?.cancel();
    _advance = null;
    _advancingFrom = null;
  }

  void _advanceSoon(String matchId) {
    _advancingFrom = matchId;
    _advance = Timer(
      PredictionsDuelSection.advanceDelay,
      () => _move(
        (session, s, p) =>
            session.advancedAfterPick(s, p, pickedMatchId: matchId),
      ),
    );
  }

  Future<void> _showQueue(PredictionDuelQueueList list) async {
    _cancelAdvance();
    final queue = ValueNotifier(list);
    _openQueue = queue;
    await showDuelQueueSheet(
      context,
      list: queue,
      onCategory: (id) =>
          _move((session, s, p) => session.filteredBy(s, p, id)),
      onGame: _goTo,
    );
    if (_openQueue == queue) _openQueue = null;
  }

  /// A lista está noutra rota: avisá-la no meio deste build a remontaria fora
  /// de hora.
  void _refreshOpenQueue(PredictionDuelQueueList list) {
    final queue = _openQueue;
    if (queue == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => queue.value = list);
  }

  void _showRules() {
    _cancelAdvance();
    unawaited(showPredictionRulesSheet(context));
  }

  // Palpite

  DuelSectionDraft _newDraft(Map<String, String>? saved) => DuelSectionDraft(
    saved: saved ?? const {},
    onSaved: _onSaved,
    onRefused: _onRefused,
  );

  void _pick(String matchId, PredictionDuelSide side) {
    final (source, draft) = (_source, _draft);
    final match = source?.cardsById[matchId]?.match;
    if (source == null || draft == null || match == null) return;
    if (!canPredictMatch(match)) return _warnLocked();
    final teamId = switch (side) {
      PredictionDuelSide.a => match.teamAId,
      PredictionDuelSide.b => match.teamBId,
    };
    // Tocar no lado que já está marcado não grava de novo.
    if (duelPickOf(match, draft.picks) == side) return;
    if (_viewerId.isEmpty) {
      return _showSnack('Faça login para enviar seus palpites.');
    }

    // Trocar um palpite antigo não anda; mudar de ideia no mesmo instante, sim.
    final isNew =
        duelPickOf(match, draft.picks) == null || _advancingFrom == matchId;
    _cancelAdvance();
    // Lido aqui: a fila continua gravando depois de a tela fechar.
    final repository = ref.read(tournamentPredictionsRepositoryProvider);
    final tournamentId = widget.tournamentId;
    setState(
      () => draft.choose(
        matchId: matchId,
        teamId: teamId,
        matches: [for (final card in source.cards) card.match],
        submit: (picks, championPick) => repository.submitPrediction(
          tournamentId: tournamentId,
          picks: picks,
          championPick: championPick,
        ),
      ),
    );
    final isAnyMissing = source.openCards.any(
      (card) => isDuelMissing(card, draft.picks),
    );
    if (isNew && isAnyMissing) _advanceSoon(matchId);
  }

  String get _viewerId =>
      ref.read(firebaseAuthProvider).currentUser?.uid.trim() ?? '';

  void _onSaved() {
    if (!mounted) return;
    _enterRanking();
    widget.onSaved();
  }

  /// O primeiro palpite põe o atleta no ranking. Os seguintes não mudam a
  /// posição dele, e reler todos os palpites do torneio a cada toque sairia
  /// caro: a página relê ao abrir o Ranking.
  void _enterRanking() {
    final board = tournamentPredictionLeaderboardProvider(widget.tournamentId);
    final entries = ref.read(board).valueOrNull ?? const [];
    if (entries.any((entry) => entry.userId == _viewerId)) return;
    ref.invalidate(board);
  }

  void _onRefused(String matchId, Object error) {
    if (!mounted) return;
    if (_advancingFrom == matchId) _cancelAdvance();
    setState(() {});
    _showSnack(duelSaveFailureMessage(error));
  }

  void _warnLocked() => _showSnack('O palpite travou quando o jogo começou.');

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
