import 'package:flutter/foundation.dart';

import 'credential_actions.dart';
import 'credential_back.dart';
import 'credential_front.dart';
import 'credential_models.dart';
import 'credential_stage.dart';

/// A inscrição num instante, pronta para desenhar.
@immutable
class CredentialScene {
  const CredentialScene._({
    required this.credential,
    required this.stage,
    required this.tone,
    required this.lanyard,
    required this.badge,
    required this.hero,
    required this.strip,
    required this.uniform,
    required this.dock,
    required this.back,
    required this.cancel,
  });

  factory CredentialScene.of(RegistrationCredential c, DateTime now) {
    final stage = credentialStage(c, now);
    final uniform = credentialUniform(c, stage, now);
    return CredentialScene._(
      credential: c,
      stage: stage,
      tone: credentialTone(stage),
      lanyard: credentialLanyard(c, stage),
      badge: credentialBadge(c, stage),
      hero: credentialHero(c, stage, now),
      strip: credentialStrip(c, stage, uniform),
      uniform: uniform,
      dock: credentialDock(c, stage, uniform),
      back: credentialBack(c, stage, uniform),
      cancel: credentialCancelCopy(c, stage),
    );
  }

  final RegistrationCredential credential;
  final CredentialStage stage;
  final CredentialTone tone;
  final String lanyard;
  final CredentialBadge badge;
  final CredentialHero hero;
  final CredentialStrip strip;
  final CredentialUniformState? uniform;
  final CredentialDock dock;
  final CredentialBack back;
  final CredentialCancelCopy cancel;

  /// Laminada só quando a vaga é de verdade; antes disso é papel tracejado.
  bool get isLaminated => switch (stage) {
    CredentialStage.unpaid ||
    CredentialStage.waitlist ||
    CredentialStage.left ||
    CredentialStage.myShare => false,
    CredentialStage.openSeat || CredentialStage.othersShare =>
      credential.hasAnyPayment && !credential.canExpire,
    _ => true,
  };

  /// A capa perde a cor quando não há vaga ou torneio.
  bool get isFaded =>
      stage == CredentialStage.waitlist ||
      stage == CredentialStage.left ||
      stage == CredentialStage.tournamentCancelled;

  /// Há segundos correndo na tela.
  bool get isCounting => stage.isPending && credential.holdExpiresAt != null;
}

/// Com qual inscrição a tela abre: a que pede algo vem na frente.
int credentialPriority(CredentialStage stage) => switch (stage) {
  CredentialStage.today => 0,
  CredentialStage.unpaid => 1,
  CredentialStage.myShare => 2,
  CredentialStage.openSeat => 3,
  CredentialStage.othersShare => 4,
  CredentialStage.bracket => 5,
  CredentialStage.confirmed => 6,
  CredentialStage.waitlist => 7,
  CredentialStage.over => 8,
  CredentialStage.tournamentCancelled => 9,
  CredentialStage.left => 10,
};
