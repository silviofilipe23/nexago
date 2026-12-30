import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../../../domain/registration_wallet/wallet_deadline.dart';
import '../../../domain/registration_wallet/wallet_price.dart';
import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_spot/spot_photo.dart';

/// Um cartão da carteira, pronto para desenhar.
@immutable
class WalletCardData {
  const WalletCardData({
    required this.card,
    required this.price,
    this.lines = const [],
    this.shareLabel,
    this.fullLabel,
    this.summary,
  });

  final WalletCard card;

  /// `null` na inscrição grátis.
  final WalletPrice? price;
  final List<WalletLine> lines;

  /// O valor de cada escolha de quanto.
  final String? shareLabel;
  final String? fullLabel;

  /// A diferença para o outro meio, quando este está atrás.
  final String? summary;

  String get amount => price?.total ?? 'Grátis';
}

/// O recibo de alguém.
@immutable
class WalletReceipt {
  const WalletReceipt({
    required this.person,
    required this.name,
    required this.status,
    required this.isPaid,
    this.amount,
    this.isOpenSlot = false,
  });

  final WalletPerson person;
  final String name;

  /// `null` quando não dá para saber.
  final String? amount;
  final String status;
  final bool isPaid;

  /// Lugar que ainda não tem ninguém.
  final bool isOpenSlot;
}

/// O aviso que ocupa o lugar das opções no bolso.
@immutable
class WalletNoticeData {
  const WalletNoticeData(this.text, {this.isError = true});

  final String text;
  final bool isError;
}

/// As opções no bolso. Nulo é o que não se oferece.
@immutable
class WalletOptions {
  const WalletOptions({
    required this.code,
    required this.codeLabel,
    required this.codeSpoken,
    required this.document,
    required this.documentLabel,
    required this.documentSpoken,
    required this.hasDocument,
    this.cashback,
    this.cashbackSpoken,
    this.isCashbackOn = false,
    this.cashbackHint,
  });

  final String? cashback;
  final String? cashbackSpoken;
  final bool isCashbackOn;

  /// Sem saldo que dê para usar: só o que se ganha.
  final String? cashbackHint;
  final String codeLabel;
  final String code;
  final String codeSpoken;
  final String documentLabel;
  final String document;
  final String documentSpoken;
  final bool hasDocument;
}

/// Um dos textos tocáveis embaixo do botão.
@immutable
class WalletLink {
  const WalletLink(this.label, this.onTap, {this.key});

  final String label;
  final VoidCallback onTap;
  final Key? key;
}

/// Tudo o que a carteira mostra.
@immutable
class WalletViewData {
  const WalletViewData({
    required this.stage,
    required this.copy,
    required this.cover,
    required this.headline,
    required this.light,
    required this.deadlineAt,
    required this.clock,
    required this.cards,
    required this.front,
    required this.isFull,
    required this.canChooseAmount,
    required this.someoneElsePaid,
    required this.shareCents,
    required this.options,
    required this.isBusy,
    required this.receipts,
    this.back,
    this.notice,
    this.settlement,
    this.pixCode = '',
    this.pixImage = '',
    this.hasCopied = false,
    this.hasOpenedCheckout = false,
    this.isWholePaid = false,
    this.openSlots = 0,
    this.links = const [],
    this.canInvite = false,
    this.isEnteringDocument = false,
  });

  final WalletStage stage;
  final WalletCopy copy;
  final SpotCover cover;

  /// "Feminino Intermediário · 16–17 Jan".
  final String headline;
  final WalletLight light;

  /// A faixa do prazo no instante dado: o relógio anda sem redesenhar a tela.
  final WalletDeadline Function(DateTime now) deadlineAt;
  final ValueNotifier<DateTime> clock;

  final List<WalletCardData> cards;
  final WalletCard front;
  final WalletCard? back;
  final bool isFull;
  final bool canChooseAmount;
  final bool someoneElsePaid;
  final int shareCents;

  /// O que se diz de quem não está pagando.
  final String? settlement;

  final WalletOptions options;
  final WalletNoticeData? notice;
  final bool isBusy;

  final String pixCode;
  final String pixImage;
  final bool hasCopied;
  final bool hasOpenedCheckout;

  final List<WalletReceipt> receipts;
  final bool isWholePaid;
  final int openSlots;
  final List<WalletLink> links;
  final bool canInvite;

  /// O teclado do CPF está de pé.
  final bool isEnteringDocument;

  WalletCardData get frontCard => cards.firstWhere((c) => c.card == front);
}

/// O que a carteira pede. A tela não decide nada.
@immutable
class WalletActions {
  const WalletActions({
    required this.onBack,
    required this.onTournament,
    required this.onRoster,
    required this.onInvite,
    required this.onPay,
    required this.onSwap,
    required this.onAmount,
    required this.onCashback,
    required this.onCode,
    required this.onDocument,
    required this.onDismissNotice,
    required this.onCopy,
    required this.onSendCode,
    required this.onOpenCheckout,
    required this.onCall,
    required this.onRegistration,
  });

  final VoidCallback onBack;
  final VoidCallback onTournament;
  final VoidCallback? onRoster;
  final VoidCallback onInvite;
  final VoidCallback onPay;
  final VoidCallback onSwap;

  /// Recebe 'share' ou 'full'.
  final ValueChanged<String> onAmount;
  final VoidCallback onCashback;
  final VoidCallback onCode;
  final VoidCallback onDocument;
  final VoidCallback onDismissNotice;
  final VoidCallback onCopy;
  final VoidCallback onSendCode;
  final VoidCallback onOpenCheckout;
  final VoidCallback onCall;
  final VoidCallback onRegistration;
}

/// O formulário do CPF, que sobe no bolso.
@immutable
class WalletDocumentForm {
  const WalletDocumentForm({
    required this.controller,
    required this.isReady,
    required this.canSave,
    required this.isSaving,
    required this.onEdited,
    required this.onToggleSave,
    required this.onSubmit,
    required this.onDismiss,
    this.error,
  });

  final TextEditingController controller;
  final bool isReady;

  /// Só quando o número é diferente do que está no perfil.
  final bool canSave;
  final bool isSaving;
  final String? error;
  final VoidCallback onEdited;
  final VoidCallback onToggleSave;
  final VoidCallback onSubmit;
  final VoidCallback onDismiss;
}
