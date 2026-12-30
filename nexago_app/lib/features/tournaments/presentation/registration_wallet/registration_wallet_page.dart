import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/ui/nexa_share.dart';
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../../athlete/domain/tournament_access_providers.dart';
import '../../../athlete/presentation/widgets/tournament_access_banner.dart';
import '../../../cashback/application/cashback_providers.dart';
import '../../../../core/deep_link/app_domains.dart';
import '../../data/tournament_registration_service.dart';
import '../../domain/registration_wallet/wallet_deadline.dart';
import '../../domain/registration_wallet/wallet_scene.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_discovery_models.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_invite_announcer.dart';
import '../../domain/tournament_partner_invite.dart';
import '../../domain/tournament_partner_invite_providers.dart';
import '../../domain/tournament_registration_logic.dart';
import '../../domain/tournament_registration_pix_args.dart';
import '../../domain/tournament_registration_providers.dart';
import '../../domain/tournament_team_roster_logic.dart';
import '../widgets/registration_wallet/registration_wallet_view.dart';
import '../widgets/registration_wallet/wallet_look.dart';
import '../widgets/registration_wallet/wallet_sheets.dart';
import '../widgets/registration_wallet/wallet_view_data.dart';
import '../widgets/tournament_registration/tournament_registration_cancellation_section.dart';
import '../widgets/tournament_registration/tournament_registration_roster_card.dart';
import 'registration_exits.dart';
import 'registration_wallet_charge.dart';
import 'registration_wallet_presenter.dart';
import 'registration_wallet_squad.dart';

/// O pagamento online da inscrição, do valor à confirmação, numa tela só.
///
/// As duas rotas de pagamento abrem aqui. Este arquivo liga a cobrança
/// ([RegistrationWalletCharge]) ao desenho; nenhuma conta é feita nele.
class RegistrationWalletPage extends ConsumerStatefulWidget {
  const RegistrationWalletPage({
    super.key,
    required this.args,
    this.categoryId,
    this.isAmountOpen = false,
  });

  final TournamentRegistrationPixArgs args;
  final String? categoryId;

  /// Ninguém escolheu quanto pagar ainda: a carteira abre no valor de sempre
  /// (a dupla inteira para quem está sem dupla).
  final bool isAmountOpen;

  @override
  ConsumerState<RegistrationWalletPage> createState() =>
      _RegistrationWalletPageState();
}

class _RegistrationWalletPageState extends ConsumerState<RegistrationWalletPage>
    with
        RegistrationWalletSquad,
        RegistrationWalletCharge,
        RegistrationExits<RegistrationWalletPage>,
        RegistrationWalletPresenter {
  late final ValueNotifier<DateTime> _clock = ValueNotifier(now());
  late final AppLifecycleListener _lifecycle;
  Timer? _ticker;
  WalletLight? _light;

  String? _typedBefore;
  bool _isDocumentOpen = false;
  bool _paysAfterDocument = false;
  bool _wasDocumentRefused = false;

  @override
  ValueNotifier<DateTime> get clock => _clock;

  @override
  bool get isDocumentOpen => _isDocumentOpen;

  @override
  String get exitTournamentId => args.tournamentId;
  @override
  String get exitRegistrationId => args.registrationId;
  @override
  String? get exitCategoryId => category?.id ?? widget.categoryId;

  @override
  TournamentDetail? get tournament =>
      ref.read(tournamentDetailProvider(args.tournamentId)).valueOrNull;

  /// Pela rota ou, no link antigo, pelo nome, se só uma tem esse nome.
  @override
  TournamentCategoryOffer? get category {
    final offers = tournament?.categoryOffers ?? const [];
    final id = widget.categoryId?.trim() ?? '';
    if (id.isNotEmpty) return offers.where((c) => c.id == id).firstOrNull;
    final named = offers.where((c) => c.name == args.categoryName).toList();
    return named.length == 1 ? named.single : null;
  }

  @override
  TournamentRegistrationQuote? get quote {
    final category = this.category;
    return category == null
        ? null
        : buildRegistrationQuote(
            entryFee: category.entryFee,
            teamSize: category.rosterSize,
          );
  }

  int get _pendingInvites {
    final id = exitCategoryId;
    if (id == null) return 0;
    return sentPendingInvitesFor(
      invites:
          ref.read(inviterTournamentPartnerInvitesProvider).valueOrNull ??
          const <TournamentPartnerInvite>[],
      tournamentId: args.tournamentId,
      categoryId: id,
    ).length;
  }

  @override
  bool get hasLivePartnerInvite => _pendingInvites > 0;

  @override
  void initState() {
    super.initState();
    startCharge();
    startSquad();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _tick();
        rescheduleExpiries();
      },
    );
    ref
      ..listenManual(
        tournamentRegistrationSnapshotProvider(args.registrationId),
        (_, next) => onRegistrationUpdate(next.valueOrNull),
        fireImmediately: true,
      )
      ..listenManual(
        athleteProfileProvider,
        (_, _) => prefillCpf(),
        fireImmediately: true,
      )
      ..listenManual(
        inviterTournamentPartnerInvitesProvider,
        (_, _) => rescheduleExpiries(),
      )
      ..listenManual(tournamentDetailProvider(args.tournamentId), (_, _) {
        settleInitialAmount();
        rescheduleExpiries();
      });
    rescheduleExpiries();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _lifecycle.dispose();
    _clock.dispose();
    disposeCharge();
    disposeSquad();
    super.dispose();
  }

  /// O relógio anda sem redesenhar a tela; ela só muda quando a luz muda.
  void _tick() {
    _clock.value = now();
    if (deadlineAt(_clock.value).light != _light) setState(() {});
  }

  // ── o que se pede ────────────────────────────────────────────────────────

  void _pay() {
    if (isBusy || isExiting || liveMethod != null) return;
    if (!ref.read(tournamentAccessStateProvider).canAccess) {
      _showAccessGate();
      return;
    }
    if (front == WalletCard.free) {
      unawaited(confirmSquadFree());
      return;
    }
    if (hasValidCpf || !hasTimeToCharge) {
      unawaited(loadCharge());
      return;
    }
    _openDocument(paysAfter: true);
  }

  void _openDocument({bool paysAfter = false}) => setState(() {
    _typedBefore = cpfController.text;
    _isDocumentOpen = true;
    _paysAfterDocument = paysAfter;
    _wasDocumentRefused = false;
  });

  void _dismissDocument() {
    cpfController.text = _typedBefore ?? '';
    setState(() => _isDocumentOpen = false);
  }

  void _submitDocument() {
    if (!hasValidCpf) {
      setState(() => _wasDocumentRefused = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isDocumentOpen = false);
    if (_paysAfterDocument) unawaited(loadCharge());
  }

  void _showAccessGate() {
    final access = ref.read(tournamentAccessStateProvider);
    unawaited(
      showWalletSheet<void>(
        context,
        label: 'Complete seu perfil',
        builder: (_) => TournamentAccessBanner(
          onboardingCompleted: access.onboardingCompleted,
          blockMessage: access.blockMessage,
          missingStepTitles: access.missingStepTitles,
        ),
      ),
    );
  }

  void _openCode() => unawaited(
    showWalletSheet<void>(
      context,
      label: 'Código de embaixador',
      builder: (_) => WalletCodeSheet(
        controller: squadCodeController,
        read: () => WalletCodeState(check: squad, error: codeError),
        onApply: applyCode,
        onRemove: removeCode,
      ),
    ),
  );

  void _copyCode() {
    final code = pix?.qrCode ?? '';
    if (code.isEmpty) return;
    unawaited(Clipboard.setData(ClipboardData(text: code)));
    unawaited(HapticFeedback.mediumImpact());
    setState(markCopied);
  }

  void _sendCode() {
    final price = chargedPrice;
    final code = pix?.qrCode ?? '';
    if (price == null || code.isEmpty) return;
    unawaited(
      nexaShareText(
        context,
        copy.codeMessage(totalCents: price.totalCents, code: code),
      ),
    );
  }

  void _call() => unawaited(
    nexaShareText(
      context,
      copy.callMessage(
        shareCents: shareCents,
        link: AppShareLinks.tournamentRegistration(
          args.tournamentId,
        ).toString(),
      ),
    ),
  );

  void _openCheckout() {
    setState(markCheckoutOpened);
    unawaited(openCardCheckout());
  }

  void _invite() {
    final id = exitCategoryId;
    if (id == null || id.isEmpty) {
      openPartnerInvite();
      return;
    }
    unawaited(
      context.pushNamed(
        AppRouteNames.tournamentRegistrationPartner,
        pathParameters: {'tournamentId': args.tournamentId},
        queryParameters: {
          'categoryId': id,
          'registrationId': args.registrationId,
        },
      ),
    );
  }

  void _openTournament() {
    final path = {'tournamentId': args.tournamentId};
    if (stage.isOut) {
      context.pushReplacementNamed(
        AppRouteNames.tournamentDetail,
        pathParameters: path,
      );
      return;
    }
    unawaited(
      context.pushNamed(AppRouteNames.tournamentDetail, pathParameters: path),
    );
  }

  void _openRegistration() {
    if (stage == WalletStage.confirmed && !isRevisit) {
      goToSuccess();
      return;
    }
    unawaited(
      context.pushNamed(
        AppRouteNames.tournamentRegistrationDetail,
        pathParameters: {
          'tournamentId': args.tournamentId,
          'registrationId': args.registrationId,
        },
      ),
    );
  }

  Future<void> _askToCancel() async {
    if (isBusy || isExiting) return;
    final confirmed = await showWalletSheet<bool>(
      context,
      label: WalletCancelSheet.title,
      builder: (_) => const WalletCancelSheet(),
    );
    // Pagou enquanto o painel estava aberto: não há mais o que cancelar aqui.
    if (confirmed != true || !mounted || exit != WalletExit.cancel) return;
    final cancelled = await cancelReservation(
      args.tournamentName,
      isConfirmed: true,
    );
    if (cancelled) onReservationCancelled();
  }

  void _leave() {
    if (_isDocumentOpen) {
      _dismissDocument();
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(AppRouteNames.myTournaments);
    }
  }

  /// O elenco e o cancelamento, com as mesmas peças do detalhe da inscrição.
  void _openDetails() => unawaited(
    showWalletSheet<void>(
      context,
      label: 'Sua inscrição',
      builder: (_) => Consumer(
        builder: (sheet, ref, _) {
          final snap = ref
              .watch(
                tournamentRegistrationSnapshotProvider(args.registrationId),
              )
              .valueOrNull;
          if (snap == null) return const SizedBox.shrink();
          // Uma folha por vez: a escolha feita aqui fecha esta antes.
          VoidCallback then(VoidCallback action) => () {
            Navigator.pop(sheet);
            action();
          };
          final canLeave = canLeaveTeamRegistration(
            teamSize: snap.teamSize,
            captainUid: snap.captainUid ?? snap.player1Id,
            myUid: ref.watch(authServiceProvider).currentUser?.uid,
            isPaid: snap.isPaid,
            sharePaidUids: snap.sharePaidUids,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              if (isTeamRegistration(snap))
                TournamentRegistrationRosterCard(
                  teamName: snap.teamName,
                  members: teamRoster(snap),
                  remainingSlots: remainingTeamInviteSlots(
                    teamSize: snap.teamSize,
                    rosterCount: snap.participantUids.length,
                    pendingInviteCount: _pendingInvites,
                  ),
                  leaving: isLeavingTeam,
                  onLeaveTeam: canLeave
                      ? then(() => unawaited(leaveTeam(snap)))
                      : null,
                ),
              TournamentRegistrationCancellationSection(
                snapshot: snap,
                onCancelDirectly: exit == WalletExit.cancel
                    ? then(() => unawaited(_askToCancel()))
                    : null,
                onRequestCancellation: then(
                  () => unawaited(requestCancellation(args.tournamentName)),
                ),
                onContactOrganizer: () =>
                    unawaited(contactOrganizer(args.tournamentName)),
                contactBusy: isContactingOrganizer,
              ),
            ],
          );
        },
      ),
    ),
  );

  bool isTeamRegistration(TournamentRegistrationSnapshot snap) =>
      (snap.teamSize ?? 0) >= 3;

  // ── a tela ───────────────────────────────────────────────────────────────

  List<WalletLink> _links() {
    final stage = this.stage;
    if (stage.isOut || stage == WalletStage.generating) return const [];
    final snap = snapshot;
    final declined = snap?.cancellationRequest?.isDeclined ?? false;
    final exitLink = switch (exit) {
      WalletExit.none => null,
      WalletExit.cancel => WalletLink(
        'Cancelar reserva',
        () => unawaited(_askToCancel()),
        key: const Key('wallet-exit'),
      ),
      WalletExit.request => WalletLink(
        'Solicitar cancelamento',
        declined
            ? _openDetails
            : () => unawaited(requestCancellation(args.tournamentName)),
        key: const Key('wallet-exit'),
      ),
      WalletExit.pending => WalletLink(
        'Cancelamento em análise',
        _openDetails,
        key: const Key('wallet-exit'),
      ),
    };
    return [
      if (stage.isLive)
        if (acceptedMethods.length > 1)
          WalletLink(
            'Trocar o meio de pagamento',
            _changeCharge,
            key: const Key('wallet-change'),
          )
        else if (canChooseAmount)
          WalletLink(
            'Mudar o valor',
            _changeCharge,
            key: const Key('wallet-change'),
          ),
      if (stage == WalletStage.paid)
        WalletLink('Ver minha inscrição', _openRegistration),
      if (stage == WalletStage.confirmed)
        WalletLink('Ver o torneio', _openTournament),
      // A confirmação é um instante; quem volta a ela é que pode sair.
      if (stage != WalletStage.confirmed || isRevisit) ?exitLink,
    ];
  }

  void _changeCharge() => unawaited(cancelChargeAndChooseAgain());

  WalletDocumentForm? _documentForm() {
    if (!_isDocumentOpen || stage != WalletStage.choosing) return null;
    return WalletDocumentForm(
      controller: cpfController,
      isReady: hasValidCpf,
      canSave: canSaveCpf,
      isSaving: saveCpf,
      error:
          cpfHint ?? (_wasDocumentRefused ? 'Confira os números do CPF' : null),
      onEdited: onCpfEdited,
      onToggleSave: () => setState(() => saveCpf = !saveCpf),
      onSubmit: _submitDocument,
      onDismiss: _dismissDocument,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Tudo o que a carteira lê redesenha a tela quando chega.
    ref
      ..watch(tournamentAccessStateProvider)
      ..watch(tournamentRegistrationSnapshotProvider(args.registrationId))
      ..watch(tournamentServiceFeeRuleProvider(args.tournamentId))
      ..watch(tournamentDetailProvider(args.tournamentId))
      ..watch(inviterTournamentPartnerInvitesProvider)
      ..watch(cashbackCheckoutContextProvider)
      ..watch(athleteProfileProvider)
      ..watch(rosterProvider);
    // Aberta já paga: a tela seguinte vem no próximo quadro.
    if (isLeavingAtOnce) {
      return Scaffold(backgroundColor: context.themeColors.canvas);
    }
    final document = _documentForm();
    final data = present(links: _links());
    _light = data.light;
    final isDark = context.themeColors.isDark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: document == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _dismissDocument();
        },
        child: Scaffold(
          backgroundColor: WalletPalette.of(context).pocket.last,
          body: RegistrationWalletView(
            data: data,
            document: document,
            actions: WalletActions(
              onBack: _leave,
              onTournament: _openTournament,
              onRoster: copy.isTeam ? _openDetails : null,
              onInvite: _invite,
              onPay: _pay,
              onSwap: swapCard,
              onAmount: chooseAmount,
              onCashback: toggleCashback,
              onCode: _openCode,
              onDocument: _openDocument,
              onDismissNotice: dismissNotice,
              onCopy: _copyCode,
              onSendCode: _sendCode,
              onOpenCheckout: _openCheckout,
              onCall: _call,
              onRegistration: _openRegistration,
            ),
          ),
        ),
      ),
    );
  }
}
