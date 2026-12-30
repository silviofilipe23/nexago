import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/time/nexago_event_timezone.dart';
import '../../athlete/domain/agenda/athlete_agenda_providers.dart';
import '../../athlete/domain/agenda/class_story.dart' show classStoryInitials;
import '../../professor_links/application/professor_links_providers.dart';
import '../application/athlete_training_providers.dart';
import '../application/class_going_outbox.dart';
import '../domain/athlete_training.dart';
import '../domain/class_wallet.dart';
import '../infrastructure/class_presence_repository.dart';
import 'widgets/class_presence_widgets.dart';
import 'widgets/training_widgets.dart';
import 'widgets/wallet/wallet_chrome.dart';
import 'widgets/wallet/wallet_filter_sheet.dart';
import 'widgets/wallet/wallet_history.dart';
import 'widgets/wallet/wallet_list.dart';
import 'widgets/wallet/wallet_look.dart';
import 'widgets/wallet/wallet_metrics.dart';
import 'widgets/wallet/wallet_pile.dart';
import 'widgets/wallet/wallet_states.dart';
import 'widgets/wallet/wallet_stub.dart';

/// T3 · Minhas aulas — uma carteira de ingressos: a próxima aula à frente, com
/// "Vou / Não vou" e check-in no canhoto; as outras atrás, numa pilha ou em
/// lista. O histórico vira cartelas carimbadas, um mês de cada vez.
///
/// Turmas, particulares e centros juntos, com filtro por professor.
class AthleteTrainingClassesPage extends ConsumerStatefulWidget {
  const AthleteTrainingClassesPage({super.key});

  @override
  ConsumerState<AthleteTrainingClassesPage> createState() =>
      _AthleteTrainingClassesPageState();
}

class _AthleteTrainingClassesPageState
    extends ConsumerState<AthleteTrainingClassesPage>
    with WidgetsBindingObserver {
  late final ClassGoingOutbox _outbox;

  /// Lido na primeira resposta: a que sobra segue com a tela já fechada.
  late final _repository = ref.read(classPresenceRepositoryProvider);
  late final Timer _tick;
  ScaffoldMessengerState? _messenger;
  Timer? _noticeTimer;
  WalletNotice? _notice;

  /// A falha que espera o "Desfazer" de outra aula sair da tela.
  String? _waitingError;
  bool _wasHidden = false;

  bool _isHistory = false;
  bool _isOpen = false;
  String? _professor;

  /// O ingresso à frente. Guardado pelo id: a pilha muda quando uma aula passa.
  String? _frontId;
  String? _changingId;

  /// A contagem regressiva e a abertura do check-in andam com a tela aberta.
  static const Duration _tickEvery = Duration(seconds: 20);
  static const Duration _errorFor = Duration(seconds: 5);

  /// Com leitor de tela, chegar até o "Desfazer" leva mais tempo.
  static const Duration _holdSpoken = Duration(seconds: 20);

  static const double _maxWidth = 460;
  static const double _tabletHeight = 1000;
  static const double _columnHeight = 860;
  static const double _dockGap = 10;
  static const double _veil = 28;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final container = ProviderScope.containerOf(context, listen: false);
    _outbox = ClassGoingOutbox(
      send: (id) => _repository.respond(sessionId: id, going: true),
      refresh: () => _refresh(container),
      onFailure: _onFailure,
    )..addListener(_onOutbox);
    // Refaz a conta com a hora de agora, sem ir ao servidor: a aula que
    // acabou passa para o histórico.
    _tick = Timer.periodic(
      _tickEvery,
      (_) =>
          setState(() => ref.invalidate(athleteTrainingsWithHistoryProvider)),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed when _wasHidden:
        _wasHidden = false;
        refreshAthleteClassPresence(ref);
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _wasHidden = true;
        // O sistema pode encerrar o app em segundo plano: a resposta vai já.
        unawaited(_outbox.flush());
      // `inactive` é só a central de notificações por cima.
      case _:
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick.cancel();
    _noticeTimer?.cancel();
    final error = _waitingError;
    final messenger = _messenger;
    if (error != null && messenger != null) {
      scheduleMicrotask(
        () => messenger.mounted
            ? messenger.showSnackBar(SnackBar(content: Text(error)))
            : null,
      );
    }
    _outbox
      ..removeListener(_onOutbox)
      ..close();
    super.dispose();
  }

  // ── respostas ────────────────────────────────────────────────────────────

  Future<void> _refresh(ProviderContainer container) async {
    final before = mounted ? ref.read(myClassAgendaProvider).valueOrNull : null;
    refreshAthleteClassPresenceIn(container);
    if (!mounted) return;
    final after = await ref.read(myClassAgendaProvider.future);
    // A mesma lista de volta: a agenda não veio (ver myClassAgendaProvider).
    if (identical(before, after)) throw Exception('agenda não recarregou');
  }

  void _onOutbox() {
    // Passou o tempo de desfazer: o aviso sai junto.
    if (!_outbox.canUndo && _notice?.onUndo != null) _notice = null;
    final error = _waitingError;
    if (error != null && !_outbox.canUndo) {
      _waitingError = null;
      _showError(error);
    }
    setState(() {});
  }

  void _onFailure(String message, int failed, int total) {
    final text = total == 1
        ? message
        : '$failed de $total presenças não foram confirmadas. $message';
    if (!mounted) {
      _messenger?.showSnackBar(SnackBar(content: Text(text)));
      return;
    }
    if (_outbox.canUndo) {
      _waitingError = text;
    } else {
      _showError(text);
    }
  }

  void _showError(String text) {
    _noticeTimer?.cancel();
    setState(() => _notice = WalletNotice(text));
    _noticeTimer = Timer(_errorFor, () => setState(() => _notice = null));
  }

  void _going(List<WalletTicket> tickets) {
    HapticFeedback.mediumImpact();
    _repository;
    _noticeTimer?.cancel();
    _changingId = null;
    _outbox.add(
      [for (final t in tickets) t.id],
      hold: MediaQuery.accessibleNavigationOf(context)
          ? _holdSpoken
          : ClassGoingOutbox.defaultHold,
    );
    setState(
      () => _notice = WalletNotice(
        tickets.length == 1
            ? 'Presença confirmada'
            : '${tickets.length} presenças confirmadas',
        onUndo: _outbox.undo,
      ),
    );
  }

  Future<void> _notGoing(WalletTicket ticket) async {
    // Um "Vou" ainda esperando chegaria depois do "Não vou" e o desfaria: a
    // folha abre já, e só o envio dela espera.
    await showTrainingNotGoingSheet(
      context,
      ticket.training,
      after: _outbox.flush(),
    );
    if (!mounted) return;
    _outbox.forget(ticket.id);
    setState(() => _changingId = null);
  }

  void _leaveTo(VoidCallback open) {
    unawaited(_outbox.flush());
    open();
  }

  late final _actions = WalletActions(
    onGoing: (t) => _going([t]),
    onNotGoing: _notGoing,
    onChange: (t) => setState(() => _changingId = t.id),
    onCheckIn: (t) => _leaveTo(() => openTrainingCheckIn(context, t.training)),
    onMakeup: (t) =>
        _leaveTo(() => openTrainingMakeup(context, creditId: t.creditId)),
    onOpen: (t) => _open(t.training),
  );

  void _open(TrainingSession t) => _leaveTo(() => openTraining(context, t));

  // ── navegação dentro da tela ─────────────────────────────────────────────

  void _bringToFront(String id) => setState(() {
    _frontId = id;
    _changingId = null;
    _isOpen = false;
  });

  Future<void> _filter(
    List<TrainingSession> all,
    List<TrainingSession> counted,
  ) async {
    final choice = await showWalletFilterSheet(
      context,
      all: all,
      counted: counted,
      selected: _professor,
    );
    if (choice != null && mounted) _setProfessor(choice.name);
  }

  void _setProfessor(String? name) => setState(() {
    _professor = name;
    _frontId = null;
    _changingId = null;
  });

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(professorLinksClockProvider)();
    final loaded = ref.watch(athleteTrainingsWithHistoryProvider);
    final credits = ref.watch(athleteClassCreditsProvider).valueOrNull;
    final historyLoaded = ref.watch(athleteTrainingClassHistoryProvider);
    final all = loaded == null ? null : applyGoing(loaded, _outbox.going, now);
    final upcoming = all == null
        ? const <TrainingSession>[]
        : upcomingTrainings(all, now);
    final past = all == null
        ? const <TrainingSession>[]
        : pastTrainings(all, now);
    bool matches(TrainingSession t) => trainingMatchesProfessor(t, _professor);
    final tickets = [
      for (final t in upcoming.where(matches))
        buildWalletTicket(t, now: now, credits: credits ?? const []),
    ];
    final history = buildWalletHistory(
      past.where(matches).toList(),
      monthsOf: past,
      now: now,
    );
    // Se o histórico falhar, ficam as aulas que já vieram com a agenda.
    final isHistoryLoading = historyLoaded.isLoading && !historyLoaded.hasValue;
    final isLoading = all == null || _isHistory && isHistoryLoading;
    final front = tickets.indexWhere((t) => t.id == _frontId);
    final index = math.max(0, front);
    final showsPile = !isLoading && !_isHistory && tickets.isNotEmpty;
    final todayKey = nexagoEventDayKey(now);
    final names = trainingProfessorFirstNames(all ?? const []);

    return _frame(
      header: (notice) => WalletHeader(
        subtitle: isLoading
            ? 'Carregando'
            : _isHistory
            ? _historySubtitle(history)
            : _upcomingSubtitle(tickets, index),
        onBack: () => popOrGo(context, AppRoutes.athleteTrainings),
        returnLabel: tickets.isEmpty
            ? null
            : walletDay(tickets.first.training.dateKey, todayKey),
        onReturn: showsPile && !_isOpen && index > 0
            ? () => _bringToFront(tickets.first.id)
            : null,
        filterInitials: switch (_professor) {
          final name? => classStoryInitials(walletProfessorName(all!, name)),
          null => null,
        },
        filterName: _professor,
        onFilter: names.length > 1
            ? () => _filter(all!, _isHistory ? past : upcoming)
            : null,
        notice: notice,
      ),
      dock: WalletDock(
        isHistory: _isHistory,
        onHistory: (on) => setState(() => _isHistory = on),
        isOpen: _isOpen,
        onToggleOpen: showsPile
            ? () => setState(() => _isOpen = !_isOpen)
            : null,
      ),
      showsUndoInHeader: showsPile && !_isOpen,
      body: (bottom) {
        if (isLoading) return _aboveDock(bottom, const WalletSkeleton());
        if (_isHistory) {
          return past.isEmpty
              ? WalletHistoryEmpty(bottom: bottom)
              : WalletHistoryView(
                  history: history,
                  professor: _professor,
                  bottom: bottom,
                  onOpen: _open,
                );
        }
        if (tickets.isEmpty) {
          return _aboveDock(
            bottom,
            WalletEmpty(
              last: past.firstOrNull,
              professor: _professor,
              onHistory: () => setState(() => _isHistory = true),
              onClearFilter: () => _setProfessor(null),
            ),
          );
        }
        if (_isOpen) {
          return WalletList(
            weeks: buildWalletWeeks(tickets, todayKey),
            todayKey: todayKey,
            bottom: bottom + _veil,
            actions: _actions,
            onFront: (t) => _bringToFront(t.id),
            onGoingAll: _going,
          );
        }
        return _aboveDock(
          bottom,
          LayoutBuilder(
            builder: (context, box) => WalletPile(
              tickets: tickets,
              index: index,
              changingId: _changingId,
              now: now,
              todayKey: todayKey,
              metrics: WalletMetrics.of(
                context,
                height: box.maxHeight,
                tickets: tickets,
              ),
              actions: _actions,
              onIndex: (i) => _bringToFront(tickets[i].id),
              onOpenAll: () => setState(() => _isOpen = true),
            ),
          ),
        );
      },
    );
  }

  static Widget _aboveDock(double bottom, Widget child) => Padding(
    padding: EdgeInsets.only(bottom: bottom),
    child: child,
  );

  /// O título em cima, as abas no polegar e o conteúdo passando por baixo
  /// delas. No tablet, a mesma coluna do celular, no meio.
  Widget _frame({
    required Widget Function(WalletNotice? notice) header,
    required Widget dock,
    required bool showsUndoInHeader,
    required Widget Function(double bottom) body,
  }) {
    final colors = context.themeColors;
    final safe = MediaQuery.paddingOf(context);
    final height = MediaQuery.sizeOf(context).height;
    final spare = height > _tabletHeight ? (height - _columnHeight) / 2 : 0.0;
    final notice = _notice;
    final isInHeader = showsUndoInHeader && notice?.onUndo != null;
    final foot = safe.bottom + _dockGap + spare;
    final bottom = foot + WalletDock.heightOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: colors.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: NexaReadableInset(
          maxWidth: _maxWidth,
          builder: (context, inset) => Padding(
            padding: EdgeInsets.fromLTRB(
              inset + safe.left,
              safe.top + spare,
              inset + safe.right,
              0,
            ),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              removeLeft: true,
              removeRight: true,
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: WalletHeader.heightOf(context),
                        child: header(isInHeader ? notice : null),
                      ),
                      Expanded(child: body(bottom)),
                    ],
                  ),
                  if (_isOpen || _isHistory)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: bottom + _veil,
                      child: _Veil(color: colors.canvas),
                    ),
                  Positioned(
                    left: WalletLook.margin,
                    right: WalletLook.margin,
                    bottom: foot,
                    child: dock,
                  ),
                  if (notice != null && !isInHeader)
                    Positioned(
                      left: WalletLook.margin,
                      right: WalletLook.margin,
                      bottom: bottom + 12,
                      child: WalletNoticeBar(notice: notice),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "3 próximas · 2 a confirmar"; na pilha, fora da primeira, "2 de 3".
  String _upcomingSubtitle(List<WalletTicket> tickets, int index) {
    final n = tickets.length;
    final name = _professor;
    if (n == 0) return 'Nenhuma aula marcada';
    if (!_isOpen && index > 0) return '${index + 1} de $n';
    final count = '$n ${n == 1 ? 'próxima' : 'próximas'}';
    if (name != null) return 'Com $name · $count';
    final awaiting = tickets
        .where((t) => t.phase == WalletPhase.awaiting)
        .length;
    return awaiting == 0 ? count : '$count · $awaiting a confirmar';
  }

  /// "57 aulas em 6 meses".
  String _historySubtitle(WalletHistory history) {
    final n = history.total;
    final name = _professor;
    final count = n == 0 ? 'nenhuma aula' : '$n ${n == 1 ? 'aula' : 'aulas'}';
    if (name != null) return 'Com $name · $count';
    final months = history.months.length;
    return n == 0
        ? count
        : '$count em $months ${months == 1 ? 'mês' : 'meses'}';
  }
}

/// O que rola some antes de chegar às abas.
class _Veil extends StatelessWidget {
  const _Veil({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.6],
          colors: [color.withValues(alpha: 0), color],
        ),
      ),
    ),
  );
}
