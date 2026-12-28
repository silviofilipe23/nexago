import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/links/open_external_url.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/time/nexago_event_timezone.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../arenas/domain/arena_booking_success_actions.dart';
import '../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale;
import '../../athlete_training/application/athlete_training_providers.dart';
import '../application/class_directory_providers.dart';
import '../domain/class_directory.dart';
import '../domain/class_trial.dart';
import '../domain/class_trial_sheet.dart';
import '../infrastructure/class_directory_repository.dart';
import 'class_provider_detail_page.dart' show classDirectoryContactMessage;
import 'widgets/imersiva/class_look.dart';
import 'widgets/trial_sheet/trial_booked.dart';
import 'widgets/trial_sheet/trial_card_type.dart';
import 'widgets/trial_sheet/trial_dock.dart';
import 'widgets/trial_sheet/trial_error_band.dart';
import 'widgets/trial_sheet/trial_info_lines.dart';
import 'widgets/trial_sheet/trial_message_body.dart';
import 'widgets/trial_sheet/trial_sheet_body.dart';
import 'widgets/trial_sheet/trial_sheet_header.dart';
import 'widgets/trial_sheet/trial_sheet_look.dart';
import 'widgets/trial_sheet/trial_sheet_route.dart';
import 'widgets/trial_sheet/trial_stage.dart';
import 'widgets/trial_sheet/trial_week_rail.dart';

/// Abre a folha da experimental sobre o detalhe do local.
Future<void> openClassTrialBooking(
  BuildContext context,
  ClassProviderDetail detail, {
  String? classId,
}) =>
    Navigator.of(context, rootNavigator: true).push(
      TrialSheetRoute<void>(
        still: MediaQuery.disableAnimationsOf(context),
        builder: (_) => ClassTrialBookingPage(detail: detail, classId: classId),
      ),
    );

/// "Agendar experimental": a aula, a régua das semanas e a doca numa folha só,
/// que se transforma na marcada. Arena confirma na hora; CT responde depois.
class ClassTrialBookingPage extends ConsumerStatefulWidget {
  const ClassTrialBookingPage({super.key, required this.detail, this.classId});

  final ClassProviderDetail detail;

  /// Turma escolhida no detalhe: a folha abre nela.
  final String? classId;

  @override
  ConsumerState<ClassTrialBookingPage> createState() =>
      _ClassTrialBookingPageState();
}

/// O que está em curso no servidor; enquanto dura, a folha não fecha.
enum _Busy { none, booking, canceling }

class _ClassTrialBookingPageState extends ConsumerState<ClassTrialBookingPage> {
  static const String _whatsAppFailed = 'Não foi possível abrir o WhatsApp.';
  static const String _cancelFailedText =
      'Não foi possível desmarcar a experimental';
  static const double _daySlide = 28;

  String? _day;
  String? _sessionId;
  _Busy _busy = _Busy.none;

  /// O que sobrou de desmarcar: a aula volta oferecida.
  String? _offeredId;

  /// A última falha, até o atleta escolher outra aula.
  TrialFailure? _failure;
  int _round = 0;

  /// Aulas que falharam e a resposta em que ainda apareciam: somem dela até o
  /// servidor mandar outra. Se ele não mandar, voltam.
  Set<String> _hidden = const {};
  ClassTrialOptions? _hiddenIn;

  /// O que estava na tela ao tocar em Agendar: enquanto salva, a lista que
  /// chegar não troca a aula debaixo do botão.
  ({ClassTrialOptions data, List<ClassTrialOption> options})? _held;

  /// Recém-agendada, até o servidor devolvê-la.
  ClassTrialOption? _justBooked;
  TrialBirth? _birth;

  /// Resposta de antes de desmarcar: ainda traz a marcada, não vale mais.
  ClassTrialOptions? _staleData;
  bool _asking = false;
  String? _cancelError;

  /// De que lado entram as aulas do dia tocado; zero antes do primeiro toque.
  double _from = 0;

  ClassProviderDetail get _detail => widget.detail;
  ({ClassProviderKind kind, String id}) get _key =>
      (kind: _detail.kind, id: _detail.id);
  AutoDisposeFutureProvider<ClassTrialOptions> get _provider =>
      classTrialOptionsProvider(_key);
  bool get _locked => _busy != _Busy.none;

  // ── ações ──────────────────────────────────────────────────────────────

  Future<void> _openUrl(String? url, String failed) async {
    final ok = url != null && await openExternalUrl(url);
    if (!ok && mounted) showAppSnackBar(context, failed, isError: true);
  }

  Future<void> _openWhatsApp(String message) => _openUrl(
        ArenaBookingSuccessActions.buildWhatsAppUrl(
          phone: _detail.contactPhone,
          message: message,
        ),
        _whatsAppFailed,
      );

  VoidCallback? get _onContact => _detail.contactPhone == null
      ? null
      : () => _openWhatsApp(classDirectoryContactMessage(_detail, null));

  void _pickDay(
    List<ClassTrialOption> options,
    TrialChoice choice,
    String day,
    String? level,
  ) {
    final o = trialPickOn(options, day, level);
    if (o == null || day == choice.day) return;
    setState(() {
      _from = day.compareTo(choice.day ?? day) * _daySlide;
      _choose(o);
    });
  }

  void _choose(ClassTrialOption o) {
    _day = o.date;
    _sessionId = o.sessionId;
    _offeredId = null;
    _failure = null;
  }

  Future<void> _submit(
    ClassTrialOptions data,
    List<ClassTrialOption> options,
    TrialChoice choice,
  ) async {
    final o = choice.selected;
    if (o == null || _locked) return;
    if (!data.bookInApp) {
      await _openWhatsApp(classTrialContactMessage(_detail, o));
      return;
    }
    final birth = _birthOf(choice);
    setState(() {
      _busy = _Busy.booking;
      _held = (data: data, options: options);
      _failure = null;
    });
    try {
      await _book(o);
      if (!mounted) return;
      _justBooked = o;
      _birth = birth;
    } on Exception catch (e) {
      if (!mounted) return;
      _hideFailed(o);
      _fail(e, o, 'Não foi possível agendar a experimental');
    } finally {
      _settle();
    }
    ref.invalidate(_provider);
  }

  /// Fim da espera, dê no que der: a folha nunca fica travada.
  void _settle() {
    if (!mounted) return;
    setState(() {
      _busy = _Busy.none;
      _held = null;
    });
  }

  void _fail(Exception e, ClassTrialOption o, String action) {
    _failure = TrialFailure(
      message: _messageOf(e, action),
      option: o,
      unanswered: !_isRefusal(e),
    );
    _round++;
    _day = o.date;
    _sessionId = null;
    _offeredId = null;
  }

  /// Tira a aula da resposta que está na tela, até o servidor mandar outra.
  void _hideFailed(ClassTrialOption o) {
    final shown = ref.read(_provider).valueOrNull;
    _hidden = {if (identical(shown, _hiddenIn)) ..._hidden, o.sessionId};
    _hiddenIn = shown;
  }

  /// Os horários não recarregaram: tenta de novo com as aulas à vista.
  void _retryReload() {
    setState(() => _hidden = const {});
    ref.invalidate(_provider);
  }

  Future<void> _book(ClassTrialOption o) async {
    final repo = ref.read(classDirectoryRepositoryProvider);
    if (_detail.isCenter) {
      await repo.bookCenterTrial(_detail.id, o.sessionId);
      // A experimental do CT entra na agenda pelo `getMyTrainingCenters`.
      if (mounted) refreshAthleteTrainingCenters(ref);
    } else {
      await repo.bookArenaTrial(o.sessionId);
      if (mounted) refreshAthleteClassPresence(ref);
    }
  }

  /// O cartão da marcada cresce de onde estava o curto escolhido.
  TrialBirth? _birthOf(TrialChoice choice) {
    final count = choice.options.length;
    // Com três ou mais eles rolam: não há um lugar certo de onde sair.
    if (count != 2) return null;
    final height = TrialCardType.of(context).compact();
    final index = choice.options.indexWhere((o) => o == choice.selected);
    return (top: index * (height + TrialSheetLook.cardGap), height: height);
  }

  Future<void> _cancel(TrialBooking booking) async {
    if (_locked) return;
    setState(() {
      _busy = _Busy.canceling;
      _cancelError = null;
    });
    try {
      final (:data, :bookingId) = await _pending();
      await ref
          .read(classDirectoryRepositoryProvider)
          .cancelCenterTrial(_detail.id, bookingId);
      if (!mounted) return;
      refreshAthleteTrainingCenters(ref);
      _staleData = data;
      await _reload();
      if (!mounted) return;
      _release(booking.option);
    } on Exception catch (e) {
      if (!mounted) return;
      await _cancelFailed(e, booking.option);
    } finally {
      _asking = false;
      _settle();
    }
  }

  /// Recém-agendada, o número do pedido chega com a lista nova. Se ela falhou
  /// ou veio sem ele, busca outra: o provider guardaria o erro.
  Future<({ClassTrialOptions data, String bookingId})> _pending() async {
    final known = ref.read(_provider);
    final arriving = known.isLoading && !known.hasError;
    if (!arriving && (known.hasError || known.value?.bookingId == null)) {
      ref.invalidate(_provider);
    }
    final data = await ref.read(_provider.future);
    final bookingId = data.bookingId;
    if (bookingId != null) return (data: data, bookingId: bookingId);
    throw const ClassDirectoryException(
      '$_cancelFailedText. Tente de novo em instantes.',
      code: 'unavailable',
    );
  }

  /// Não desmarcou, ou não se sabe: quem diz se ela ainda existe é o servidor.
  Future<void> _cancelFailed(Exception e, ClassTrialOption o) async {
    await _reload();
    if (!mounted) return;
    final now = ref.read(_provider);
    final gone = !now.hasError &&
        trialBookingOf(_detail, now.valueOrNull, justBooked: null) == null;
    if (!gone) {
      _cancelError = _messageOf(e, _cancelFailedText);
      return;
    }
    refreshAthleteTrainingCenters(ref);
    _release(o);
    // Sem resposta, mas saiu: o pedido de desmarcar valeu. Recusado, o centro
    // encerrou antes, e o atleta precisa saber.
    if (_isRefusal(e)) _fail(e, o, _cancelFailedText);
  }

  /// Volta a escolher, com a aula que era a marcada oferecida.
  void _release(ClassTrialOption o) {
    _justBooked = null;
    _birth = null;
    _failure = null;
    _day = o.date;
    _sessionId = null;
    _offeredId = o.sessionId;
  }

  /// Espera a lista nova. Se ela falhar, quem mostra é a própria folha.
  Future<void> _reload() async {
    try {
      ref.invalidate(_provider);
      await ref.read(_provider.future);
    } on Exception catch (_) {
      // O provider guarda o erro, e o corpo da folha vira "Tentar de novo".
    }
  }

  static bool _isRefusal(Exception e) =>
      e is ClassDirectoryException && e.isRefusal;

  static String _messageOf(Exception e, String action) =>
      e is ClassDirectoryException
          ? e.message
          : friendlyErrorMessage(e, action: action, logReason: 'class_trial');

  void _openTrainings() {
    final router = GoRouter.maybeOf(context);
    Navigator.of(context).pop();
    router?.push(AppRoutes.athleteTrainingClasses);
  }

  // ── a folha ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_provider);
    final loaded = async.valueOrNull;
    final data = identical(loaded, _staleData) ? null : loaded;
    final level = ref.watch(athleteClassLevelProvider)?.code;
    final today = nexagoEventDayKey(ref.watch(classDirectoryClockProvider)());
    // Enquanto desmarca, a marcada continua à vista.
    final booking = trialBookingOf(
      _detail,
      _busy == _Busy.canceling ? loaded : data,
      justBooked: _justBooked,
    );
    final colors = context.themeColors;
    final tone = ClassOriginTone.of(_detail.kind, colors);

    return PopScope(
      canPop: !_locked,
      child: SumulaTextScale(
        child: TrialSheetFrame(
          key: const Key('class-trial-booking'),
          glow: booking != null && !booking.pending ? colors.win : tone.base,
          locked: _locked,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TrialSheetHeader(
                detail: _detail,
                title: trialSheetTitle(_detail, booking),
                subtitle: trialSheetSubtitle(_detail),
                tone: tone,
                onClose:
                    _locked ? null : () => Navigator.of(context).maybePop(),
              ),
              Flexible(
                child: booking != null
                    ? _booked(booking, today, level)
                    : data == null
                        ? _waiting(async)
                        : _choosing(async, data, today, level, tone),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(ClassTrialOption? o) => TrialInfoLines(
        place: o == null
            ? (_detail.places.firstOrNull?.address ?? '')
            : trialPlaceLine(_detail, o),
        note: _detail.trial?.note ?? '',
      );

  Widget _waiting(AsyncValue<ClassTrialOptions> async) {
    final error = async.error;
    if (error == null) return TrialSkeletonBody(info: _info(null));
    return TrialLoadErrorBody(
      message: error is ClassDirectoryException
          ? error.message
          : 'Não foi possível carregar os horários.',
      retrying: async.isLoading,
      onRetry: () => ref.invalidate(_provider),
      onContact: _onContact,
    );
  }

  /// A lista nova não veio, e o que está na tela é a antiga. Tentando de novo
  /// ([_retryReload]) continua valendo, até o servidor responder.
  bool _reloadFailed(AsyncValue<ClassTrialOptions> async) =>
      async.hasError && (!async.isLoading || _hidden.isEmpty);

  Widget _choosing(
    AsyncValue<ClassTrialOptions> async,
    ClassTrialOptions loaded,
    String today,
    String? level,
    ClassOriginTone tone,
  ) {
    final failure = _failure;
    final reloadFailed = _reloadFailed(async);
    final hiding = identical(loaded, _hiddenIn) && !reloadFailed;
    final (:data, :options) = _held ??
        (
          data: loaded,
          options: hiding
              ? trialOptionsWithout(loaded.options, _hidden)
              : loaded.options,
        );
    final choice = trialChoice(
      options,
      classId: widget.classId,
      day: _day,
      sessionId: _sessionId,
      offeredId: _offeredId,
      failed: failure?.option,
    );
    if (choice.options.isEmpty) {
      final notice = failure == null
          ? null
          : TrialErrorBand(message: failure.message, detail: failure.detail);
      // Só o servidor diz que não há aula; o filtro daqui, não.
      return hiding && loaded.options.isNotEmpty
          ? TrialSkeletonBody(info: _info(null), notice: notice)
          : TrialEmptyBody(
              today: today,
              tone: tone.base,
              onContact: _onContact,
              notice: notice,
            );
    }
    final saving = _busy == _Busy.booking;
    return TrialSheetBody(
      round: _round,
      stage: (context, {required flowing}) => TrialEnter(
        key: ValueKey(choice.day),
        enabled: _from != 0,
        from: Offset(_from, 0),
        child: TrialStage(
          choice: choice,
          today: today,
          athleteLevel: level,
          tone: tone,
          failure: failure,
          round: _round,
          onRetry: failure != null && reloadFailed ? _retryReload : null,
          retrying: async.isLoading,
          locked: saving,
          flowing: flowing,
          onPick: (o) => setState(() => _choose(o)),
        ),
      ),
      info: _info(choice.selected ?? choice.options.first),
      middle: TrialWeekRail(
        weeks: trialWeeks(options, today: today, athleteLevel: level),
        day: choice.day,
        tone: tone,
        locked: saving,
        onPick: (day) => _pickDay(options, choice, day, level),
      ),
      foot: TrialDock(
        state: trialDock(
          choice.selected,
          bookInApp: data.bookInApp,
          hasPhone: _detail.contactPhone != null,
          saving: saving,
          unanswered: failure?.unanswered ?? false,
        ),
        tone: tone,
        onAction: () => _submit(data, options, choice),
      ),
    );
  }

  Widget _booked(TrialBooking booking, String today, String? level) {
    final fresh = _justBooked != null;
    final canceling = _busy == _Busy.canceling;
    return TrialSheetBody(
      pinMiddle: false,
      stage: (context, {required flowing}) => TrialBookedCard(
        booking: booking,
        today: today,
        athleteLevel: level,
        fresh: fresh,
        birth: _birth,
      ),
      info: _info(booking.option),
      middle: TrialBookedShortcuts(
        booking: booking,
        asking: _asking,
        error: _cancelError,
        animated: fresh,
        onDirections: () => _openUrl(
          trialDirectionsUrl(_detail, booking.option),
          'Não foi possível abrir o mapa.',
        ),
        onCalendar: () => _openUrl(
          trialCalendarUrl(_detail, booking.option),
          'Não foi possível abrir o calendário.',
        ),
        onAskCancel: canceling
            ? null
            : () => setState(() {
                  _asking = true;
                  _cancelError = null;
                }),
      ),
      foot: TrialBookedFoot(
        asking: _asking,
        canceling: canceling,
        onKeep: () => setState(() => _asking = false),
        onCancel: () => _cancel(booking),
        onTrainings: _openTrainings,
      ),
    );
  }
}
