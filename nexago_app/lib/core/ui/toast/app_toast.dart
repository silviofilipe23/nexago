import 'dart:async';

import 'package:flutter/foundation.dart';

/// Tom do aviso: define cor, ícone, háptica e urgência para o leitor de tela.
/// O tom nunca é o único sinal, sempre vem com ícone e texto.
enum AppToastTone { success, error, warning, info }

/// Ação opcional de um aviso, com verbo no infinitivo ("Tentar novamente").
///
/// Se [onPressed] devolve um `Future`, o botão mostra [busyLabel] com um
/// indicador e o aviso espera o fim antes de sair.
@immutable
class AppToastAction {
  const AppToastAction({
    required this.label,
    required this.onPressed,
    this.busyLabel,
  });

  final String label;
  final FutureOr<void> Function() onPressed;
  final String? busyLabel;
}

/// Um aviso na fila do [AppToastController].
@immutable
class AppToast {
  const AppToast({
    required this.id,
    required this.tone,
    required this.title,
    this.body,
    this.action,
    required this.duration,
    this.generation = 0,
  });

  final int id;
  final AppToastTone tone;
  final String title;
  final String? body;
  final AppToastAction? action;
  final Duration duration;

  /// Sobe quando o mesmo aviso é pedido de novo: o relógio recomeça em vez
  /// de o aviso aparecer duas vezes.
  final int generation;

  /// Até quantos caracteres um aviso só de título vira cápsula.
  static const int compactMaxLength = 22;

  /// Aviso curto, sem corpo nem ação ("Em breve", "Copiado"): vira uma
  /// cápsula pequena em vez de um cartão largo.
  bool get isCompact =>
      body == null && action == null && title.length <= compactMaxLength;

  /// Ação curta cabe na linha do texto; a longa desce para uma linha própria.
  bool get hasInlineAction =>
      action != null && action!.label.length <= inlineActionMaxLength;

  static const int inlineActionMaxLength = 12;

  bool sameContentAs(AppToast other) =>
      tone == other.tone &&
      title == other.title &&
      body == other.body &&
      action?.label == other.action?.label;

  AppToast restarted({AppToastAction? action, Duration? duration}) => AppToast(
        id: id,
        tone: tone,
        title: title,
        body: body,
        action: action ?? this.action,
        duration: duration ?? this.duration,
        generation: generation + 1,
      );
}
