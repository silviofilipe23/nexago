import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/profiles/app_user_profile.dart';
import '../../../core/router/routes.dart';
import '../../../core/ui/nexa_share.dart';
import '../data/my_tournament_registrations_repository.dart';
import '../data/tournament_partner_invite_service.dart';
import '../domain/partner_swap/partner_swap_roster.dart';
import '../domain/registration_spot/registration_spot_providers.dart';
import '../domain/substitution_turn/substitution_turn_copy.dart';
import '../domain/substitution_turn/substitution_turn_facts.dart';
import '../domain/substitution_turn/substitution_turn_people.dart';
import '../domain/substitution_turn/substitution_turn_scene.dart';
import '../domain/substitution_turn/substitution_turn_time.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_invite_links.dart';
import '../domain/tournament_partner_invite.dart';
import '../domain/tournament_partner_invite_providers.dart';
import '../domain/tournament_registration_providers.dart';
import 'widgets/partner_invite_seat/partner_invite_shell.dart';
import 'widgets/substitution_turn/substitution_turn_view.dart';

/// Acompanhamento da substituição (`AppRoutes.tournamentSubstitutionStatus`):
/// da espera à resposta, numa tela só. É para onde o wizard manda depois do
/// envio, e onde o card "Substituição em curso" e o push levam o atleta.
///
/// Só o convite, ao vivo, muda a cena. As chamadas daqui (lembrar, cancelar)
/// nunca a adiantam: quem responde no meio delas vence.
class TournamentSubstitutionStatusPage extends ConsumerStatefulWidget {
  const TournamentSubstitutionStatusPage({
    super.key,
    required this.tournamentId,
    required this.inviteId,
  });

  final String tournamentId;
  final String inviteId;

  @override
  ConsumerState<TournamentSubstitutionStatusPage> createState() =>
      _TournamentSubstitutionStatusPageState();
}

class _TournamentSubstitutionStatusPageState
    extends ConsumerState<TournamentSubstitutionStatusPage> {
  /// Muda quando o convite vencido é mandado de novo.
  late String _inviteId = widget.inviteId;

  /// O convite vencido, na tela até o novo chegar.
  TournamentPartnerInvite? _previous;
  bool _isInviting = false;
  SubstitutionTurnError? _inviteError;

  SubstitutionReminderStep _reminder = SubstitutionReminderStep.idle;
  DateTime? _remindedAt;
  SubstitutionTurnError? _error;
  bool _isAsking = false;
  bool _isCancelling = false;
  String? _cancelError;

  /// A cena que está na tela; `null` enquanto carrega.
  SubstitutionTurnStage? _stage;
  bool _hasSeenAccept = false;

  /// Quem sai perde a inscrição da lista no meio da cena: a tela guarda o que
  /// já sabia dela, e os perfis que já tinha.
  SubstitutionTurnFacts? _facts;
  Map<String, AppUserProfile> _profiles = const {};

  /// O prazo anda sozinho: um tique por minuto, e um na hora exata em que o
  /// convite vence ou o lembrete volta.
  static const _tickEvery = Duration(minutes: 1);

  /// O servidor aceita a resposta no último instante do prazo.
  static const _afterDeadline = Duration(milliseconds: 1);
  static const _sentFor = Duration(milliseconds: 1300);
  Timer? _tick;
  Timer? _sent;
  TournamentPartnerInvite? _followed;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _tick?.cancel(),
      onShow: _redraw,
    );
  }

  @override
  void didUpdateWidget(TournamentSubstitutionStatusPage old) {
    super.didUpdateWidget(old);
    if (old.inviteId == widget.inviteId) return;
    _startOver(widget.inviteId);
    _previous = null;
    _isInviting = false;
    _facts = null;
    _profiles = const {};
  }

  /// Outro convite: nada do que se fez no anterior vale para ele.
  void _startOver(String inviteId) {
    _tick?.cancel();
    _sent?.cancel();
    _inviteId = inviteId;
    _followed = null;
    _stage = null;
    _hasSeenAccept = false;
    _reminder = SubstitutionReminderStep.idle;
    _remindedAt = null;
    _error = null;
    _inviteError = null;
    _isAsking = false;
    _isCancelling = false;
    _cancelError = null;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _sent?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(registrationSpotClockProvider)();

  void _redraw() {
    if (!mounted) return;
    setState(() {});
    _armTick();
  }

  void _follow(TournamentPartnerInvite invite) {
    if (identical(_followed, invite)) return;
    _followed = invite;
    _armTick();
  }

  void _armTick() {
    _tick?.cancel();
    final invite = _followed;
    if (invite == null) return;
    final now = _now();
    if (!SubstitutionTurnStage.of(invite, now).isWaiting) return;
    final next = [
      now.add(_tickEvery),
      invite.expiresAt.add(_afterDeadline),
      ?substitutionNextReminderAt(invite.lastReminderAt, now),
    ].reduce((a, b) => a.isBefore(b) ? a : b);
    _tick = Timer(next.difference(now), _redraw);
  }

  // ── ações ────────────────────────────────────────────────────────────────

  /// O convite mudou enquanto a chamada ia: o que ela trouxe não vale mais.
  bool get _isOver => _stage != SubstitutionTurnStage.waiting;

  Future<void> _remind() async {
    if (_reminder != SubstitutionReminderStep.idle || _isCancelling) return;
    setState(() {
      _reminder = SubstitutionReminderStep.sending;
      _error = null;
    });
    SubstitutionTurnError? error;
    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .resendSubstitutionInvite(_inviteId);
    } on TournamentPartnerInviteException catch (e) {
      // Um "não" do servidor pode ser sobre o próprio convite: só a falha
      // genérica deixa dizer que ele continua valendo.
      error = (message: e.message, note: SubstitutionTurnCopy.nothingChanged);
    } catch (_) {
      error = (
        message: SubstitutionTurnCopy.remindFailed,
        note: SubstitutionTurnCopy.stillValid,
      );
    }
    if (!mounted) return;
    setState(() {
      if (error != null || _isOver) {
        _reminder = SubstitutionReminderStep.idle;
        _error = _isOver ? null : error;
        return;
      }
      _reminder = SubstitutionReminderStep.sent;
      _remindedAt = _now();
      _sent = Timer(_sentFor, () {
        if (!mounted) return;
        setState(() => _reminder = SubstitutionReminderStep.idle);
      });
    });
  }

  /// Manda de novo o convite que venceu, com os mesmos dados. A tela segue
  /// ocupada até o novo chegar.
  Future<void> _inviteAgain(
    TournamentPartnerInvite invite,
    SubstitutionTurnScene scene,
  ) async {
    final registrationId = _facts?.registrationId;
    if (_isInviting || registrationId == null) return;
    setState(() {
      _isInviting = true;
      _inviteError = null;
    });
    String? inviteId;
    SubstitutionTurnError? error;
    try {
      inviteId = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .sendSubstitutionInvite(
            registrationId: registrationId,
            replacedUid: invite.replacedUid ?? '',
            replacedName: invite.replacedName ?? scene.cast.leaving.name ?? '',
            inviteeUid: invite.inviteeUid,
            inviteeName: invite.inviteeName,
            inviterName: invite.inviterName,
            reason: invite.reason,
            reasonNote: invite.reasonNote,
          );
    } on TournamentPartnerInviteException catch (e) {
      error = (message: e.message, note: SubstitutionTurnCopy.nothingChanged);
    } catch (_) {
      error = (
        message: SubstitutionTurnCopy.inviteFailed,
        note: SubstitutionTurnCopy.tryAgain,
      );
    }
    // A rota já pode mostrar outro convite.
    if (!mounted || _inviteId != invite.id) return;
    setState(() {
      if (inviteId == null) {
        _isInviting = false;
        _inviteError = error;
        return;
      }
      _startOver(inviteId);
      _previous = invite;
    });
  }

  void _askCancel() => setState(() {
    _isAsking = true;
    _cancelError = null;
  });

  void _keep() => setState(() => _isAsking = false);

  Future<void> _cancel() async {
    if (_isCancelling) return;
    setState(() {
      _isCancelling = true;
      _cancelError = null;
    });
    String? error;
    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .cancelInvite(_inviteId);
    } on TournamentPartnerInviteException catch (e) {
      error = e.message;
    } catch (_) {
      error = SubstitutionTurnCopy.cancelFailed;
    }
    // Deu certo: o painel espera o convite voltar cancelado.
    if (!mounted || error == null) return;
    setState(() {
      _isCancelling = false;
      _cancelError = error;
    });
  }

  void _share(String? inviteeName) => unawaited(
    nexaShareText(
      context,
      substitutionInviteShareMessage(
        inviteeName: inviteeName,
        tournamentName: _facts?.tournamentName ?? 'Torneio',
        inviteUrl: tournamentPartnerInviteUrl(_inviteId),
      ),
    ),
  );

  // ── caminhos ─────────────────────────────────────────────────────────────

  /// Sai da tela. Aberta por link ou push ela é a primeira da pilha: sem ter
  /// para onde voltar, vai para o início do Competir.
  void _leave() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(AppRoutes.discover);
  }

  void _openTournament() => context.pushNamed(
    AppRouteNames.tournamentDetail,
    pathParameters: {'tournamentId': widget.tournamentId},
  );

  void _openProfile(SubstitutionTurnPerson person) {
    if (person.uid.isEmpty) return;
    context.pushNamed(
      AppRouteNames.athleteProfile,
      queryParameters: {'userId': person.uid},
    );
  }

  void _replaceWith(String route, {Object? extra}) {
    final registrationId = _facts?.registrationId;
    if (registrationId == null) return;
    context.pushReplacementNamed(
      route,
      pathParameters: {
        'tournamentId': widget.tournamentId,
        'registrationId': registrationId,
      },
      extra: extra,
    );
  }

  /// Volta à escolha, com quem sai já apontado.
  void _chooseAgain(TournamentPartnerInvite invite) {
    if (_isInviting) return;
    _replaceWith(
      AppRouteNames.tournamentSubstitutionWizard,
      extra: PartnerSwapStart(leavingUid: invite.replacedUid),
    );
  }

  void _pay(TournamentPartnerInvite invite) {
    final registrationId = _facts?.registrationId;
    if (registrationId == null) return;
    context.pushNamed(
      AppRouteNames.tournamentRegistrationPayment,
      pathParameters: {'tournamentId': widget.tournamentId},
      queryParameters: {
        'categoryId': invite.categoryId,
        'registrationId': registrationId,
      },
    );
  }

  void _run(
    SubstitutionTurnAction action,
    SubstitutionTurnScene scene,
    TournamentPartnerInvite invite,
  ) => switch (action) {
    SubstitutionTurnAction.remind => unawaited(_remind()),
    SubstitutionTurnAction.message => _share(scene.cast.incoming.name),
    SubstitutionTurnAction.another => _chooseAgain(invite),
    SubstitutionTurnAction.inviteAgain => unawaited(
      _inviteAgain(invite, scene),
    ),
    SubstitutionTurnAction.registration => _replaceWith(
      AppRouteNames.tournamentRegistrationDetail,
    ),
    SubstitutionTurnAction.tournament => _openTournament(),
    SubstitutionTurnAction.invite => context.pushNamed(
      AppRouteNames.tournamentPartnerInvite,
      pathParameters: {'inviteId': _inviteId},
    ),
    SubstitutionTurnAction.back => _leave(),
  };

  // ── tela ─────────────────────────────────────────────────────────────────

  static const String _header = 'Substituição';

  @override
  Widget build(BuildContext context) {
    final inviteAsync = ref.watch(tournamentPartnerInviteProvider(_inviteId));
    // Um tropeço da rede não tira da tela o convite que já chegou.
    if (inviteAsync.valueOrNull case final invite?) {
      if (_previous != null) {
        _previous = null;
        _isInviting = false;
      }
      return _buildInvite(invite);
    }
    if (inviteAsync.isLoading) {
      final previous = _previous;
      return previous == null ? _loading() : _buildInvite(previous);
    }
    if (inviteAsync.hasError) {
      return PartnerInviteMessage(
        header: _header,
        message: 'Não foi possível carregar o convite.',
        onBack: _leave,
        actionLabel: 'Tentar de novo',
        onAction: () =>
            ref.invalidate(tournamentPartnerInviteProvider(_inviteId)),
      );
    }
    return PartnerInviteMessage(
      header: _header,
      message: 'Convite não encontrado.',
      onBack: _leave,
    );
  }

  Widget _loading() => PartnerInviteLoading(header: _header, onBack: _leave);

  Widget _buildInvite(TournamentPartnerInvite invite) {
    _follow(invite);
    final auth = ref.watch(authProvider);
    final facts = _watchFacts(invite);
    // Sem saber quem olha, a tela abriria sem as ações e trocaria em seguida.
    if (facts == null || (auth.isLoading && !auth.hasValue)) return _loading();
    _facts = facts;
    final viewer = auth.valueOrNull;
    final profiles = ref
        .watch(
          registrationRosterProfilesProvider(
            rosterProfilesKey([
              ...facts.roster,
              invite.inviteeUid,
              ?invite.replacedUid,
            ]),
          ),
        )
        .valueOrNull;
    if (profiles != null) _profiles = {..._profiles, ...profiles};

    final now = _now();
    final stage = SubstitutionTurnStage.of(invite, now);
    if (_stage == SubstitutionTurnStage.waiting && stage.isDone) {
      _hasSeenAccept = true;
    }
    _stage = stage;
    final scene = SubstitutionTurnScene.of(
      invite: invite,
      cast: SubstitutionTurnCast.of(
        invite,
        roster: facts.roster,
        profiles: _profiles,
        viewerUid: viewer?.uid ?? '',
        viewerPhotoUrl: viewer?.photoURL,
        teamSize: facts.teamSize,
        teamName: facts.teamName,
      ),
      facts: facts,
      now: now,
      viewerUid: viewer?.uid ?? '',
      progress: SubstitutionTurnProgress(
        reminder: _reminder,
        remindedAt: _remindedAt,
        error: _error,
        isAsking: _isAsking,
        isCancelling: _isCancelling,
        cancelError: _cancelError,
        hasSeenAccept: _hasSeenAccept,
        isInviting: _isInviting,
        inviteError: _inviteError,
      ),
    );
    return _buildScene(scene, invite);
  }

  /// O que se sabe da inscrição e do torneio; `null` antes do primeiro
  /// retorno, para a tela não abrir com um elenco e trocar por outro.
  SubstitutionTurnFacts? _watchFacts(TournamentPartnerInvite invite) {
    final listed = ref.watch(myTournamentRegistrationsProvider);
    final snapshot = ref.watch(
      tournamentRegistrationSnapshotProvider(invite.attachRegistrationId ?? ''),
    );
    final tournament = ref.watch(tournamentDetailProvider(widget.tournamentId));
    final registration = listed.valueOrNull
        ?.where((r) => r.registrationId == invite.attachRegistrationId)
        .firstOrNull;
    if (_facts == null) {
      if (listed.isLoading && !listed.hasValue) return null;
      final isAlone = registration == null;
      if (isAlone && snapshot.isLoading && !snapshot.hasValue) return null;
    }
    return SubstitutionTurnFacts.of(
      invite,
      registration: registration,
      snapshot: snapshot.valueOrNull,
      tournament: tournament.valueOrNull,
    ).keeping(_facts);
  }

  Widget _buildScene(
    SubstitutionTurnScene scene,
    TournamentPartnerInvite invite,
  ) => PopScope(
    // O voltar do sistema fecha o painel antes de sair.
    canPop: !scene.isAsking || _isCancelling,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _keep();
    },
    child: SubstitutionTurnView(
      scene: scene,
      actions: SubstitutionTurnActions(
        onBack: _leave,
        onTournament: _openTournament,
        onProfile: _openProfile,
        onAction: (action) => _run(action, scene, invite),
        onPay: () => _pay(invite),
        onAskCancel: _askCancel,
        onKeep: _keep,
        onCancel: () => unawaited(_cancel()),
      ),
    ),
  );
}
