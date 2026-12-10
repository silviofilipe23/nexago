import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/formatting/app_currency_format.dart';
import '../../../core/live_activity/pix_live_activity_models.dart';
import '../../../core/live_activity/pix_live_activity_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/feedback/feedback_page.dart';
import '../../../core/ui/feedback/show_feedback_page.dart';
import '../../../core/validation/cpf_cnpj.dart';
import '../../arenas/data/payment_service.dart';
import '../../arenas/domain/payment_providers.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_app_bar.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_copy_button.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_cpf_field.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_expiry_card.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_generate_bar.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_qr_card.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_save_cpf_tile.dart';
import '../../arenas/presentation/widgets/booking_pix/booking_pix_waiting_card.dart';
import '../../athlete/domain/athlete_profile_providers.dart';
import '../../athlete/domain/tournament_access_providers.dart';
import '../../athlete/presentation/widgets/tournament_access_banner.dart';
import '../../cashback/application/cashback_providers.dart';
import '../../cashback/domain/cashback_rules.dart';
import '../../cashback/presentation/widgets/checkout_cashback_toggle.dart';
import '../../squad/domain/squad_models.dart';
import '../../squad/domain/squad_rules.dart';
import '../data/tournament_registration_service.dart';
import '../domain/registration_payment_method.dart';
import '../domain/registration_shell_logic.dart';
import '../domain/tournament_registration_navigation.dart';
import '../domain/tournament_registration_pix_args.dart';
import '../domain/tournament_registration_providers.dart';
import '../domain/tournament_service_fee.dart';
import 'widgets/registration_wizard/registration_wizard_notice.dart';
import 'widgets/tournament_registration/registration_card_checkout_panel.dart';
import 'widgets/tournament_registration/registration_payment_method_picker.dart';
import 'widgets/squad_code_field.dart';
import '../../squad/presentation/widgets/squad_checkout_summary.dart';

/// Cobrança online da inscrição: PIX (QR in-app) ou cartão de crédito à vista
/// (checkout hospedado do Asaas). O nome e a rota `/inscricao/pix` ficam por
/// retrocompatibilidade com links e restauração de estado.
class TournamentRegistrationPixPage extends ConsumerStatefulWidget {
  const TournamentRegistrationPixPage({
    super.key,
    required this.args,
  });

  final TournamentRegistrationPixArgs args;

  @override
  ConsumerState<TournamentRegistrationPixPage> createState() =>
      _TournamentRegistrationPixPageState();
}

class _TournamentRegistrationPixPageState
    extends ConsumerState<TournamentRegistrationPixPage> {
  final _cpfController = TextEditingController();
  final _squadCodeController = TextEditingController();
  ArenaBookingPixPaymentResult? _pix;
  CardCheckoutPaymentResult? _card;

  /// Meio escolhido: o primeiro aceito pelo torneio (Pix, se aceito).
  late RegistrationPaymentMethod _method = _acceptedMethods.first;
  bool _loadingCharge = false;
  String? _chargeError;
  bool _navigatedBack = false;
  bool _paymentFailed = false;
  bool _cancelling = false;
  bool _saveCpf = true;

  /// "Usar meu cashback" — começa desligado: o atleta escolhe gastar.
  bool _useCashback = false;
  Timer? _expiryTimer;

  /// Indicação do NexaSquad vigente (código aplicado ou link/QR).
  SquadCodeCheck _squad = SquadCodeCheck.none;

  /// Benefício "Inscrições" do próprio atleta, se ele é embaixador ativo.
  SquadOwnPerk? _ownPerk;
  bool _confirmingFree = false;

  double get _shareReais => widget.args.shareAmountReais;

  /// Meios que o organizador aceita; lista vazia (não deveria vir) = os dois.
  List<RegistrationPaymentMethod> get _acceptedMethods =>
      widget.args.onlinePaymentMethods.isEmpty
          ? allRegistrationPaymentMethods
          : widget.args.onlinePaymentMethods;

  /// Meio da cobrança viva — uma por vez, como no portal; `null` sem cobrança.
  RegistrationPaymentMethod? get _liveMethod => _pix != null
      ? RegistrationPaymentMethod.pix
      : (_card != null ? RegistrationPaymentMethod.card : null);

  String? get _livePaymentId => _pix?.paymentId ?? _card?.paymentId;

  /// Indicação que vale para a prévia. Código digitado e não aplicado é
  /// conferido só na cobrança — e ele vence o link —, então até lá não há
  /// desconto a prever.
  SquadCodeCheck get _squadPreview =>
      _squad.origin != 'code' && _squadCodeController.text.trim().isNotEmpty
          ? SquadCodeCheck.none
          : _squad;

  /// Prévia do desconto do código (o servidor confere e devolve o aplicado).
  int get _squadDiscountCents => squadDiscountPreviewCents(
        reaisToCents(_shareReais),
        _squadPreview.discountPct,
        _squadPreview.feePercent,
      );

  SquadOwnPerkOffer get _ownPerkOffer =>
      squadOwnPerkOffer(_ownPerk, amountType: widget.args.amountType);

  /// Parcela do próprio atleta: o desconto de embaixador dele incide só nela,
  /// mesmo pagando a dupla/equipe inteira.
  int get _ownShareCents {
    final own = widget.args.ownShareReais;
    if (own != null && own > 0) return reaisToCents(own);
    if (widget.args.amountType != 'full') return reaisToCents(_shareReais);
    final size = ref
            .read(
              tournamentRegistrationSnapshotProvider(
                widget.args.registrationId,
              ),
            )
            .valueOrNull
            ?.teamSize ??
        2;
    return reaisToCents(_shareReais / (size < 1 ? 1 : size));
  }

  /// Prévia do desconto do embaixador na própria parcela (o servidor devolve
  /// o aplicado em `squadPerkReais`).
  int get _perkDiscountCents => _ownPerkOffer == SquadOwnPerkOffer.discount
      ? squadOwnPerkDiscountCents(
          pct: _ownPerk!.pct,
          shareCents: _ownShareCents,
          chargeCents: reaisToCents(_shareReais),
          otherDiscountCents: _squadDiscountCents,
        )
      : 0;

  /// Código que vai na cobrança: o aplicado ou, sem ele, o que foi digitado
  /// (a cobrança confere). Vazio = a indicação por link, se houver, vale sozinha.
  String get _squadCodeForCharge => _squad.origin == 'code'
      ? (_squad.code ?? '')
      : _squadCodeController.text;

  /// Prévia da parte da taxa de serviço que o atleta paga por cima do preço
  /// (0 com o organizador pagando, ou enquanto a regra não chegou). Incide
  /// sobre o preço desta cobrança, nunca sobre o valor com desconto/cashback;
  /// depois da cobrança vale o `serviceFeeReais` que o servidor devolveu.
  int get _serviceFeeCents => athleteServiceFeeCents(_shareReais, _feeRule);

  TournamentServiceFeeRule get _feeRule =>
      ref
          .read(tournamentServiceFeeRuleProvider(widget.args.tournamentId))
          .valueOrNull ??
      TournamentServiceFeeRule.none;

  /// Prévia do Pix e do cartão: o cartão leva as taxas do cartão por cima
  /// do que o Pix cobraria (só se o torneio aceita cartão). Depois da
  /// cobrança vale o `chargedReais` que o servidor devolveu.
  RegistrationMethodQuote _methodQuote(CashbackCheckoutQuote cashbackQuote) =>
      registrationMethodQuote(
        pixCents: cashbackQuote.chargePreviewCents,
        cardFee: _acceptedMethods.contains(RegistrationPaymentMethod.card)
            ? _feeRule.cardFee
            : CardFeeTerms.none,
      );

  /// Prévia do cashback sobre o valor desta cobrança (parcela ou integral,
  /// o mesmo `chargeAmount` que a callable cobra), mais a parte da taxa de
  /// serviço do atleta e menos o desconto do código — o servidor aplica o
  /// saldo sobre o que sobra.
  CashbackCheckoutQuote _cashbackQuote(CashbackCheckoutContext? checkout) =>
      quoteCheckoutCashback(
        priceCents: reaisToCents(_shareReais) +
            _serviceFeeCents -
            _squadDiscountCents -
            _perkDiscountCents,
        checkout: checkout,
        useCashback: _useCashback,
      );

  @override
  void initState() {
    super.initState();
    _cpfController.addListener(_onCpfTextChanged);
    _squadCodeController.addListener(_onSquadCodeChanged);
    _rescheduleExpiries();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefillCpf());
  }

  void _onCpfTextChanged() {
    if (mounted) setState(() {});
  }

  /// Digitar (ou apagar) um código muda a prévia do desconto.
  void _onSquadCodeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _cpfController.removeListener(_onCpfTextChanged);
    _squadCodeController.removeListener(_onSquadCodeChanged);
    _cpfController.dispose();
    _squadCodeController.dispose();
    super.dispose();
  }

  String get _cpfDigits => CpfCnpjValidator.digitsOnly(_cpfController.text);

  bool get _hasValidCpf => CpfCnpjValidator.isValid(_cpfController.text);

  String? get _cpfHint =>
      CpfCnpjValidator.validationMessage(_cpfController.text);

  void _prefillCpf() {
    final saved = ref.read(athleteProfileProvider).valueOrNull?.cpfCnpj;
    if (saved != null && CpfCnpjValidator.isValid(saved)) {
      _cpfController.text = CpfCnpjValidator.formatDisplay(saved);
      if (mounted) setState(() {});
    }
  }

  Future<void> _saveCpfToProfileIfNeeded() async {
    if (!_saveCpf || !_hasValidCpf) return;
    final profile = ref.read(athleteProfileProvider).valueOrNull;
    if (profile == null) return;
    final digits = _cpfDigits;
    if (profile.cpfCnpj == digits) return;
    try {
      await ref
          .read(athleteProfileRepositoryProvider)
          .saveProfile(profile.copyWith(cpfCnpj: digits));
    } catch (_) {}
  }

  DateTime? _resolveHoldExpiresAt(TournamentRegistrationSnapshot? snap) {
    return snap?.holdExpiresAt ?? widget.args.holdExpiresAt;
  }

  DateTime? _resolveChargeExpiresAt() {
    return _pix?.expiresAt ?? _card?.expiresAt ?? widget.args.paymentExpiresAt;
  }

  DateTime? _effectiveDeadline(TournamentRegistrationSnapshot? snap) {
    return registrationEffectivePaymentDeadline(
      holdExpiresAt: _resolveHoldExpiresAt(snap),
      pixExpiresAt: _resolveChargeExpiresAt(),
    );
  }

  void _rescheduleExpiries() {
    final snap = ref
        .read(tournamentRegistrationSnapshotProvider(widget.args.registrationId))
        .valueOrNull;
    final deadline = _effectiveDeadline(snap);
    if (deadline == null) return;
    _scheduleExpiry(deadline);
  }

  Future<void> _loadCharge() async {
    final isCard = _method == RegistrationPaymentMethod.card;
    final snap = ref
        .read(tournamentRegistrationSnapshotProvider(widget.args.registrationId))
        .valueOrNull;
    final holdAt = _resolveHoldExpiresAt(snap);
    // Sem janela mínima o servidor recusa: melhor dizer aqui do que gastar uma
    // ida para voltar com o mesmo "não".
    if (!canRegeneratePix(holdExpiresAt: holdAt)) {
      setState(() {
        _chargeError = 'Não há mais tempo para concluir o pagamento. Volte à '
            'inscrição.';
        _loadingCharge = false;
      });
      return;
    }

    final cpfMsg = _cpfHint;
    if (!_hasValidCpf) {
      setState(() {
        _chargeError = cpfMsg ??
            (isCard
                ? 'Informe um CPF válido para pagar com cartão.'
                : 'Informe um CPF válido para gerar o PIX.');
        _loadingCharge = false;
      });
      return;
    }
    setState(() {
      _loadingCharge = true;
      _chargeError = null;
    });
    try {
      await _saveCpfToProfileIfNeeded();
      // Só pede o saldo com o switch ligado e algo a usar; o servidor
      // recalcula e devolve o valor aplicado de verdade.
      final useCashback = _cashbackQuote(
        ref.read(cashbackCheckoutContextProvider),
      ).sendUseCashback;
      final service = ref.read(paymentServiceProvider);
      if (isCard) {
        final card = await service.createTournamentRegistrationCardPayment(
          registrationId: widget.args.registrationId,
          cpfCnpj: _cpfDigits,
          amountType: widget.args.amountType,
          useCashback: useCashback,
          squadCode: _squadCodeForCharge,
        );
        if (!mounted) return;
        setState(() {
          _card = card;
          _loadingCharge = false;
        });
        _rescheduleExpiries();
        await _openCardCheckout();
        return;
      }
      final pix = await service.createTournamentRegistrationPixPayment(
        registrationId: widget.args.registrationId,
        cpfCnpj: _cpfDigits,
        amountType: widget.args.amountType,
        useCashback: useCashback,
        squadCode: _squadCodeForCharge,
      );
      if (!mounted) return;
      setState(() {
        _pix = pix;
        _loadingCharge = false;
      });
      _rescheduleExpiries();
      _startPixLiveActivity(pix);
    } on PaymentException catch (e) {
      if (!mounted) return;
      setState(() => _loadingCharge = false);
      await pushErrorFeedback(
        context,
        title: 'Não foi possível gerar a cobrança',
        description: e.message,
        primaryAction: FeedbackAction(
          label: 'Tentar novamente',
          onPressed: () => Navigator.of(context).pop(),
        ),
        secondaryAction: FeedbackAction(
          label: 'Voltar à inscrição',
          isPrimary: false,
          onPressed: () {
            Navigator.of(context).pop();
            _onBack();
          },
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingCharge = false);
      await pushErrorFeedback(
        context,
        title: isCard
            ? 'Não foi possível abrir o pagamento'
            : 'Não foi possível gerar o PIX',
        description: 'Tente novamente em instantes.',
        primaryAction: FeedbackAction(
          label: 'Tentar novamente',
          onPressed: () => Navigator.of(context).pop(),
        ),
        secondaryAction: FeedbackAction(
          label: 'Voltar à inscrição',
          isPrimary: false,
          onPressed: () {
            Navigator.of(context).pop();
            _onBack();
          },
        ),
      );
    }
  }

  /// NexaSquad: confirma a própria parcela com uma inscrição grátis do
  /// pacote, sem cobrança. O listener da inscrição também pode ver a parcela
  /// paga primeiro — quem chegar antes navega, uma vez só.
  Future<void> _confirmSquadFree() async {
    if (_confirmingFree || _loadingCharge) return;
    setState(() {
      _confirmingFree = true;
      _chargeError = null;
    });
    try {
      final result = await ref
          .read(paymentServiceProvider)
          .confirmSquadFreeTournamentRegistration(
            registrationId: widget.args.registrationId,
          );
      if (!mounted || _navigatedBack) return;
      _navigatedBack = true;
      _expiryTimer?.cancel();
      if (result.isPaid) {
        showAppSnackBar(context, 'Inscrição confirmada com sua inscrição grátis!');
        navigateToTournamentRegistrationSuccess(
          context,
          ref: ref,
          tournamentId: widget.args.tournamentId,
          registrationId: widget.args.registrationId,
          tournamentName: widget.args.tournamentName,
          categoryName: widget.args.categoryName,
        );
        return;
      }
      showAppSnackBar(
        context,
        'Sua parcela foi confirmada grátis. A inscrição confirma quando '
        'todos pagarem a sua parte.',
      );
      context.pop();
    } on PaymentException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível confirmar agora. Tente novamente.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _confirmingFree = false);
    }
  }

  /// Abre (ou reabre) o checkout do Asaas no navegador do app. A cobrança
  /// segue viva se o atleta fechar sem pagar: o painel deixa reabrir.
  Future<void> _openCardCheckout() async {
    final card = _card;
    if (card == null) return;
    try {
      await ref.read(paymentServiceProvider).openHostedCheckout(card.invoiceUrl);
    } on PaymentException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível abrir o pagamento. Tente de novo.',
        isError: true,
      );
    }
  }

  /// Mata a cobrança do cartão e devolve o seletor (o atleta pode ir de PIX).
  /// Se o cartão já tinha sido aprovado, o Asaas recusa apagar e o webhook
  /// confirma a vaga do mesmo jeito — a tela segue ouvindo a inscrição.
  Future<void> _cancelCardAndChooseAgain() async {
    _expiryTimer?.cancel();
    await _cancelPendingIfNeeded();
    if (!mounted) return;
    setState(() => _card = null);
    _rescheduleExpiries();
  }

  void _scheduleExpiry(DateTime expiresAt) {
    _expiryTimer?.cancel();
    final remaining = expiresAt.difference(DateTime.now());
    if (remaining.inSeconds <= 0) {
      unawaited(_handlePaymentNotCompleted());
      return;
    }
    _expiryTimer = Timer(remaining, () {
      if (mounted) unawaited(_handlePaymentNotCompleted());
    });
  }

  Future<void> _handlePaymentNotCompleted() async {
    if (_navigatedBack || _paymentFailed || _cancelling) return;
    setState(() => _paymentFailed = true);
    _expiryTimer?.cancel();
    _endPixLiveActivity(
      _deadlinePassed
          ? PixLiveActivityOutcome.expired
          : PixLiveActivityOutcome.dismissed,
    );
    // Checkout aberto numa cobrança que vai morrer: fecha antes de o atleta
    // digitar o cartão à toa.
    if (_card != null) {
      unawaited(ref.read(paymentServiceProvider).closeHostedCheckout());
    }
    await _cancelPendingIfNeeded();
  }

  DateTime? get _currentDeadline => _effectiveDeadline(
        ref
            .read(
              tournamentRegistrationSnapshotProvider(
                widget.args.registrationId,
              ),
            )
            .valueOrNull,
      );

  bool get _deadlinePassed {
    final deadline = _currentDeadline;
    return deadline != null && !DateTime.now().isBefore(deadline);
  }

  /// Card do Pix na Dynamic Island / tela bloqueada (iOS). Conta até o prazo
  /// efetivo (o menor entre a vaga e a cobrança), o mesmo do relógio da tela.
  void _startPixLiveActivity(ArenaBookingPixPaymentResult pix) {
    final context = pixLiveActivityRegistrationContext(
      tournamentName: widget.args.tournamentName,
      categoryName: widget.args.categoryName,
    );
    unawaited(
      ref.read(pixLiveActivityServiceProvider).start(
            PixLiveActivityRequest(
              paymentId: pix.paymentId,
              kind: PixLiveActivityKind.registration,
              amountReais: pix.chargedReais,
              summary: context.summary,
              detail: context.detail,
              createdAt: DateTime.now(),
              expiresAt: _currentDeadline ?? pix.expiresAt,
            ),
          ),
    );
  }

  void _endPixLiveActivity(PixLiveActivityOutcome outcome) {
    final paymentId = _pix?.paymentId;
    if (paymentId == null) return;
    unawaited(
      ref.read(pixLiveActivityServiceProvider).end(paymentId, outcome),
    );
  }

  Future<void> _cancelPendingIfNeeded() async {
    if (_cancelling) return;
    _cancelling = true;
    try {
      await ref.read(paymentServiceProvider).cancelPendingTournamentRegistrationPix(
            registrationId: widget.args.registrationId,
          );
    } catch (_) {
    } finally {
      _cancelling = false;
    }
  }

  void _onRegistrationUpdate(TournamentRegistrationSnapshot? snap) {
    if (_navigatedBack || _paymentFailed || snap == null) return;
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    final confirmed = snap.isPaid || snap.athleteSharePaid(uid);
    if (confirmed) _endPixLiveActivity(PixLiveActivityOutcome.paid);
    // Cartão aprovado com o checkout ainda na frente: fecha para o atleta ver
    // a confirmação.
    if (confirmed && _card != null) {
      unawaited(ref.read(paymentServiceProvider).closeHostedCheckout());
    }

    if (snap.isPaid) {
      _navigatedBack = true;
      _expiryTimer?.cancel();
      if (!mounted) return;
      // Solo pagou o total: a vaga está garantida, mas ainda falta o parceiro
      // — volta pra tela anterior (que mostra o convite; ele entra sem taxa)
      // em vez da confirmação genérica.
      if (snap.partnerPending) {
        showAppSnackBar(
          context,
          'Vaga garantida! Você pagou o total — convide seu parceiro, ele '
          'entra sem taxa.',
        );
        context.pop();
        return;
      }
      showAppSnackBar(context, 'Inscrição confirmada!');
      navigateToTournamentRegistrationSuccess(
        context,
        ref: ref,
        tournamentId: widget.args.tournamentId,
        registrationId: widget.args.registrationId,
        tournamentName: widget.args.tournamentName,
        categoryName: widget.args.categoryName,
        paymentId: _livePaymentId,
      );
      return;
    }

    if (!confirmed) return;
    _navigatedBack = true;
    _expiryTimer?.cancel();
    if (!mounted) return;
    // Copy neutra: vale para dupla e para equipe (trio+), onde faltam N cotas.
    showAppSnackBar(
      context,
      'Parcela paga. A inscrição confirma quando todos pagarem a sua parte.',
    );
    context.pop();
  }

  void _onBack() {
    if (context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(tournamentAccessStateProvider);
    final snap = ref
        .watch(tournamentRegistrationSnapshotProvider(widget.args.registrationId))
        .valueOrNull;

    ref.listen(
      tournamentRegistrationSnapshotProvider(widget.args.registrationId),
      (prev, next) {
        next.whenData((registration) {
          _onRegistrationUpdate(registration);
          if (!_navigatedBack && !_paymentFailed) {
            _rescheduleExpiries();
          }
        });
      },
    );

    if (!access.canAccess) {
      return Scaffold(
        backgroundColor: context.themeColors.canvas,
        appBar: BookingPixAppBar(
          onBack: _onBack,
          title: registrationChargePageTitle(_liveMethod),
        ),
        body: NexaReadableInset(
          builder: (_, inset) => Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.lg,
                AppSpacing.screenH,
                AppSpacing.xxl,
              ),
              children: [
                TournamentAccessBanner(
                  onboardingCompleted: access.onboardingCompleted,
                  blockMessage: access.blockMessage,
                  missingStepTitles: access.missingStepTitles,
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Regra da taxa de serviço: uma consulta ao abrir; reconstrói quando chega.
    ref.watch(tournamentServiceFeeRuleProvider(widget.args.tournamentId));
    final serviceFeeCents = _serviceFeeCents;

    final holdExpiresAt = _resolveHoldExpiresAt(snap);
    final hasHoldCountdown =
        holdExpiresAt != null && snap?.isPaid != true;
    final chargeExpiresAt = _resolveChargeExpiresAt();
    final displayExpiresAt = registrationEffectivePaymentDeadline(
      holdExpiresAt: holdExpiresAt,
      pixExpiresAt: chargeExpiresAt,
    );
    final liveMethod = _liveMethod;
    final showCharge = liveMethod != null && !_loadingCharge;
    final cashbackCtx = ref.watch(cashbackCheckoutContextProvider);
    final cashbackQuote = _cashbackQuote(cashbackCtx);
    final methodQuote = _methodQuote(cashbackQuote);
    final cardFeeCents = _method == RegistrationPaymentMethod.card
        ? methodQuote.cardFeeCents
        : 0;
    final liveSquadDiscountReais =
        _pix?.squadDiscountReais ?? _card?.squadDiscountReais ?? 0;
    final liveSquadPerkReais =
        _pix?.squadPerkReais ?? _card?.squadPerkReais ?? 0;
    final perkDiscountCents = _perkDiscountCents;
    final ownPerkOffer = _ownPerkOffer;
    final liveCashbackAppliedReais =
        _pix?.cashbackAppliedReais ?? _card?.cashbackAppliedReais ?? 0;
    final liveServiceFeeReais =
        _pix?.serviceFeeReais ?? _card?.serviceFeeReais ?? 0;
    final liveCardFeeReais = _card?.cardFeeReais ?? 0;

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      appBar: BookingPixAppBar(
        onBack: _onBack,
        title: registrationChargePageTitle(_liveMethod),
      ),
      body: NexaReadableInset(
        builder: (_, inset) => Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: _paymentFailed
              ? _buildFailedBody(context)
              : Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenH,
                          AppSpacing.lg,
                          AppSpacing.screenH,
                          AppSpacing.xxl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (hasHoldCountdown) ...[
                              RegistrationWizardNotice(
                                expiresAt: holdExpiresAt,
                                totalWindow: registrationHoldCountdownTotalWindow(
                                  holdMinutes: widget.args.holdMinutes,
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],
                            if (!showCharge) ...[
                              if (ownPerkOffer == SquadOwnPerkOffer.freeShare) ...[
                                _SquadFreeShareCard(
                                  remaining: _ownPerk?.remaining,
                                  loading: _confirmingFree,
                                  enabled: !_loadingCharge && !_confirmingFree,
                                  onConfirm: _confirmSquadFree,
                                ),
                                const SizedBox(height: 20),
                              ] else if (ownPerkOffer ==
                                      SquadOwnPerkOffer.freeOnlyOwnShare ||
                                  ownPerkOffer == SquadOwnPerkOffer.freeUsedUp) ...[
                                _SquadPerkNote(
                                  text: ownPerkOffer ==
                                          SquadOwnPerkOffer.freeUsedUp
                                      ? 'Suas inscrições grátis deste mês já foram '
                                          'usadas.'
                                      : 'Sua inscrição grátis do NexaSquad cobre só '
                                          'a sua parcela. Para usá-la, volte e '
                                          'escolha pagar só a sua parte.',
                                ),
                                const SizedBox(height: 16),
                              ],
                              RegistrationPaymentMethodPicker(
                                value: _method,
                                methods: _acceptedMethods,
                                amountReais: methodQuote.pixCents / 100,
                                cardFeeReais: methodQuote.cardFeeCents / 100,
                                enabled: !_loadingCharge,
                                onChanged: (m) => setState(() {
                                  _method = m;
                                  _chargeError = null;
                                }),
                              ),
                              SizedBox(height: 12),
                              Text(
                                '${widget.args.tournamentName} · ${widget.args.categoryName}',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: context.themeColors.onSurfaceMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                              SizedBox(height: 20),
                              if (cashbackCtx != null &&
                                  cashbackQuote.mode !=
                                      CashbackToggleMode.hidden) ...[
                                CheckoutCashbackToggle(
                                  priceCents: cashbackQuote.priceCents,
                                  availableCents: cashbackCtx.availableCents,
                                  config: cashbackCtx.config,
                                  value: _useCashback,
                                  enabled: !_loadingCharge,
                                  onChanged: (v) =>
                                      setState(() => _useCashback = v),
                                ),
                                const SizedBox(height: 20),
                              ],
                              BookingPixCpfField(
                                controller: _cpfController,
                                errorText: _cpfHint,
                                onSubmitted: _hasValidCpf ? _loadCharge : null,
                                helperText: _method ==
                                        RegistrationPaymentMethod.card
                                    ? 'Exigido pelo emissor da cobrança no cartão.'
                                    : 'Necessário pela legislação brasileira para '
                                        'emissão do PIX.',
                              ),
                              SizedBox(height: 12),
                              BookingPixSaveCpfTile(
                                value: _saveCpf,
                                onChanged: (v) => setState(() => _saveCpf = v),
                              ),
                              const SizedBox(height: 12),
                              SquadCodeField(
                                controller: _squadCodeController,
                                registrationId: widget.args.registrationId,
                                athleteUids: snap?.participantUids ?? const [],
                                enabled: !_loadingCharge && !_confirmingFree,
                                onChanged: (check) =>
                                    setState(() => _squad = check),
                                onOwnPerk: (perk) =>
                                    setState(() => _ownPerk = perk),
                              ),
                              if (_squadDiscountCents > 0 ||
                                  perkDiscountCents > 0 ||
                                  serviceFeeCents > 0 ||
                                  cardFeeCents > 0) ...[
                                const SizedBox(height: 16),
                                SquadCheckoutSummary(
                                  priceCents: reaisToCents(_shareReais),
                                  serviceFeeCents: serviceFeeCents,
                                  discountCents: _squadDiscountCents,
                                  discountLabel: _squadPreview.origin == 'code'
                                      ? 'Código ${_squadPreview.code}'
                                      : 'Indicação',
                                  ownPerkCents: perkDiscountCents,
                                  ownPerkLabel:
                                      'Benefício de embaixador '
                                      '(${squadPercent(_ownPerk?.pct ?? 0)})',
                                  cashbackCents: cashbackQuote.appliedPreviewCents,
                                  cardFeeCents: cardFeeCents,
                                  cardFeeLabel: 'Taxas do cartão',
                                  totalCents: methodQuote.totalCents(_method),
                                ),
                              ],
                              if (_chargeError != null) ...[
                                SizedBox(height: 16),
                                _PixErrorCard(
                                  message: _chargeError!,
                                  onRetry: _loadCharge,
                                ),
                              ],
                            ] else ...[
                              if (displayExpiresAt != null) ...[
                                BookingPixExpiryCard(
                                  expiresAt: displayExpiresAt,
                                  // A cobrança vale `chargedReais` (preço + taxa
                                  // de serviço − desconto − saldo).
                                  amountReais: _pix?.chargedReais ??
                                      _card?.chargedReais ??
                                      _shareReais,
                                ),
                                const SizedBox(height: 20),
                              ],
                              if (liveServiceFeeReais > 0) ...[
                                Text(
                                  'Inclui ${formatBRL(liveServiceFeeReais)} de '
                                  'taxa de serviço',
                                  key: const Key('service-fee-note'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.themeColors.onSurfaceMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (liveCardFeeReais > 0) ...[
                                Text(
                                  'Inclui ${formatBRL(liveCardFeeReais)} de '
                                  'taxas do cartão',
                                  key: const Key('card-fee-note'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.themeColors.onSurfaceMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (liveSquadDiscountReais > 0) ...[
                                Text(
                                  '${formatBRL(liveSquadDiscountReais)} de '
                                  'desconto pela indicação de embaixador',
                                  key: const Key('squad-discount-note'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.themeColors.win,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (liveSquadPerkReais > 0) ...[
                                Text(
                                  '${formatBRL(liveSquadPerkReais)} de desconto '
                                  'do seu benefício de embaixador',
                                  key: const Key('squad-perk-note'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.themeColors.win,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (liveCashbackAppliedReais > 0) ...[
                                CheckoutCashbackAppliedNote(
                                  appliedCents: reaisToCents(
                                    liveCashbackAppliedReais,
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              if (liveMethod == RegistrationPaymentMethod.card) ...[
                                RegistrationCardCheckoutPanel(
                                  amountReais: _card!.chargedReais,
                                  onOpen: _openCardCheckout,
                                ),
                                SizedBox(height: 16),
                                const BookingPixWaitingCard(),
                                SizedBox(height: 12),
                                TextButton(
                                  onPressed:
                                      _cancelling ? null : _cancelCardAndChooseAgain,
                                  child: Text(
                                    'Cancelar e trocar o meio de pagamento',
                                  ),
                                ),
                              ] else ...[
                                BookingPixQrCard(
                                  base64: _pix!.qrCodeBase64,
                                  payload: _pix!.qrCode,
                                ),
                                SizedBox(height: 16),
                                BookingPixCopyButton(
                                  onPressed: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: _pix!.qrCode),
                                    );
                                    if (!context.mounted) return;
                                    showAppSnackBar(context, 'Código PIX copiado.');
                                  },
                                ),
                                SizedBox(height: 16),
                                const BookingPixWaitingCard(),
                                SizedBox(height: 12),
                                TextButton(
                                  onPressed: _cancelling
                                      ? null
                                      : () async {
                                          await _handlePaymentNotCompleted();
                                          if (!context.mounted) return;
                                          context.pop();
                                        },
                                  child: Text('Voltar sem pagar'),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (!showCharge)
                      BookingPixGenerateBar(
                        enabled: _hasValidCpf && !_confirmingFree,
                        loading: _loadingCharge,
                        onPressed: _loadCharge,
                        label: registrationChargeButtonLabel(
                          _method,
                          chargeReais: methodQuote.totalCents(_method) / 100,
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildFailedBody(BuildContext context) {
    final snap = ref
        .read(tournamentRegistrationSnapshotProvider(widget.args.registrationId))
        .valueOrNull;
    final holdAt = _resolveHoldExpiresAt(snap);
    // Faltando menos que a janela mínima, um novo código seria recusado — a
    // vaga acabou junto com a cobrança, mesmo que o relógio ainda não tenha
    // zerado.
    final outOfTime = !canRegeneratePix(holdExpiresAt: holdAt);
    final isCard = _method == RegistrationPaymentMethod.card;
    return FeedbackPage.error(
      title: outOfTime
          ? 'Prazo da vaga encerrado'
          : (isCard ? 'Pagamento expirado' : 'PIX expirado'),
      description: outOfTime
          ? 'Não há mais tempo para concluir o pagamento e sua vaga será '
              'liberada. Volte à inscrição se ainda houver vagas.'
          : (isCard
              ? 'O tempo para pagar acabou. Abra um novo pagamento na tela '
                  'de inscrição.'
              : 'Gere um novo código na tela de inscrição.'),
      primaryAction: FeedbackAction(
        label: 'Voltar à inscrição',
        onPressed: _onBack,
      ),
    );
  }
}

/// NexaSquad: inscrição grátis do pacote disponível — confirma a própria
/// parcela sem pagar, acima dos meios de pagamento.
class _SquadFreeShareCard extends StatelessWidget {
  const _SquadFreeShareCard({
    required this.remaining,
    required this.loading,
    required this.enabled,
    required this.onConfirm,
  });

  final int? remaining;
  final bool loading;
  final bool enabled;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final remainingLabel = squadFreeRemainingLabel(remaining);
    return Container(
      key: const Key('squad-free-share'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.win.withValues(alpha: 0.07),
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: AppColors.win.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Inscrição grátis do NexaSquad',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Como embaixador, você confirma sua parcela sem pagar nada.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceMuted,
              height: 1.35,
            ),
          ),
          if (remainingLabel != null) ...[
            const SizedBox(height: 4),
            Text(
              remainingLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.win,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('squad-free-confirm'),
            onPressed: enabled ? onConfirm : null,
            child: loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Confirmar grátis'),
          ),
          const SizedBox(height: 8),
          Text(
            'ou pague normalmente abaixo',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso curto do benefício do embaixador (gratuidade esgotada ou que não
/// cobre a dupla/equipe inteira).
class _SquadPerkNote extends StatelessWidget {
  const _SquadPerkNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      key: const Key('squad-perk-free-note'),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: context.themeColors.onSurfaceMuted,
            height: 1.35,
          ),
    );
  }
}

class _PixErrorCard extends StatelessWidget {
  const _PixErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.themeColors.surfaceRaised,
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: AppColors.live.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.themeColors.onSurface),
            ),
            SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: onRetry,
              child: Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Resumo com o desconto da indicação (App 07): prévia — o valor de verdade
/// volta na cobrança.
