import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/formatting/app_date_format.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../athlete/domain/agenda/agenda_pass_actions.dart';
import '../../athlete/domain/agenda/athlete_agenda_logic.dart';
import '../../athlete/presentation/widgets/agenda_pass/agenda_pass_action_runner.dart';
import '../../professor_links/application/professor_links_providers.dart';
import '../application/athlete_training_providers.dart';
import '../domain/class_presence.dart';
import '../domain/makeup_stack.dart';
import '../infrastructure/class_presence_repository.dart';
import 'widgets/makeup/makeup_button.dart';
import 'widgets/makeup/makeup_frame.dart';
import 'widgets/makeup/makeup_look.dart';
import 'widgets/makeup/makeup_picker.dart';
import 'widgets/makeup/makeup_receipt_view.dart';
import 'widgets/makeup/makeup_scroll.dart';
import 'widgets/makeup/makeup_states.dart';

/// T7 · Escolher reposição, no desenho "Turmas": uma pilha de cartões, um por
/// turma do mesmo nível na mesma arena, sobre o vale do crédito. Lotada =
/// entrar na fila da turma.
class AthleteTrainingMakeupPage extends ConsumerStatefulWidget {
  const AthleteTrainingMakeupPage({super.key, this.creditId});

  /// Crédito a usar; sem ele, o que vence primeiro.
  final String? creditId;

  @override
  ConsumerState<AthleteTrainingMakeupPage> createState() =>
      _AthleteTrainingMakeupPageState();
}

class _AthleteTrainingMakeupPageState
    extends ConsumerState<AthleteTrainingMakeupPage> {
  String? _creditId;

  /// A aula escolhida (`sessionId`); `null` = a sugerida.
  String? _selected;
  bool _isSending = false;
  String? _error;

  /// As turmas em cuja fila entrou nesta tela.
  Set<String> _waiting = const {};

  /// A reposição marcada: a tela vira o comprovante.
  MakeupReceipt? _receipt;

  String? get _wantedCredit => _creditId ?? widget.creditId;

  /// O crédito pedido; sem pedido, o que vence primeiro. Um pedido que sumiu
  /// não vira outro calado: pode ser de outra arena.
  ClassMakeupCredit? _creditOf(List<ClassMakeupCredit> credits) {
    final wanted = _wantedCredit;
    return wanted == null
        ? credits.firstOrNull
        : credits.where((c) => c.creditId == wanted).firstOrNull;
  }

  void _pick(ClassMakeupOption option) {
    // Um arrasto pode terminar com a resposta a caminho.
    if (_isSending) return;
    setState(() {
      _selected = option.sessionId;
      _error = null;
    });
  }

  void _pickCredit(String id) {
    if (_isSending) return;
    setState(() {
      _creditId = id;
      _selected = null;
      _error = null;
    });
  }

  Future<void> _book(
    ClassMakeupCredit credit,
    ClassMakeupOption lesson,
    List<ClassMakeupCredit> credits,
  ) => _send(credit, lesson, () async {
    final container = ProviderScope.containerOf(context, listen: false);
    await ref
        .read(classPresenceRepositoryProvider)
        .bookMakeup(creditId: credit.creditId, sessionId: lesson.sessionId);
    refreshAthleteClassPresenceIn(container);
    if (!mounted) return;
    setState(
      () => _receipt = MakeupReceipt(
        credit: credit,
        lesson: lesson,
        remaining: [
          for (final c in credits)
            if (c.creditId != credit.creditId) c,
        ],
      ),
    );
    _announce('Reposição marcada: ${makeupOptionWhen(lesson)}.');
  });

  Future<void> _joinQueue(ClassMakeupCredit credit, ClassMakeupOption lesson) =>
      _send(credit, lesson, () async {
        await ref
            .read(classPresenceRepositoryProvider)
            .joinWaitlist(creditId: credit.creditId, classId: lesson.classId);
        if (!mounted) return;
        setState(() => _waiting = {..._waiting, lesson.classId});
        ref.invalidate(athleteClassMakeupOptionsProvider(credit.creditId));
        _announce('Você entrou na fila. A arena avisa quando abrir vaga.');
      });

  /// Trava a tela durante [action] e mostra a falha junto do botão.
  Future<void> _send(
    ClassMakeupCredit credit,
    ClassMakeupOption lesson,
    Future<void> Function() action,
  ) async {
    if (_isSending) return;
    setState(() {
      _isSending = true;
      _error = null;
      // As vagas podem mudar no caminho; a escolha, não.
      _creditId = credit.creditId;
      _selected = lesson.sessionId;
    });
    try {
      await action();
    } on ClassPresenceException catch (e) {
      _fail(credit, makeupBookingError(e.message));
    } on Exception catch (e) {
      _fail(
        credit,
        friendlyErrorMessage(
          e,
          action: lesson.full
              ? 'Não foi possível entrar na fila'
              : 'Não foi possível marcar a reposição',
          logReason: 'training_makeup',
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _fail(ClassMakeupCredit credit, String message) {
    if (!mounted) return;
    setState(() => _error = message);
    // A vaga pode ter acabado, ou a resposta se perdeu com a aula já marcada:
    // turmas, créditos e agenda voltam do servidor.
    refreshAthleteClassPresence(ref);
    ref.invalidate(athleteClassMakeupOptionsProvider(credit.creditId));
  }

  void _reload(ClassMakeupCredit credit) {
    ref.invalidate(athleteClassCreditsLoadProvider);
    ref.invalidate(athleteClassMakeupOptionsProvider(credit.creditId));
  }

  void _announce(String text) => unawaited(
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.of(context),
    ),
  );

  /// O `pop` do roteador não passa pelo `PopScope`; a trava é aqui também.
  void _back() {
    if (!_isSending) popOrGo(context, AppRoutes.athleteTrainingClasses);
  }

  /// Volta para "Minhas aulas" se veio de lá; senão, abre no lugar desta.
  void _openMyClasses() {
    final router = GoRouter.of(context);
    final matches = router.routerDelegate.currentConfiguration.matches;
    final isBehind =
        matches.length > 1 &&
        matches[matches.length - 2].matchedLocation ==
            AppRoutes.athleteTrainingClasses;
    if (isBehind) {
      // O detalhe da aula abre por cima de Minhas aulas sem o roteador saber:
      // fecha tudo até a página dela.
      final here = ModalRoute.of(context);
      Navigator.of(
        context,
      ).popUntil((route) => route != here && route.settings is Page);
      return;
    }
    unawaited(
      router.pushReplacementNamed(AppRouteNames.athleteTrainingClasses),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isSending,
    child: switch (_receipt) {
      final receipt? => _receiptFrame(receipt),
      null => _pickingFrame(),
    },
  );

  Widget _receiptFrame(MakeupReceipt receipt) {
    final item = mapClassEntryToAgendaItem(receipt.entry);
    VoidCallback? shortcut(AgendaPassActionKind kind, {required bool isOn}) =>
        item == null || !isOn
        ? null
        : () => unawaited(runAgendaPassAction(context, ref, item, kind));
    return MakeupFrame(
      title: null,
      onBack: _back,
      body: MakeupReceiptView(receipt: receipt),
      footer: MakeupReceiptFooter(
        onDirections: shortcut(
          AgendaPassActionKind.directions,
          isOn: item != null && agendaItemHasVenue(item),
        ),
        onCalendar: shortcut(
          AgendaPassActionKind.addToCalendar,
          isOn: item != null && agendaItemCalendarUrl(item) != null,
        ),
        onMyClasses: _openMyClasses,
      ),
    );
  }

  Widget _pickingFrame() {
    final loaded = ref.watch(athleteClassCreditsLoadProvider);
    final credits = loaded.valueOrNull;
    if (credits == null) {
      return loaded.hasError && !loaded.isLoading
          ? _failed(
              loaded.error,
              'Não foi possível carregar seus créditos.',
              () => ref.invalidate(athleteClassCreditsLoadProvider),
            )
          : _still(const MakeupLoadingPile());
    }
    final credit = _creditOf(credits);
    if (credit == null) {
      return _wantedCredit == null
          ? _still(const MakeupNoCredit(), action: MakeupAction.myClasses)
          : _goneFrame(credits.firstOrNull);
    }
    return _optionsFrame(credits, credit);
  }

  Widget _optionsFrame(
    List<ClassMakeupCredit> credits,
    ClassMakeupCredit credit,
  ) {
    final provider = athleteClassMakeupOptionsProvider(credit.creditId);
    final loaded = ref.watch(provider);
    final options = loaded.valueOrNull;
    if (options == null) {
      return loaded.hasError && !loaded.isLoading
          ? _voucherFrame(
              credits,
              credit,
              key: const Key('training-makeup-failed'),
              title: _failureText(
                loaded.error,
                'Não foi possível carregar as turmas.',
              ),
              action: MakeupAction.retry,
              onTap: () => _reload(credit),
            )
          : _still(const MakeupLoadingPile());
    }
    if (options.isEmpty) {
      return _voucherFrame(
        credits,
        credit,
        key: const Key('training-makeup-empty'),
        title: 'Nenhuma turma do seu nível com aula até o crédito vencer.',
        detail: 'Fale com a arena.',
        action: MakeupAction.myClasses,
        onTap: _openMyClasses,
      );
    }
    return _pileFrame(credits, credit, options);
  }

  Widget _pileFrame(
    List<ClassMakeupCredit> credits,
    ClassMakeupCredit credit,
    List<ClassMakeupOption> options,
  ) {
    final stack = buildMakeupStack(options);
    final suggested = suggestedMakeup(options);
    final chosen = options.where((o) => o.sessionId == _selected).firstOrNull;
    // Tudo lotado: a primeira turma abre pronta para a fila.
    final picked = chosen ?? suggested ?? stack.first.entryLesson;
    final hasPick = chosen != null || _selected == null;
    final action = hasPick
        ? buildMakeupAction(
            picked,
            suggested: suggested,
            isWaiting: _waiting.contains(picked.classId),
          )
        : MakeupAction.pickAgain(picked);
    return MakeupFrame(
      onBack: _back,
      body: MakeupPicker(
        credits: credits,
        credit: credit,
        stack: stack,
        picked: picked,
        hasPick: hasPick,
        waiting: _waiting,
        today: calendarDateKey(ref.watch(professorLinksClockProvider)()),
        isLocked: _isSending,
        onCredit: _pickCredit,
        onPick: _pick,
      ),
      footer: _footer(action, () => _run(action, credits, credit, picked)),
    );
  }

  void _run(
    MakeupAction action,
    List<ClassMakeupCredit> credits,
    ClassMakeupCredit credit,
    ClassMakeupOption picked,
  ) {
    switch (action.kind) {
      case MakeupActionKind.book:
        unawaited(_book(credit, picked, credits));
      case MakeupActionKind.joinQueue:
        unawaited(_joinQueue(credit, picked));
      case MakeupActionKind.pickOther:
        // De volta à sugerida.
        setState(() {
          _selected = null;
          _error = null;
        });
      case MakeupActionKind.myClasses:
        _openMyClasses();
      case MakeupActionKind.retry:
        _reload(credit);
    }
  }

  /// O vale com um recado no lugar da pilha; com outro crédito, dá para trocar.
  Widget _voucherFrame(
    List<ClassMakeupCredit> credits,
    ClassMakeupCredit credit, {
    required Key key,
    required String title,
    required MakeupAction action,
    required VoidCallback onTap,
    String? detail,
  }) => MakeupFrame(
    onBack: _back,
    body: MakeupEmptyView(
      key: key,
      credits: credits,
      credit: credit,
      today: calendarDateKey(ref.watch(professorLinksClockProvider)()),
      onCredit: _pickCredit,
      title: title,
      detail: detail,
    ),
    footer: _footer(action, onTap),
  );

  /// O crédito pedido já não existe: usado, vencido ou gasto por uma resposta
  /// que se perdeu.
  Widget _goneFrame(ClassMakeupCredit? other) => _still(
    const MakeupBlankCard(
      key: Key('training-makeup-gone'),
      title: 'Este crédito já foi usado ou venceu.',
      detail: 'Veja em Minhas aulas se a reposição está marcada.',
    ),
    action: other == null ? MakeupAction.myClasses : MakeupAction.otherCredit,
    onTap: other == null ? null : () => _pickCredit(other.creditId),
  );

  Widget _failed(Object? error, String fallback, VoidCallback onRetry) =>
      _still(
        MakeupBlankCard(
          key: const Key('training-makeup-failed'),
          title: _failureText(error, fallback),
        ),
        action: MakeupAction.retry,
        onTap: onRetry,
      );

  static String _failureText(Object? error, String fallback) =>
      error is ClassPresenceException ? error.message : fallback;

  /// Uma tela sem escolha: só o recado e, se houver, uma saída.
  Widget _still(Widget child, {MakeupAction? action, VoidCallback? onTap}) =>
      MakeupFrame(
        onBack: _back,
        body: MakeupScroll(
          padding: const EdgeInsets.fromLTRB(
            MakeupLook.margin,
            8,
            MakeupLook.margin,
            0,
          ),
          child: child,
        ),
        footer: action == null
            ? null
            : _footer(action, onTap ?? _openMyClasses),
      );

  Widget _footer(MakeupAction action, VoidCallback onTap) {
    final error = _error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          MakeupErrorBand(error),
          const SizedBox(height: 10),
        ],
        MakeupButton(
          key: const Key('training-makeup-submit'),
          action: action,
          isBusy: _isSending,
          onTap: onTap,
        ),
      ],
    );
  }
}
