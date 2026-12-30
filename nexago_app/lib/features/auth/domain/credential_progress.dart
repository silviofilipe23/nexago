import 'package:flutter/foundation.dart';

import 'post_login_step.dart';

/// Um picote na borda da credencial: um por [PostLoginStep].
enum CredentialPunch {
  /// Ainda não começou.
  pending,

  /// É o passo em andamento.
  active,

  /// Passo concluído: a borda está cortada.
  done,

  /// O carregamento caiu neste passo.
  missed,
}

/// O que já aconteceu no carregamento, com o instante (ms do relógio da tela)
/// de cada coisa. O estado dos picotes e a pose da peça saem daqui.
@immutable
class CredentialProgress {
  const CredentialProgress({
    this.openedAt = 0,
    this.accountDoneAt,
    this.accessDoneAt,
    this.profileDoneAt,
    this.slowAt,
    this.failedAt,
    this.resumedAt,
    this.leavesAt,
  });

  /// Passado este tempo no mesmo carregamento, a tela diz que está demorando.
  static const Duration slowAfter = Duration(seconds: 5);

  /// Quanto a peça completa fica à vista antes de sair (ms).
  static const double completeHoldMs = 240;

  final double openedAt;
  final double? accountDoneAt;
  final double? accessDoneAt;
  final double? profileDoneAt;
  final double? slowAt;
  final double? failedAt;

  /// Quando a pessoa tocou em "Tentar novamente".
  final double? resumedAt;

  /// Quando a peça começa a sair para o destino.
  final double? leavesAt;

  double? doneAt(PostLoginStep step) => switch (step) {
        PostLoginStep.account => accountDoneAt,
        PostLoginStep.access => accessDoneAt,
        PostLoginStep.profile => profileDoneAt,
      };

  bool isDone(PostLoginStep step) => doneAt(step) != null;

  bool get hasFailed => failedAt != null;

  bool get isSlow => slowAt != null;

  bool get isComplete => current == null;

  /// O primeiro passo que falta; `null` com os três feitos.
  PostLoginStep? get current {
    for (final step in PostLoginStep.values) {
      if (!isDone(step)) return step;
    }
    return null;
  }

  CredentialPunch punchOf(PostLoginStep step) {
    if (isDone(step)) return CredentialPunch.done;
    if (step != current) return CredentialPunch.pending;
    return hasFailed ? CredentialPunch.missed : CredentialPunch.active;
  }

  /// Um passo já feito continua feito: refazer a carga não descarta o picote.
  CredentialProgress finish(PostLoginStep step, double now) {
    if (isDone(step)) return this;
    return switch (step) {
      PostLoginStep.account => _copyWith(accountDoneAt: now),
      PostLoginStep.access => _copyWith(accessDoneAt: now),
      PostLoginStep.profile => _copyWith(profileDoneAt: now),
    };
  }

  CredentialProgress slowDown(double now) =>
      isSlow || hasFailed ? this : _copyWith(slowAt: now);

  CredentialProgress fail(double now) =>
      hasFailed ? this : _copyWith(failedAt: now);

  /// Recomeça a contar a demora e tira a falha; os picotes feitos ficam.
  CredentialProgress resume(double now) => CredentialProgress(
        openedAt: openedAt,
        accountDoneAt: accountDoneAt,
        accessDoneAt: accessDoneAt,
        profileDoneAt: profileDoneAt,
        resumedAt: now,
      );

  CredentialProgress leave(double at) => _copyWith(leavesAt: at);

  CredentialProgress _copyWith({
    double? accountDoneAt,
    double? accessDoneAt,
    double? profileDoneAt,
    double? slowAt,
    double? failedAt,
    double? leavesAt,
  }) =>
      CredentialProgress(
        openedAt: openedAt,
        accountDoneAt: accountDoneAt ?? this.accountDoneAt,
        accessDoneAt: accessDoneAt ?? this.accessDoneAt,
        profileDoneAt: profileDoneAt ?? this.profileDoneAt,
        slowAt: slowAt ?? this.slowAt,
        failedAt: failedAt ?? this.failedAt,
        resumedAt: resumedAt,
        leavesAt: leavesAt ?? this.leavesAt,
      );
}
