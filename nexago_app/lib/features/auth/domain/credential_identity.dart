import 'package:flutter/foundation.dart';

import '../../../core/auth/app_mobile_role.dart';
import '../../../core/profiles/app_user_profile.dart';
import '../../athlete/domain/athlete_display_name.dart';
import '../../athlete/domain/athlete_profile.dart';
import 'credential_progress.dart';
import 'post_login_step.dart';

enum CredentialLineTone {
  /// O que o app está fazendo agora.
  working,

  /// Dado conferido da pessoa.
  fact,

  /// O que faltou na falha.
  missed,
}

typedef CredentialLine = ({String text, CredentialLineTone tone});

/// De quem é a credencial, só com o que já foi conferido: o nome da conta vem
/// da sessão, o papel depois de `acesso` e o resto depois de `perfil`.
@immutable
class CredentialIdentity {
  const CredentialIdentity({
    this.accountName,
    this.role,
    this.profileName,
    this.displayName,
    this.initials,
    this.photoUrl,
    this.level,
    this.needsSignup = false,
  });

  final String? accountName;
  final AppMobileRole? role;
  final String? profileName;

  /// Apelido ou nome, como no cabeçalho da Início.
  final String? displayName;
  final String? initials;
  final String? photoUrl;
  final String? level;

  /// Atleta sem o cadastro completo: o destino é o cadastro.
  final bool needsSignup;

  static const List<String> _namelessLines = [
    'Sua',
    'credencial',
    'começa aqui',
  ];

  bool get hasName => _nameWords.isNotEmpty;

  List<String> get _nameWords {
    final account = _words(accountName);
    return account.isNotEmpty ? account : _words(profileName);
  }

  /// Primeiro nome (o apelido assume quando o perfil chega) e último nome.
  List<String> get nameLines {
    final words = _nameWords;
    if (words.isEmpty) return _namelessLines;
    final display = _words(displayName);
    final first = display.isEmpty ? words.first : display.first;
    return [first, if (words.length > 1) words.last];
  }

  CredentialIdentity withRole(AppMobileRole? role) => CredentialIdentity(
        accountName: accountName,
        role: role,
        profileName: profileName,
        displayName: displayName,
        initials: initials,
        photoUrl: photoUrl,
        level: level,
        needsSignup: needsSignup,
      );

  /// [profile] é `null` quando a conta não tem perfil de atleta.
  CredentialIdentity withProfile(AthleteProfile? profile) {
    final isAthlete = role == AppMobileRole.athlete;
    final name = accountName?.trim() ?? '';
    final display =
        profile == null ? '' : athleteDisplayName(profile, fallback: '');
    final known = display.isNotEmpty ? display : name;
    return CredentialIdentity(
      accountName: accountName,
      role: role,
      profileName: profile?.name,
      displayName: display,
      initials: known.isEmpty ? null : initialsFromDisplayName(known),
      photoUrl: profile?.avatarUrl,
      level: isAthlete ? profile?.level : null,
      needsSignup:
          isAthlete && (profile == null || !profile.onboardingCompleted),
    );
  }

  static List<String> _words(String? name) => [
        for (final word in (name ?? '').trim().split(RegExp(r'\s+')))
          if (word.isNotEmpty) word,
      ];
}

/// A única linha de estado da peça.
CredentialLine credentialLineOf(
  CredentialProgress progress,
  CredentialIdentity identity,
) {
  final step = progress.current;
  if (progress.hasFailed) {
    return (text: _missedText(step), tone: CredentialLineTone.missed);
  }
  final role = identity.role;
  final roleIsKnown = progress.isDone(PostLoginStep.access) && role != null;
  if (step == null) {
    if (identity.needsSignup) {
      return (
        text: 'Falta só o seu cadastro',
        tone: CredentialLineTone.working,
      );
    }
    if (!roleIsKnown) {
      return (text: 'Tudo pronto', tone: CredentialLineTone.working);
    }
    final level = identity.level?.trim() ?? '';
    return (
      text: level.isEmpty ? role.title : '${role.title} · $level',
      tone: CredentialLineTone.fact,
    );
  }
  if (step == PostLoginStep.profile && roleIsKnown && identity.hasName) {
    return (text: role.title, tone: CredentialLineTone.fact);
  }
  return (text: credentialStepText(step), tone: CredentialLineTone.working);
}

/// O que o app está fazendo em [step].
String credentialStepText(PostLoginStep step) => switch (step) {
      PostLoginStep.account => 'Conectando',
      PostLoginStep.access => 'Conferindo seu acesso',
      PostLoginStep.profile => 'Carregando seu perfil',
    };

/// `null`: os três passos terminaram e a falha foi ao escolher o destino.
String _missedText(PostLoginStep? step) => switch (step) {
      PostLoginStep.account => 'Conta não conferida',
      PostLoginStep.access => 'Acesso não conferido',
      PostLoginStep.profile => 'Perfil não carregado',
      null => 'Abertura não concluída',
    };
