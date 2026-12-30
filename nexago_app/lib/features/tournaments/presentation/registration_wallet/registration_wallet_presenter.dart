import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/formatting/app_currency_format.dart';
import '../../../../core/profiles/app_user_profile.dart';
import '../../../cashback/application/cashback_providers.dart';
import '../../../cashback/domain/cashback_rules.dart';
import '../../../cashback/presentation/cashback_copy.dart';
import '../../../squad/domain/squad_rules.dart';
import '../../domain/registration_payment_method.dart';
import '../../domain/registration_shell_logic.dart';
import '../../domain/registration_wallet/wallet_copy.dart';
import '../../domain/registration_wallet/wallet_deadline.dart';
import '../../domain/registration_wallet/wallet_price.dart';
import '../../domain/registration_wallet/wallet_scene.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_discovery_models.dart';
import '../../domain/tournament_registration_logic.dart';
import '../../domain/tournament_registration_providers.dart';
import '../widgets/registration_spot/spot_photo.dart';
import '../widgets/registration_wallet/wallet_view_data.dart';
import 'registration_wallet_charge.dart';
import 'registration_wallet_page.dart';
import 'registration_wallet_squad.dart';

/// Traduz a cobrança para o que a carteira desenha. Só lê: nenhum valor nasce
/// aqui.
mixin RegistrationWalletPresenter
    on
        ConsumerState<RegistrationWalletPage>,
        RegistrationWalletSquad,
        RegistrationWalletCharge {
  ValueNotifier<DateTime> get clock;
  bool get isDocumentOpen;
  bool get isExiting;
  TournamentDetail? get tournament;
  TournamentCategoryOffer? get category;

  /// Com inscrição grátis à mão, ela vem na frente até a pessoa preferir pagar.
  bool _prefersPaying = false;
  bool _hasCopied = false;
  bool _hasOpenedCheckout = false;
  String? _handledCharge;

  void markCopied() {
    _handledCharge = pix?.paymentId;
    _hasCopied = true;
  }

  void markCheckoutOpened() {
    _handledCharge = cardCharge?.paymentId;
    _hasOpenedCheckout = true;
  }

  bool get _isSameCharge =>
      _handledCharge != null &&
      _handledCharge == (pix?.paymentId ?? cardCharge?.paymentId);

  // ── os cartões ───────────────────────────────────────────────────────────

  bool get _hasFreeShare =>
      ownPerkOffer == SquadOwnPerkOffer.freeShare && liveMethod == null;

  List<WalletCard> get _cards =>
      walletCards(methods: acceptedMethods, hasFreeShare: _hasFreeShare);

  WalletCard get front {
    final live = liveMethod;
    if (live != null) return WalletCard.of(live);
    if (_hasFreeShare && !_prefersPaying) return WalletCard.free;
    return WalletCard.of(method);
  }

  void swapCard() {
    final next = walletBackCard(_cards, front);
    if (next == null) return;
    _prefersPaying = next != WalletCard.free;
    final method = next.method;
    if (method == null) {
      dismissNotice();
    } else {
      chooseMethod(method);
    }
  }

  // ── quem ─────────────────────────────────────────────────────────────────

  String get _myUid => ref.read(authServiceProvider).currentUser?.uid ?? '';

  /// Os perfis do elenco; a chave muda quando alguém entra.
  ProviderListenable<AsyncValue<Map<String, AppUserProfile>>>
  get rosterProvider => registrationRosterProfilesProvider(
    rosterProfilesKey(snapshot?.participantUids ?? const []),
  );

  int get _size {
    final known = quote?.teamSize ?? snapshot?.teamSize;
    if (known != null) return known;
    final snap = snapshot;
    if (snap == null) return 1;
    return snap.participantUids.length == 1 && !snap.partnerPending ? 1 : 2;
  }

  WalletKind get _kind {
    final size = _size;
    if (size == 1) return WalletKind.individual;
    if (size >= 3) return WalletKind.team;
    return (snapshot?.participantUids.length ?? 2) < 2
        ? WalletKind.solo
        : WalletKind.duo;
  }

  List<WalletPerson> get _people {
    final snap = snapshot;
    if (snap == null) return const [];
    final profiles =
        ref.read(rosterProvider).valueOrNull ??
        const <String, AppUserProfile>{};
    final me = _myUid;
    return [
      for (final uid in snap.participantUids)
        _person(
          profiles[uid],
          isMe: uid == me,
          hasPaid: snap.isPaid || snap.athleteSharePaid(uid),
        ),
    ];
  }

  WalletPerson _person(
    AppUserProfile? profile, {
    required bool isMe,
    required bool hasPaid,
  }) {
    final name = profile == null ? '' : appUserDisplayName(profile).trim();
    return WalletPerson(
      name: name.isEmpty ? null : name,
      initials: name.isEmpty ? '' : initialsFromDisplayName(name),
      photoUrl: appUserProfilePhotoUrl(profile),
      isMe: isMe,
      hasPaid: hasPaid,
    );
  }

  WalletCopy get copy {
    String? known(String? text) =>
        (text?.trim() ?? '').isEmpty ? null : text!.trim();
    return WalletCopy(
      kind: _kind,
      people: _people,
      teamName: known(snapshot?.teamName),
      tournamentName: args.tournamentName,
      categoryName: args.categoryName,
      dateLabel: known(tournament?.dateLabel),
      venue: known(tournament?.location),
    );
  }

  /// A parte de cada um.
  int get shareCents =>
      reaisToCents(amountReaisFor('share') ?? args.ownShareReais ?? shareReais);

  // ── o momento ────────────────────────────────────────────────────────────

  WalletStage get stage {
    final snap = snapshot;
    return walletStage(
      isRegistrationPaid: snap?.isPaid ?? false,
      isPartnerPending: snap?.partnerPending ?? false,
      isMySharePaid:
          snap != null && _myUid.isNotEmpty && snap.athleteSharePaid(_myUid),
      isCancelled: isReservationCancelled,
      isExpired: isExpired,
      isGenerating: isLoadingCharge || isConfirmingFree,
      liveMethod: liveMethod,
    );
  }

  WalletExit get exit {
    final snap = snapshot;
    return walletExit(
      hasRegistration: snap != null,
      isCancellable:
          snap != null &&
          registrationCancellableByAthlete(
            isPaid: snap.isPaid,
            sharePaidUids: snap.sharePaidUids,
            paidAmount: snap.paidAmount,
          ),
      hasPendingRequest: snap?.cancellationRequest?.isPending ?? false,
    );
  }

  bool get _hasPartialPayment {
    final snap = snapshot;
    return snap != null && !snap.isPaid && !canPayFull;
  }

  /// Só há escolha com os dois valores conhecidos e a inteira ainda aceita.
  bool get canChooseAmount =>
      _size > 1 &&
      canPayFull &&
      amountReaisFor('share') != null &&
      amountReaisFor('full') != null;

  WalletDeadline deadlineAt(DateTime now) {
    final snap = snapshot;
    final paid = snap?.sharePaidUids.length ?? 0;
    return walletDeadline(
      stage: stage,
      deadline: visibleDeadline,
      now: now,
      window: registrationHoldCountdownTotalWindow(
        holdMinutes: args.holdMinutes,
      ),
      parts: _size,
      paidParts: paid > 0 || !_hasPartialPayment ? paid : 1,
      isFullyPaid: snap?.isPaid ?? false,
      isSolo: _kind == WalletKind.solo,
      isWaitingInvite: hasLivePartnerInvite,
    );
  }

  // ── a conta, por extenso ─────────────────────────────────────────────────

  static WalletLine _note(String text) =>
      WalletLine(const {WalletLineKind.note}, text);

  WalletCardData _cardData(WalletCard card) {
    final type = amountType;
    final method = card.method;
    if (method == null) {
      final remaining = squadFreeRemainingLabel(ownPerk?.remaining);
      return WalletCardData(
        card: card,
        price: null,
        lines: [
          _note('Sua inscrição grátis de embaixador'),
          if (remaining != null) _note(remaining),
        ],
        shareLabel: 'Grátis',
        fullLabel: previewPrice('full', RegistrationPaymentMethod.pix)?.total,
      );
    }
    final charged = card == front ? chargedPrice : null;
    final price = charged ?? previewPrice(type, method)!;
    final lines = walletPriceLines(price, method: method);
    final feeCents =
        previewPrice(type, RegistrationPaymentMethod.card)?.cardFeeCents ?? 0;
    final methodNote = charged != null || lines.isNotEmpty
        ? null
        : walletMethodNote(
            method,
            isOnlyMethod: acceptedMethods.length == 1,
            cardHasFee: feeCents > 0,
          );
    final perkNote = charged != null
        ? null
        : switch (ownPerkOffer) {
            SquadOwnPerkOffer.freeOnlyOwnShare =>
              'Sua inscrição grátis cobre só a sua parte',
            SquadOwnPerkOffer.freeUsedUp =>
              'Suas inscrições grátis deste mês já foram usadas',
            _ => null,
          };
    return WalletCardData(
      card: card,
      price: price,
      lines: [
        ...lines,
        if (methodNote != null) _note(methodNote),
        if (perkNote != null) _note(perkNote),
      ],
      shareLabel: previewPrice('share', method)?.total,
      fullLabel: previewPrice('full', method)?.total,
      summary: acceptedMethods.length > 1
          ? walletBackSummary(method, cardFeeCents: feeCents)
          : null,
    );
  }

  WalletOptions _options() {
    final quote = cashbackQuoteFor(amountType, shareReais);
    final checkout = ref.read(cashbackCheckoutContextProvider);
    final mode = checkout == null || front == WalletCard.free
        ? CashbackToggleMode.hidden
        : quote.mode;
    final redeemable = formatBRLFromCents(quote.redeemableCents);
    final check = squad;
    final code = hasAppliedCode ? check.code : null;
    final draft = draftCode;
    final off = check.discountPct > 0
        ? ' −${squadPercent(check.discountPct)}'
        : '';
    final (codeLabel, codeValue) = switch ((code, draft, check.viaLink)) {
      (final String code, _, _) => ('Código$off', code),
      (_, final draft, _) when draft.isNotEmpty => ('A conferir', draft),
      (_, _, true) => ('Indicação$off', check.ambassadorName ?? 'NexaSquad'),
      _ => ('Código', 'Adicionar'),
    };
    final tail = hasValidCpf ? walletDocumentTail(cpfDigits) : '';
    return WalletOptions(
      cashback: mode == CashbackToggleMode.toggle ? redeemable : null,
      isCashbackOn: useCashback,
      cashbackHint: mode == CashbackToggleMode.earnHint
          ? 'Ganhe até ${formatCashbackRate(checkout!.config.ratePercent)}%'
          : null,
      cashbackSpoken: mode == CashbackToggleMode.earnHint
          ? CashbackCopy.earnHint(checkout!.config)
          : 'Usar meu cashback, $redeemable',
      codeLabel: codeLabel,
      code: codeValue,
      codeSpoken: codeValue == 'Adicionar'
          ? 'Adicionar código de embaixador'
          : '$codeLabel, $codeValue. Mudar',
      hasDocument: tail.isNotEmpty,
      documentLabel: tail.isEmpty
          ? 'CPF'
          : cpfDigits.length > 11
          ? 'CNPJ final'
          : 'CPF final',
      document: tail.isEmpty ? 'Informar' : tail,
      documentSpoken: tail.isEmpty
          ? 'Informar o CPF do titular'
          : 'CPF do titular, final $tail. Mudar',
    );
  }

  // ── os recibos ───────────────────────────────────────────────────────────

  List<WalletReceipt> _receipts(WalletCopy copy) {
    final snap = snapshot;
    if (snap == null || !stage.isSettled) return const [];
    final share = formatBRLFromCents(shareCents);
    final charged = chargedPrice;
    // Uma pessoa pagou por todas: a parte das outras não é uma cobrança.
    final coversAll = charged != null && amountType == 'full' && _size > 1;
    final me = copy.me;
    final mine = WalletReceipt(
      person: me ?? const WalletPerson(name: null, initials: '', isMe: true),
      name: me?.firstName ?? 'Você',
      amount: hasUsedFree
          ? 'Grátis'
          : charged?.total ??
                (snap.isPaid && copy.kind == WalletKind.solo
                    ? formatBRLFromCents(reaisToCents(snap.paidAmount))
                    : share),
      status: hasUsedFree
          ? 'Confirmada'
          : switch (liveMethod) {
              RegistrationPaymentMethod.pix when _size < 3 => 'Pago no Pix',
              RegistrationPaymentMethod.card when _size < 3 => 'Pago no cartão',
              _ => 'Pago',
            },
      isPaid: true,
    );
    final fallback = copy.isTeam ? 'Atleta' : 'Sua dupla';
    return [
      mine,
      for (final person in copy.others)
        WalletReceipt(
          person: person,
          name: person.firstName ?? fallback,
          amount: coversAll ? null : share,
          status: !person.hasPaid
              ? 'Falta pagar'
              : coversAll
              ? (me?.firstName == null ? 'Já pago' : 'Por ${me!.firstName}')
              : 'Pago',
          isPaid: person.hasPaid,
        ),
      for (var i = snap.participantUids.length; i < _size; i++)
        WalletReceipt(
          person: const WalletPerson(name: null, initials: ''),
          name: copy.isTeam ? 'Vaga aberta' : fallback,
          amount: snap.isPaid ? null : share,
          status: snap.isPaid ? 'Já pago' : 'Falta convidar',
          isPaid: snap.isPaid,
          isOpenSlot: true,
        ),
    ];
  }

  WalletViewData present({required List<WalletLink> links}) {
    final copy = this.copy;
    final stage = this.stage;
    final front = this.front;
    final cards = [for (final card in _cards) _cardData(card)];
    final isFull = amountType == 'full';
    final snap = snapshot;
    final tournament = this.tournament;
    return WalletViewData(
      stage: stage,
      copy: copy,
      cover: SpotCover(
        url: tournament?.imageUrl,
        sport: tournament?.sport ?? '',
      ),
      headline: [args.categoryName, ?copy.dateLabel].join(' · '),
      light: deadlineAt(clock.value).light,
      deadlineAt: deadlineAt,
      clock: clock,
      cards: cards,
      front: front,
      back: walletBackCard(_cards, front),
      isFull: isFull,
      canChooseAmount: canChooseAmount,
      someoneElsePaid: _size > 1 && _hasPartialPayment,
      shareCents: shareCents,
      settlement: liveMethod == null
          ? copy.settlementNote(isFull: isFull, shareCents: shareCents)
          : null,
      options: _options(),
      notice: notice,
      isBusy: isBusy || isExiting,
      pixCode: pix?.qrCode ?? '',
      pixImage: pix?.qrCodeBase64 ?? '',
      hasCopied: _isSameCharge && _hasCopied,
      hasOpenedCheckout: _isSameCharge && _hasOpenedCheckout,
      receipts: _receipts(copy),
      isWholePaid: snap?.isPaid ?? false,
      openSlots: copy.isTeam && snap != null
          ? (_size - snap.participantUids.length).clamp(0, _size)
          : 0,
      links: links,
      canInvite:
          copy.kind == WalletKind.solo &&
          snap != null &&
          stage.isBeforeCharge &&
          !hasLivePartnerInvite,
      isEnteringDocument: isDocumentOpen && stage == WalletStage.choosing,
    );
  }
}
