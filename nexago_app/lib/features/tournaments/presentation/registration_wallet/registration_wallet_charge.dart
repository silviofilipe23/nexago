import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/live_activity/pix_live_activity_models.dart';
import '../../../../core/live_activity/pix_live_activity_service.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../../core/validation/cpf_cnpj.dart';
import '../../../arenas/data/payment_service.dart';
import '../../../arenas/domain/payment_providers.dart';
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../../cashback/application/cashback_providers.dart';
import '../../../cashback/domain/cashback_rules.dart';
import '../../../squad/domain/squad_rules.dart';
import '../../data/tournament_registration_service.dart';
import '../../domain/registration_payment_method.dart';
import '../../domain/registration_shell_logic.dart';
import '../../domain/registration_spot/registration_spot_providers.dart';
import '../../domain/registration_wallet/wallet_copy.dart';
import '../../domain/registration_wallet/wallet_price.dart';
import '../../domain/registration_wallet/wallet_scene.dart';
import '../../domain/tournament_registration_logic.dart';
import '../../domain/tournament_registration_navigation.dart';
import '../../domain/tournament_registration_pix_args.dart';
import '../../domain/tournament_registration_providers.dart';
import '../../domain/tournament_service_fee.dart';
import '../widgets/registration_wallet/wallet_view_data.dart';
import 'registration_wallet_page.dart';
import 'registration_wallet_squad.dart';

/// A cobrança online da inscrição: Pix (código no app) ou cartão à vista
/// (checkout hospedado do Asaas).
///
/// Tudo o que decide dinheiro mora aqui, e só aqui: a prévia, a cobrança, o
/// prazo, o cancelamento e a escuta da inscrição. A tela desenha o resultado.
mixin RegistrationWalletCharge
    on ConsumerState<RegistrationWalletPage>, RegistrationWalletSquad {
  /// Quanto "Inscrição confirmada" fica na tela antes de seguir.
  static const Duration confirmedPause = Duration(milliseconds: 1800);

  final cpfController = TextEditingController();
  ArenaBookingPixPaymentResult? pix;
  CardCheckoutPaymentResult? cardCharge;

  /// Meio escolhido: o primeiro aceito pelo torneio (Pix, se aceito).
  late RegistrationPaymentMethod method = acceptedMethods.first;
  late String _chosenAmountType = args.amountType;

  /// O que a cobrança viva cobriu: a escolha não muda por baixo dela.
  String? _chargedAmountType;
  bool _isAmountSettled = false;

  bool isLoadingCharge = false;
  WalletNoticeData? notice;
  bool _hasNavigated = false;
  bool isExpired = false;
  bool isCancelling = false;

  /// Cancelada aqui: nada mais vence nem se cobra.
  bool isReservationCancelled = false;
  bool saveCpf = true;
  bool _hasTouchedCpf = false;

  /// "Usar meu cashback" — começa desligado: o atleta escolhe gastar.
  bool useCashback = false;
  bool isConfirmingFree = false;
  bool hasUsedFree = false;

  Timer? _expiryTimer;
  Timer? _farewellTimer;

  /// O prazo da cobrança que veio pela rota já passou: não conta mais.
  bool _hasRouteChargeLapsed = false;

  /// A última cobrança desta sessão, viva ou não: a confirmação ouve o
  /// cashback dela.
  String? _lastPaymentId;

  bool _isPaid = false;

  /// Já se viu esta inscrição por pagar: a virada acontece na tela.
  bool _hasSeenUnpaid = false;
  bool _isFinishing = false;

  /// A confirmação já foi mostrada antes: a cena fica, sem navegar de novo.
  bool isRevisit = false;

  TournamentRegistrationPixArgs get args => widget.args;

  /// Convite vivo ao parceiro: enquanto existe, a vaga espera a resposta.
  bool get hasLivePartnerInvite;

  /// O preço da categoria, quando o torneio já carregou.
  TournamentRegistrationQuote? get quote;

  DateTime now() => ref.read(registrationSpotClockProvider)();

  TournamentRegistrationSnapshot? get snapshot => ref
      .read(tournamentRegistrationSnapshotProvider(args.registrationId))
      .valueOrNull;

  // ── quanto ───────────────────────────────────────────────────────────────

  /// Preço de cada escolha; `null` quando não dá para saber (rota restaurada
  /// sem o torneio). Nunca é estimado.
  double? amountReaisFor(String type) {
    if (type == args.amountType) return args.shareAmountReais;
    final quote = this.quote;
    if (quote != null) {
      return type == 'full' ? quote.displayTotal : quote.shareAmount;
    }
    final own = args.ownShareReais;
    return type == 'share' && own != null && own > 0 ? own : null;
  }

  bool get canPayFull {
    final snap = snapshot;
    return snap == null ||
        walletCanPayFull(
          paidAmount: snap.paidAmount,
          sharePaidUids: snap.sharePaidUids,
        );
  }

  /// 'share' (parcela do atleta) ou 'full' (a dupla/equipe inteira). Alguém
  /// pagou a parte dele: o servidor recusa a inteira, então só resta a parcela.
  String get amountType {
    final charged = _chargedAmountType;
    if (charged != null) return charged;
    final isFullRefused =
        _chosenAmountType == 'full' &&
        !canPayFull &&
        quote?.teamSize != 1 &&
        amountReaisFor('share') != null;
    return isFullRefused ? 'share' : _chosenAmountType;
  }

  double get shareReais => amountReaisFor(amountType) ?? args.shareAmountReais;

  /// Pré-seleção one-shot quando o snapshot (e o torneio) chega: solo de dupla
  /// entra em 'full' — quem veio sem parceiro veio garantir a vaga.
  void settleInitialAmount() {
    final snap = snapshot;
    if (snap == null || _isAmountSettled || !widget.isAmountOpen) return;
    final quote = this.quote;
    if (quote == null) return;
    _isAmountSettled = true;
    _chosenAmountType = initialRegistrationPaymentType(
      awaitingSoloPartner: registrationAwaitingSoloPartner(
        snap: snap,
        isFullyPaid: snap.isPaid,
      ),
      isTeamCategory: quote.isTeamCategory,
      isIndividual: quote.teamSize == 1,
    );
  }

  void chooseAmount(String type) {
    if (isBusy || liveMethod != null || type == amountType) return;
    setState(() {
      _isAmountSettled = true;
      _chosenAmountType = type;
      notice = null;
    });
  }

  void chooseMethod(RegistrationPaymentMethod next) {
    if (isBusy || liveMethod != null) return;
    setState(() {
      method = next;
      notice = null;
    });
  }

  void toggleCashback() {
    if (isBusy || liveMethod != null) return;
    setState(() => useCashback = !useCashback);
  }

  void dismissNotice() => setState(() => notice = null);

  // ── a conta ──────────────────────────────────────────────────────────────

  /// Meios que o organizador aceita; lista vazia (não deveria vir) = os dois.
  List<RegistrationPaymentMethod> get acceptedMethods =>
      args.onlinePaymentMethods.isEmpty
      ? allRegistrationPaymentMethods
      : args.onlinePaymentMethods;

  /// Meio da cobrança viva — uma por vez, como no portal; `null` sem cobrança.
  RegistrationPaymentMethod? get liveMethod => pix != null
      ? RegistrationPaymentMethod.pix
      : (cardCharge != null ? RegistrationPaymentMethod.card : null);

  bool get isBusy => isLoadingCharge || isConfirmingFree || isCancelling;

  /// Prévia do desconto do código (o servidor confere e devolve o aplicado).
  int _squadDiscountCents(double priceReais) => squadDiscountPreviewCents(
    reaisToCents(priceReais),
    squadPreview.discountPct,
    squadPreview.feePercent,
  );

  SquadOwnPerkOffer get ownPerkOffer =>
      squadOwnPerkOffer(ownPerk, amountType: amountType);

  /// Parcela do próprio atleta: o desconto de embaixador dele incide só nela,
  /// mesmo pagando a dupla/equipe inteira.
  int _ownShareCents(String type, double priceReais) {
    final own = args.ownShareReais;
    if (own != null && own > 0) return reaisToCents(own);
    if (type != 'full') return reaisToCents(priceReais);
    final size = snapshot?.teamSize ?? 2;
    return reaisToCents(priceReais / (size < 1 ? 1 : size));
  }

  /// Prévia do desconto do embaixador na própria parcela (o servidor devolve
  /// o aplicado em `squadPerkReais`).
  int _perkDiscountCents(String type, double priceReais) {
    final perk = ownPerk;
    if (perk == null ||
        squadOwnPerkOffer(perk, amountType: type) !=
            SquadOwnPerkOffer.discount) {
      return 0;
    }
    return squadOwnPerkDiscountCents(
      pct: perk.pct,
      shareCents: _ownShareCents(type, priceReais),
      chargeCents: reaisToCents(priceReais),
      otherDiscountCents: _squadDiscountCents(priceReais),
    );
  }

  /// Prévia da parte da taxa de serviço que o atleta paga por cima do preço
  /// (0 com o organizador pagando, ou enquanto a regra não chegou). Incide
  /// sobre o preço desta cobrança, nunca sobre o valor com desconto/cashback;
  /// depois da cobrança vale o `serviceFeeReais` que o servidor devolveu.
  int _serviceFeeCents(double priceReais) =>
      athleteServiceFeeCents(priceReais, _feeRule);

  TournamentServiceFeeRule get _feeRule =>
      ref
          .read(tournamentServiceFeeRuleProvider(args.tournamentId))
          .valueOrNull ??
      TournamentServiceFeeRule.none;

  /// Prévia do Pix e do cartão: o cartão leva as taxas do cartão por cima
  /// do que o Pix cobraria (só se o torneio aceita cartão). Depois da
  /// cobrança vale o `chargedReais` que o servidor devolveu.
  RegistrationMethodQuote _methodQuote(CashbackCheckoutQuote cashbackQuote) =>
      registrationMethodQuote(
        pixCents: cashbackQuote.chargePreviewCents,
        cardFee: acceptedMethods.contains(RegistrationPaymentMethod.card)
            ? _feeRule.cardFee
            : CardFeeTerms.none,
      );

  /// Prévia do cashback sobre o valor desta cobrança (parcela ou integral,
  /// o mesmo `chargeAmount` que a callable cobra), mais a parte da taxa de
  /// serviço do atleta e menos o desconto do código — o servidor aplica o
  /// saldo sobre o que sobra.
  CashbackCheckoutQuote cashbackQuoteFor(String type, double priceReais) =>
      quoteCheckoutCashback(
        priceCents:
            reaisToCents(priceReais) +
            _serviceFeeCents(priceReais) -
            _squadDiscountCents(priceReais) -
            _perkDiscountCents(type, priceReais),
        checkout: ref.read(cashbackCheckoutContextProvider),
        useCashback: useCashback,
      );

  /// A conta que a tela mostra antes de cobrar, para qualquer escolha.
  WalletPrice? previewPrice(String type, RegistrationPaymentMethod method) {
    final price = amountReaisFor(type);
    if (price == null) return null;
    final cashback = cashbackQuoteFor(type, price);
    final quote = _methodQuote(cashback);
    return WalletPrice(
      priceCents: reaisToCents(price),
      serviceFeeCents: _serviceFeeCents(price),
      codeDiscountCents: _squadDiscountCents(price),
      perkDiscountCents: _perkDiscountCents(type, price),
      cashbackCents: cashback.appliedPreviewCents,
      cardFeeCents: method == RegistrationPaymentMethod.card
          ? quote.cardFeeCents
          : 0,
      totalCents: quote.totalCents(method),
    );
  }

  /// A conta da cobrança viva, toda do servidor.
  WalletPrice? get chargedPrice {
    final pix = this.pix;
    if (pix != null) {
      return WalletPrice.charged(
        priceReais: pix.amountToPayNowReais,
        chargedReais: pix.chargedReais,
        serviceFeeReais: pix.serviceFeeReais,
        codeDiscountReais: pix.squadDiscountReais,
        perkDiscountReais: pix.squadPerkReais,
        cashbackReais: pix.cashbackAppliedReais,
      );
    }
    final card = cardCharge;
    if (card == null) return null;
    return WalletPrice.charged(
      priceReais: card.amountReais,
      chargedReais: card.chargedReais,
      serviceFeeReais: card.serviceFeeReais,
      codeDiscountReais: card.squadDiscountReais,
      perkDiscountReais: card.squadPerkReais,
      cashbackReais: card.cashbackAppliedReais,
      cardFeeReais: card.cardFeeReais,
    );
  }

  // ── CPF ──────────────────────────────────────────────────────────────────

  String get cpfDigits => CpfCnpjValidator.digitsOnly(cpfController.text);

  bool get hasValidCpf => CpfCnpjValidator.isValid(cpfController.text);

  String? get cpfHint => CpfCnpjValidator.validationMessage(cpfController.text);

  /// Guardar só faz sentido se for diferente do que já está no perfil.
  bool get canSaveCpf =>
      cpfDigits.isEmpty ||
      ref.read(athleteProfileProvider).valueOrNull?.cpfCnpj != cpfDigits;

  void _onCpfTextChanged() {
    if (mounted) setState(() {});
  }

  /// A pessoa mexeu no campo: o perfil que chegar depois não sobrescreve.
  void onCpfEdited() => _hasTouchedCpf = true;

  /// O perfil pode chegar depois da tela.
  void prefillCpf() {
    if (_hasTouchedCpf || cpfController.text.isNotEmpty) return;
    final saved = ref.read(athleteProfileProvider).valueOrNull?.cpfCnpj;
    if (saved != null && CpfCnpjValidator.isValid(saved)) {
      cpfController.text = CpfCnpjValidator.formatDisplay(saved);
    }
  }

  Future<void> _saveCpfToProfileIfNeeded() async {
    if (!saveCpf || !hasValidCpf) return;
    final profile = ref.read(athleteProfileProvider).valueOrNull;
    if (profile == null) return;
    final digits = cpfDigits;
    if (profile.cpfCnpj == digits) return;
    try {
      await ref
          .read(athleteProfileRepositoryProvider)
          .saveProfile(profile.copyWith(cpfCnpj: digits));
    } catch (_) {}
  }

  // ── prazo ────────────────────────────────────────────────────────────────

  DateTime? resolveHoldExpiresAt(TournamentRegistrationSnapshot? snap) =>
      snap == null ? args.holdExpiresAt : snap.holdExpiresAt;

  DateTime? _resolveChargeExpiresAt() =>
      pix?.expiresAt ??
      cardCharge?.expiresAt ??
      (_hasRouteChargeLapsed ? null : args.paymentExpiresAt);

  DateTime? _effectiveDeadline(TournamentRegistrationSnapshot? snap) =>
      registrationEffectivePaymentDeadline(
        holdExpiresAt: resolveHoldExpiresAt(snap),
        pixExpiresAt: _resolveChargeExpiresAt(),
      );

  DateTime? get _currentDeadline => _effectiveDeadline(snapshot);

  /// O relógio da tela. Sem cobrança viva, só há contagem com prazo de vaga e
  /// sem convite esperando resposta.
  DateTime? get visibleDeadline {
    if (liveMethod == null &&
        (hasLivePartnerInvite || resolveHoldExpiresAt(snapshot) == null)) {
      return null;
    }
    return _currentDeadline;
  }

  /// Sem a folga mínima o servidor não abre cobrança nova.
  bool get hasTimeToCharge => canRegeneratePix(
    holdExpiresAt: resolveHoldExpiresAt(snapshot),
    now: now(),
  );

  bool get _deadlinePassed {
    final deadline = _currentDeadline;
    return deadline != null && !now().isBefore(deadline);
  }

  void rescheduleExpiries() {
    _expiryTimer?.cancel();
    if (_isPaid || isReservationCancelled) return;
    // Convite esperando resposta: a vaga acompanha o convite, não o relógio.
    if (liveMethod == null && hasLivePartnerInvite) return;
    final deadline = _currentDeadline;
    if (deadline == null) return;
    if (isExpired) {
      // O organizador esticou o prazo com a tela aberta.
      if (_deadlinePassed) return;
      setState(() => isExpired = false);
    }
    _scheduleExpiry(deadline);
  }

  void _scheduleExpiry(DateTime expiresAt) {
    final remaining = expiresAt.difference(now());
    if (remaining.inSeconds <= 0) {
      unawaited(_handlePaymentNotCompleted());
      return;
    }
    _expiryTimer = Timer(remaining, () {
      if (mounted) unawaited(_handlePaymentNotCompleted());
    });
  }

  /// O prazo passou. Dando tempo de abrir outra cobrança, volta à escolha com
  /// o aviso; senão, a vaga acabou.
  Future<void> _handlePaymentNotCompleted() async {
    if (_hasNavigated || _isPaid || isExpired || isCancelling) return;
    // Cobrança a caminho: cancelar agora mataria a nova. Ela remarca o prazo
    // quando chega, ou quando falha.
    if (isLoadingCharge) return;
    _expiryTimer?.cancel();
    _endPixLiveActivity(
      _deadlinePassed
          ? PixLiveActivityOutcome.expired
          : PixLiveActivityOutcome.dismissed,
    );
    // Checkout aberto numa cobrança que vai morrer: fecha antes de o atleta
    // digitar o cartão à toa.
    final wasCard = cardCharge != null;
    if (wasCard) {
      unawaited(ref.read(paymentServiceProvider).closeHostedCheckout());
    }
    final canRetry = hasTimeToCharge;
    setState(() {
      _hasRouteChargeLapsed = true;
      _clearCharge();
      isExpired = !canRetry;
      notice = canRetry
          ? WalletNoticeData(
              wasCard ? WalletCopy.checkoutLapsed : WalletCopy.chargeLapsed,
              isError: false,
            )
          : null;
    });
    await _cancelPendingIfNeeded();
    if (mounted) rescheduleExpiries();
  }

  // ── cobrar ───────────────────────────────────────────────────────────────

  Future<void> loadCharge() async {
    // Uma cobrança por vez: toque duplo, ou deslizar e tocar, param aqui.
    if (isBusy || liveMethod != null || isReservationCancelled) return;
    final isCard = method == RegistrationPaymentMethod.card;
    // Sem janela mínima o servidor recusa: melhor dizer aqui do que gastar uma
    // ida para voltar com o mesmo "não".
    if (!hasTimeToCharge) {
      setState(() {
        notice = const WalletNoticeData(
          'Não há mais tempo para concluir o pagamento. Volte à inscrição.',
        );
      });
      return;
    }

    if (!hasValidCpf) {
      setState(() {
        notice = WalletNoticeData(
          cpfHint ??
              (isCard
                  ? 'Informe um CPF válido para pagar com cartão.'
                  : 'Informe um CPF válido para gerar o Pix.'),
        );
      });
      return;
    }
    final type = amountType;
    setState(() {
      isLoadingCharge = true;
      notice = null;
    });
    try {
      await _saveCpfToProfileIfNeeded();
      // Só pede o saldo com o switch ligado e algo a usar; o servidor
      // recalcula e devolve o valor aplicado de verdade.
      final useCashback = cashbackQuoteFor(type, shareReais).sendUseCashback;
      final service = ref.read(paymentServiceProvider);
      if (isCard) {
        final card = await service.createTournamentRegistrationCardPayment(
          registrationId: args.registrationId,
          cpfCnpj: cpfDigits,
          amountType: type,
          useCashback: useCashback,
          squadCode: squadCodeForCharge,
        );
        if (!mounted) return;
        setState(() {
          cardCharge = card;
          _onCharged(card.paymentId, type);
        });
        rescheduleExpiries();
        await openCardCheckout();
        return;
      }
      final pix = await service.createTournamentRegistrationPixPayment(
        registrationId: args.registrationId,
        cpfCnpj: cpfDigits,
        amountType: type,
        useCashback: useCashback,
        squadCode: squadCodeForCharge,
      );
      if (!mounted) return;
      setState(() {
        this.pix = pix;
        _onCharged(pix.paymentId, type);
      });
      rescheduleExpiries();
      // Chegou depois do prazo: já foi desfeita, nada a acompanhar.
      if (this.pix != null) _startPixLiveActivity(pix);
    } on PaymentException catch (e) {
      _failCharge(e.message);
    } catch (_) {
      _failCharge(
        isCard
            ? 'Não foi possível abrir o pagamento. Tente novamente em '
                  'instantes.'
            : 'Não foi possível gerar o Pix. Tente novamente em instantes.',
      );
    }
  }

  void _onCharged(String paymentId, String type) {
    isLoadingCharge = false;
    _lastPaymentId = paymentId;
    _chargedAmountType = type;
  }

  void _failCharge(String message) {
    if (!mounted) return;
    setState(() {
      isLoadingCharge = false;
      notice = WalletNoticeData(message);
    });
    rescheduleExpiries();
  }

  void _clearCharge() {
    pix = null;
    cardCharge = null;
    _chargedAmountType = null;
  }

  /// NexaSquad: confirma a própria parcela com uma inscrição grátis do
  /// pacote, sem cobrança. Quem diz que valeu é a inscrição: o retorno só
  /// mantém o botão ocupado até ela chegar.
  Future<void> confirmSquadFree() async {
    if (isBusy || liveMethod != null) return;
    setState(() {
      isConfirmingFree = true;
      notice = null;
    });
    try {
      await ref
          .read(paymentServiceProvider)
          .confirmSquadFreeTournamentRegistration(
            registrationId: args.registrationId,
          );
      if (!mounted) return;
      setState(() => hasUsedFree = true);
      return;
    } on PaymentException catch (e) {
      if (!mounted) return;
      notice = WalletNoticeData(e.message);
    } catch (_) {
      if (!mounted) return;
      notice = const WalletNoticeData(
        'Não foi possível confirmar agora. Tente novamente.',
      );
    }
    setState(() => isConfirmingFree = false);
  }

  /// Abre (ou reabre) o checkout do Asaas no navegador do app. A cobrança
  /// segue viva se o atleta fechar sem pagar: o cartão deixa reabrir.
  Future<void> openCardCheckout() async {
    final card = cardCharge;
    if (card == null) return;
    try {
      await ref
          .read(paymentServiceProvider)
          .openHostedCheckout(card.invoiceUrl);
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

  /// Mata a cobrança viva e devolve a escolha, já no outro meio. Se o
  /// pagamento já tinha sido aprovado, o Asaas recusa apagar e o webhook
  /// confirma a vaga do mesmo jeito — a tela segue ouvindo a inscrição.
  Future<void> cancelChargeAndChooseAgain() async {
    if (isBusy || liveMethod == null) return;
    final previous = liveMethod;
    _expiryTimer?.cancel();
    _endPixLiveActivity(PixLiveActivityOutcome.dismissed);
    if (cardCharge != null) {
      unawaited(ref.read(paymentServiceProvider).closeHostedCheckout());
    }
    final cancelled = _cancelPendingIfNeeded();
    setState(() {});
    await cancelled;
    if (!mounted || _isPaid) return;
    setState(() {
      _chosenAmountType = amountType;
      _clearCharge();
      notice = null;
      method = acceptedMethods.firstWhere(
        (m) => m != previous,
        orElse: () => method,
      );
    });
    rescheduleExpiries();
  }

  /// A reserva foi cancelada: nada mais a cobrar.
  void onReservationCancelled() {
    isReservationCancelled = true;
    _expiryTimer?.cancel();
    _endPixLiveActivity(PixLiveActivityOutcome.dismissed);
    if (cardCharge != null) {
      unawaited(ref.read(paymentServiceProvider).closeHostedCheckout());
    }
    setState(_clearCharge);
  }

  Future<void> _cancelPendingIfNeeded() async {
    if (isCancelling) return;
    isCancelling = true;
    try {
      await ref
          .read(paymentServiceProvider)
          .cancelPendingTournamentRegistrationPix(
            registrationId: args.registrationId,
          );
    } catch (_) {
    } finally {
      isCancelling = false;
      if (mounted) setState(() {});
    }
  }

  // ── Live Activity ────────────────────────────────────────────────────────

  /// Card do Pix na Dynamic Island / tela bloqueada (iOS). Conta até o prazo
  /// efetivo (o menor entre a vaga e a cobrança), o mesmo do relógio da tela.
  void _startPixLiveActivity(ArenaBookingPixPaymentResult pix) {
    final context = pixLiveActivityRegistrationContext(
      tournamentName: args.tournamentName,
      categoryName: args.categoryName,
    );
    unawaited(
      ref
          .read(pixLiveActivityServiceProvider)
          .start(
            PixLiveActivityRequest(
              paymentId: pix.paymentId,
              kind: PixLiveActivityKind.registration,
              amountReais: pix.chargedReais,
              summary: context.summary,
              detail: context.detail,
              createdAt: now(),
              expiresAt: _currentDeadline ?? pix.expiresAt,
            ),
          ),
    );
  }

  void _endPixLiveActivity(PixLiveActivityOutcome outcome) {
    final paymentId = pix?.paymentId;
    if (paymentId == null) return;
    unawaited(ref.read(pixLiveActivityServiceProvider).end(paymentId, outcome));
  }

  // ── a inscrição diz se pagou ─────────────────────────────────────────────

  void onRegistrationUpdate(TournamentRegistrationSnapshot? snap) {
    if (_hasNavigated || snap == null) return;
    settleInitialAmount();
    onSquadAthletes(snap.participantUids);
    final uid = ref.read(authServiceProvider).currentUser?.uid ?? '';
    final confirmed =
        snap.isPaid || (uid.isNotEmpty && snap.athleteSharePaid(uid));
    final wasPaid = _isPaid;
    _isPaid = confirmed;
    if (confirmed && !wasPaid) {
      _expiryTimer?.cancel();
      _endPixLiveActivity(PixLiveActivityOutcome.paid);
      // Cartão aprovado com o checkout ainda na frente: fecha para o atleta
      // ver a confirmação.
      if (cardCharge != null) {
        unawaited(ref.read(paymentServiceProvider).closeHostedCheckout());
      }
      isConfirmingFree = false;
      notice = null;
    }
    // Solo que pagou o total: a vaga está garantida, mas ainda falta a dupla.
    // A tela fica, com o convite; quem entrar não paga.
    if (snap.isPaid && !snap.partnerPending) {
      _finish();
    } else {
      _hasSeenUnpaid = true;
    }
    if (mounted) setState(() {});
    if (!confirmed) rescheduleExpiries();
  }

  /// Aberta já paga: segue direto, sem a cena.
  bool get isLeavingAtOnce => _isFinishing && !_hasSeenUnpaid && !isRevisit;

  /// Confirmada e paga: a tela de sucesso é o destino, e só uma vez.
  void _finish() {
    if (_isFinishing) return;
    _isFinishing = true;
    final handled = ref.read(
      tournamentRegistrationSuccessHandledIdsProvider.notifier,
    );
    if (handled.isHandled(args.registrationId)) {
      isRevisit = true;
      return;
    }
    // Marca antes da pausa: outra superfície que ouça a mesma inscrição não
    // navega por baixo — e sem o `paymentId`, que só esta tela conhece.
    handled.markHandled(args.registrationId);
    if (_hasSeenUnpaid) {
      _farewellTimer = Timer(confirmedPause, goToSuccess);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => goToSuccess());
  }

  void goToSuccess() {
    _farewellTimer?.cancel();
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    navigateToTournamentRegistrationSuccess(
      context,
      ref: ref,
      tournamentId: args.tournamentId,
      registrationId: args.registrationId,
      tournamentName: args.tournamentName,
      categoryName: args.categoryName,
      paymentId: _lastPaymentId,
    );
  }

  void startCharge() => cpfController.addListener(_onCpfTextChanged);

  void disposeCharge() {
    _expiryTimer?.cancel();
    _farewellTimer?.cancel();
    cpfController
      ..removeListener(_onCpfTextChanged)
      ..dispose();
  }
}
