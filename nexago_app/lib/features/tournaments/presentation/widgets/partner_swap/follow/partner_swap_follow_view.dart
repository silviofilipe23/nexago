import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/auth/auth_providers.dart';
import '../../../../../../core/profiles/app_user_profile.dart';
import '../../../../../../core/router/routes.dart';
import '../../../../../../core/ui/app_snackbar.dart';
import '../../../../../../core/ui/nexa_share.dart';
import '../../../../data/my_tournament_registrations_repository.dart';
import '../../../../data/tournament_partner_invite_service.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/partner_swap/partner_swap_roster.dart';
import '../../../../domain/registration_spot/registration_spot_providers.dart';
import '../../../../domain/substitution_journey_logic.dart';
import '../../../../domain/tournament_detail_model.dart';
import '../../../../domain/tournament_discovery_models.dart';
import '../../../../domain/tournament_discovery_providers.dart';
import '../../../../domain/tournament_invite_links.dart';
import '../../../../domain/tournament_partner_invite.dart';
import '../../../../domain/tournament_partner_invite_providers.dart';
import '../../../../domain/tournament_registration_providers.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_photo.dart';
import '../partner_swap_look.dart';
import '../partner_swap_message.dart';
import '../partner_swap_shell.dart';
import 'partner_swap_follow_data.dart';
import 'partner_swap_follow_scene.dart';
import 'partner_swap_outcome_stage.dart';

/// A troca depois do convite enviado, até o desfecho.
class PartnerSwapFollowView extends ConsumerStatefulWidget {
  const PartnerSwapFollowView({
    super.key,
    required this.tournamentId,
    required this.inviteId,
    required this.onBack,
    required this.onChooseAgain,
  });

  final String tournamentId;
  final String inviteId;
  final VoidCallback onBack;

  /// Volta à escolha, com quem sai já apontado.
  final void Function(PartnerSwapStart start) onChooseAgain;

  @override
  ConsumerState<PartnerSwapFollowView> createState() =>
      _PartnerSwapFollowViewState();
}

class _PartnerSwapFollowViewState extends ConsumerState<PartnerSwapFollowView> {
  /// Muda quando o convite vencido é mandado de novo.
  late String _inviteId = widget.inviteId;

  /// O convite vencido, na tela até o novo chegar.
  TournamentPartnerInvite? _previous;

  /// Quem deu o próprio lugar deixa de ver a inscrição depois do aceite: vale
  /// a última que chegou.
  MyTournamentRegistration? _registration;

  bool _isConfirming = false;
  PartnerSwapFollowBusy _busy = PartnerSwapFollowBusy.none;

  /// Vale até o servidor contar do lembrete.
  DateTime? _remindedAt;

  final ScrollController _scroll = ScrollController();
  late final Timer _minute;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // O prazo e o "viu há" andam sozinhos.
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    _lifecycle = AppLifecycleListener(onResume: _tick);
  }

  @override
  void didUpdateWidget(PartnerSwapFollowView old) {
    super.didUpdateWidget(old);
    if (old.inviteId == widget.inviteId) return;
    _inviteId = widget.inviteId;
    _previous = null;
    _registration = null;
    _remindedAt = null;
    _isConfirming = false;
    _busy = PartnerSwapFollowBusy.none;
  }

  @override
  void dispose() {
    _minute.cancel();
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  DateTime get _now => ref.read(registrationSpotClockProvider)();

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(tournamentPartnerInviteProvider(_inviteId));
    final registrations = ref.watch(myTournamentRegistrationsProvider);
    final invite = async.valueOrNull ?? (async.isLoading ? _previous : null);
    if (invite == null) return _withoutInvite(async);
    _settleResent(async);

    final registration = _registrationOf(invite, registrations.valueOrNull);
    if (registration == null &&
        registrations.isLoading &&
        !registrations.hasValue) {
      return PartnerSwapLoading(onBack: widget.onBack);
    }
    final tournament = ref
        .watch(tournamentDetailProvider(widget.tournamentId))
        .valueOrNull;
    final data = _dataOf(invite, registration, tournament);
    if (data.isClosed && !_isKept(invite, registrations.valueOrNull)) {
      return _closed(data, registrations.valueOrNull);
    }
    final isConfirming =
        _isConfirming && data.outcome == SubstitutionInviteOutcome.pending;
    return PopScope(
      canPop: !isConfirming,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _keep();
      },
      child: PartnerSwapFollowScene(
        data: data,
        header: _header(data, tournament, isConfirming: isConfirming),
        actions: _actions(data, tournament),
        isConfirming: isConfirming,
        busy: _busy,
        scroll: _scroll,
        lastReminderAt: _latest(invite.lastReminderAt, _remindedAt),
      ),
    );
  }

  /// O convite mandado de novo chegou: a tela volta a aceitar toques.
  void _settleResent(AsyncValue<TournamentPartnerInvite?> async) {
    if (_previous == null || async.valueOrNull == null) return;
    _previous = null;
    _busy = PartnerSwapFollowBusy.none;
  }

  /// Quem ia sair continua na inscrição. O convite também se encerra quando a
  /// inscrição é cancelada ou a pessoa sai dela por outro caminho.
  bool _isKept(
    TournamentPartnerInvite invite,
    List<MyTournamentRegistration>? registrations,
  ) =>
      _liveRegistration(
        invite,
        registrations,
      )?.participantUids.contains(invite.replacedUid) ??
      false;

  Widget _closed(
    PartnerSwapFollowData data,
    List<MyTournamentRegistration>? registrations,
  ) {
    final canChoose = _liveRegistration(data.invite, registrations) != null;
    return PartnerSwapMessage(
      title: partnerSwapRestTitle(data),
      note: 'Este convite não vale mais.',
      actionLabel: canChoose ? PartnerSwapCopy.chooseAnother : 'Voltar',
      onAction: canChoose ? () => _chooseAgain(data.invite) : widget.onBack,
      onBack: widget.onBack,
    );
  }

  MyTournamentRegistration? _liveRegistration(
    TournamentPartnerInvite invite,
    List<MyTournamentRegistration>? registrations,
  ) {
    final id = PartnerSwapFollowData.registrationIdOf(invite);
    return registrations
        ?.where((registration) => registration.registrationId == id)
        .firstOrNull;
  }

  Widget _withoutInvite(AsyncValue<TournamentPartnerInvite?> async) {
    if (async.hasError) {
      return PartnerSwapMessage(
        title: const ['Não deu para', 'abrir a troca'],
        note: 'Confira a internet e tente de novo.',
        actionLabel: 'Tentar de novo',
        onAction: () =>
            ref.invalidate(tournamentPartnerInviteProvider(_inviteId)),
        onBack: widget.onBack,
      );
    }
    if (async.isLoading) return PartnerSwapLoading(onBack: widget.onBack);
    return PartnerSwapMessage(
      title: const ['Convite não', 'encontrado'],
      note: 'Ele pode ter sido cancelado, ou o link está desatualizado.',
      actionLabel: 'Voltar',
      onAction: widget.onBack,
      onBack: widget.onBack,
    );
  }

  MyTournamentRegistration? _registrationOf(
    TournamentPartnerInvite invite,
    List<MyTournamentRegistration>? registrations,
  ) =>
      _registration = _liveRegistration(invite, registrations) ?? _registration;

  PartnerSwapFollowData _dataOf(
    TournamentPartnerInvite invite,
    MyTournamentRegistration? registration,
    TournamentDetail? tournament,
  ) {
    final profiles = ref
        .watch(
          registrationRosterProfilesProvider(
            rosterProfilesKey([
              ...?registration?.participantUids,
              invite.inviterUid,
              invite.inviteeUid,
              ?invite.replacedUid,
            ]),
          ),
        )
        .valueOrNull;
    return PartnerSwapFollowData.of(
      invite: invite,
      registration: registration,
      profiles: profiles ?? const <String, AppUserProfile>{},
      myUid: ref.watch(authProvider).valueOrNull?.uid ?? invite.inviterUid,
      sport: tournament?.sport ?? '',
      now: _now,
      isCancelling: _busy == PartnerSwapFollowBusy.cancelling,
    );
  }

  PartnerSwapHeader _header(
    PartnerSwapFollowData data,
    TournamentDetail? tournament, {
    required bool isConfirming,
  }) => PartnerSwapHeader(
    title: data.copy.header,
    tournament: data.registration?.tournamentName ?? tournament?.name ?? '',
    category: data.registration?.category?.name ?? '',
    cover: SpotCover(url: tournament?.imageUrl, sport: tournament?.sport ?? ''),
    onBack: _busy == PartnerSwapFollowBusy.cancelling
        ? null
        : isConfirming
        ? _keep
        : widget.onBack,
  );

  PartnerSwapFollowActions _actions(
    PartnerSwapFollowData data,
    TournamentDetail? tournament,
  ) {
    final invite = data.invite;
    final name =
        data.registration?.tournamentName ?? tournament?.name ?? 'torneio';
    return PartnerSwapFollowActions(
      onRemind: () => _remind(invite),
      onMessage: () => nexaShareText(
        context,
        substitutionInviteShareMessage(
          inviteeName: data.entering.name,
          tournamentName: name,
          inviteUrl: tournamentPartnerInviteUrl(invite.id),
        ),
      ),
      onAskCancel: _askCancel,
      onKeep: _keep,
      onCancel: () => _cancel(invite),
      onChooseAnother: () => _chooseAgain(invite),
      onInviteAgain: () => _inviteAgain(data),
      onWelcome: () => nexaShareText(
        context,
        partnerSwapWelcomeMessage(
          firstName: data.entering.firstName,
          tournamentName: name,
        ),
      ),
      onFinish: () => _finish(data),
    );
  }

  /// Na tela baixa a pergunta fica embaixo da dobra: a tela rola até ela.
  void _askCancel() {
    setState(() => _isConfirming = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final bottom = _scroll.position.maxScrollExtent;
      final duration = SpotLook.motion(context, PartnerSwapLook.move);
      if (duration == Duration.zero) return _scroll.jumpTo(bottom);
      _scroll.animateTo(bottom, duration: duration, curve: SpotLook.curve);
    });
  }

  void _keep() {
    if (_busy == PartnerSwapFollowBusy.cancelling) return;
    setState(() => _isConfirming = false);
  }

  void _chooseAgain(TournamentPartnerInvite invite) =>
      widget.onChooseAgain(PartnerSwapStart(leavingUid: invite.replacedUid));

  /// Roda [task] uma de cada vez; `false` quando não deu, já com o aviso.
  Future<bool> _run(
    PartnerSwapFollowBusy busy,
    Future<void> Function(TournamentPartnerInviteService service) task, {
    required String failure,
  }) async {
    if (_busy != PartnerSwapFollowBusy.none) return false;
    setState(() => _busy = busy);
    String? error;
    try {
      await task(ref.read(tournamentPartnerInviteServiceProvider));
    } on TournamentPartnerInviteException catch (e) {
      error = e.message;
    } on Object catch (e) {
      debugPrint('partner swap follow (${busy.name}): $e');
      error = failure;
    }
    if (!mounted) return false;
    if (error == null) return true;
    setState(() => _busy = PartnerSwapFollowBusy.none);
    showAppSnackBar(context, error, isError: true);
    return false;
  }

  Future<void> _remind(TournamentPartnerInvite invite) async {
    final isSent = await _run(
      PartnerSwapFollowBusy.reminding,
      (service) => service.resendSubstitutionInvite(invite.id),
      failure: 'O lembrete não saiu. Confira a internet e tente de novo.',
    );
    if (!isSent) return;
    setState(() {
      _busy = PartnerSwapFollowBusy.none;
      _remindedAt = _now;
    });
  }

  Future<void> _cancel(TournamentPartnerInvite invite) async {
    final isCancelled = await _run(
      PartnerSwapFollowBusy.cancelling,
      (service) => service.cancelInvite(invite.id),
      failure: 'A troca não foi cancelada. Confira a internet e tente de novo.',
    );
    if (!isCancelled || !mounted) return;
    showAppSnackBar(context, 'Troca cancelada');
    _chooseAgain(invite);
  }

  Future<void> _inviteAgain(PartnerSwapFollowData data) async {
    final invite = data.invite;
    var inviteId = '';
    final isSent = await _run(
      PartnerSwapFollowBusy.inviting,
      (service) async => inviteId = await service.sendSubstitutionInvite(
        registrationId: data.registrationId,
        replacedUid: invite.replacedUid ?? '',
        replacedName: invite.replacedName ?? data.leaving.name,
        inviteeUid: invite.inviteeUid,
        inviteeName: invite.inviteeName,
        inviterName: invite.inviterName,
        reason: invite.reason,
        reasonNote: invite.reasonNote,
      ),
      failure: PartnerSwapCopy.sendFailed,
    );
    if (!isSent) return;
    // Segue ocupada até o convite novo chegar: ver [_settleResent].
    setState(() {
      _isConfirming = false;
      _previous = invite;
      _inviteId = inviteId;
      _remindedAt = null;
    });
  }

  void _finish(PartnerSwapFollowData data) {
    final tournament = {'tournamentId': data.invite.tournamentId};
    if (data.copy.isMyOwnSeat || data.registrationId.isEmpty) {
      context.pushReplacementNamed(
        AppRouteNames.tournamentDetail,
        pathParameters: tournament,
      );
      return;
    }
    context.pushReplacementNamed(
      AppRouteNames.tournamentRegistrationDetail,
      pathParameters: {...tournament, 'registrationId': data.registrationId},
    );
  }

  static DateTime? _latest(DateTime? a, DateTime? b) {
    if (a == null || b == null) return a ?? b;
    return a.isAfter(b) ? a : b;
  }
}
