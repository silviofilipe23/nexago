import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/active_role_providers.dart';
import '../../../core/auth/app_mobile_role.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/user_roles.dart';
import '../../../core/profiles/users_repository.dart';
import '../../athlete/domain/athlete_profile_providers.dart';
import '../../athlete/domain/athlete_public_profile_models.dart';
import '../../athlete/domain/athlete_public_profile_providers.dart';
import 'post_login_step.dart';

export 'post_login_step.dart';

/// Piso mínimo da tela de loading pós-login — um breve "flash" de marca, não
/// uma espera. O destino é liberado assim que o bootstrap essencial conclui;
/// este piso só evita um flicker quando os dados voltam quase instantâneos.
const kPostLoginBootstrapMinDuration = Duration(milliseconds: 600);

/// Timeout generoso para não travar a navegação.
const kPostLoginBootstrapTimeout = Duration(seconds: 15);

enum SessionBootstrapState { pending, complete }

/// Decide se uma transição do estado de auth deve disparar o bootstrap em tela
/// cheia (a tela de marca). A PRIMEIRA resolução do auth no processo é o cold
/// start (sessão restaurada ou ausência de sessão) e vai direto ao destino —
/// só logins/logouts com o app já em execução é que mostram a tela.
bool shouldBootstrapForAuthTransition({
  required bool sawFirstAuthState,
  required bool hadUser,
  required bool hasUser,
}) {
  if (!sawFirstAuthState) return false;
  if (!hadUser && hasUser) return true; // login dentro do app
  if (!hasUser) return true; // logout (próximo login mostra a tela)
  return false;
}

final sessionBootstrapProvider =
    NotifierProvider<SessionBootstrapNotifier, SessionBootstrapState>(
  SessionBootstrapNotifier.new,
);

class SessionBootstrapNotifier extends Notifier<SessionBootstrapState> {
  bool _sawFirstAuthState = false;
  bool _sessionRestored = false;

  /// A sessão já estava no aparelho quando o app abriu, em vez de vir de um
  /// login feito agora: a carga não pode depender da rede.
  bool get sessionRestored => _sessionRestored;

  @override
  SessionBootstrapState build() {
    final current = ref.read(authProvider);
    if (!current.isLoading) {
      _sawFirstAuthState = true;
      _sessionRestored = current.valueOrNull != null;
    }
    ref.listen<AsyncValue<User?>>(authProvider, (previous, next) {
      if (next.isLoading) return;
      final hadUser = previous?.valueOrNull != null;
      final hasUser = next.valueOrNull != null;
      final sawFirst = _sawFirstAuthState;
      _sawFirstAuthState = true;
      if (!sawFirst) {
        _sessionRestored = hasUser;
      } else if (!hadUser && hasUser) {
        _sessionRestored = false;
      }
      if (shouldBootstrapForAuthTransition(
        sawFirstAuthState: sawFirst,
        hadUser: hadUser,
        hasUser: hasUser,
      )) {
        state = SessionBootstrapState.pending;
      }
    });
    // Toda abertura do app passa pela tela de carregamento, inclusive com a
    // sessão restaurada: nasce pendente e a tela marca como concluído.
    return SessionBootstrapState.pending;
  }

  void markComplete() {
    state = SessionBootstrapState.complete;
  }

  void reset() {
    state = SessionBootstrapState.pending;
  }
}

class PostLoginBootstrapResult {
  const PostLoginBootstrapResult({
    required this.success,
    this.errorMessage,
  });

  final bool success;
  final String? errorMessage;
}

/// Avisa que [step] começou ou terminou. Só o que aconteceu de verdade: um
/// passo que falhou não termina.
typedef PostLoginBootstrapProgress = void Function(
  PostLoginStep step,
  PostLoginStepPhase phase,
);

/// Aguarda `max(piso, bootstrap)` antes de liberar a navegação pós-auth.
Future<PostLoginBootstrapResult> runPostLoginBootstrap(
  Ref ref, {
  PostLoginBootstrapProgress? onProgress,
}) async {
  try {
    await Future.wait([
      Future<void>.delayed(kPostLoginBootstrapMinDuration),
      _loadAppData(ref, onProgress: onProgress),
    ]).timeout(kPostLoginBootstrapTimeout);
    return const PostLoginBootstrapResult(success: true);
  } on TimeoutException {
    return const PostLoginBootstrapResult(
      success: true,
      errorMessage: 'Alguns dados demoraram; continuando…',
    );
  } catch (e) {
    return PostLoginBootstrapResult(
      success: false,
      errorMessage: e.toString(),
    );
  }
}

Future<void> _loadAppData(
  Ref ref, {
  PostLoginBootstrapProgress? onProgress,
}) async {
  void started(PostLoginStep step) =>
      onProgress?.call(step, PostLoginStepPhase.started);
  void finished(PostLoginStep step) =>
      onProgress?.call(step, PostLoginStepPhase.finished);

  started(PostLoginStep.account);

  final user = await _settledUser(ref);
  if (user == null) return;

  // Sessão restaurada na abertura: vale o token guardado, como sempre valeu
  // ao abrir o app. Forçar a renovação prenderia quem abre sem rede.
  final restored = ref.read(sessionBootstrapProvider.notifier).sessionRestored;
  final token = await user.getIdTokenResult(!restored);
  final roles = mobileRolesFromIdToken(token);

  // Cadastro por email/social não cria doc — garante `users/{uid}` com
  // roles ['athlete'] no primeiro login. Contas com papel de outro portal
  // já nascem com doc via Cloud Function (e as rules barrariam o create).
  final claimRoles = appRolesFromIdToken(token);
  final isAthleteOnly = claimRoles.isEmpty ||
      (claimRoles.length == 1 && claimRoles.first == kAthleteAppRole);
  if (isAthleteOnly) {
    final ensured = _ensureSignupUserDoc(ref, user);
    // Na abertura o doc já existe desde o login: confere sem segurar a tela.
    if (restored) {
      unawaited(ensured);
    } else {
      await ensured;
    }
  }
  finished(PostLoginStep.account);

  started(PostLoginStep.access);
  await ref.read(availableMobileRolesProvider.future);
  await resolveActiveMobileRole(ref);
  finished(PostLoginStep.access);

  started(PostLoginStep.profile);
  var profileLoaded = true;
  if (roles.contains(AppMobileRole.athlete)) {
    try {
      await ref.read(athleteProfileProvider.future);
    } catch (_) {
      // Perfil ausente ou erro de rede — destino será resolvido depois.
      profileLoaded = false;
    }
    unawaited(
      ref.read(athletePublicRankingProvider(user.uid).future).catchError(
            (_) => const AthletePublicRankingSnapshot(),
          ),
    );
  }
  if (profileLoaded) finished(PostLoginStep.profile);
}

/// A sessão ainda pode estar sendo lida do aparelho quando o app abre.
Future<User?> _settledUser(Ref ref) async {
  final auth = ref.read(authProvider);
  if (!auth.isLoading) return auth.valueOrNull;
  try {
    return await ref.read(authProvider.future);
  } catch (_) {
    return null;
  }
}

Future<void> _ensureSignupUserDoc(Ref ref, User user) async {
  try {
    await ref.read(usersRepositoryProvider).ensureSignupUserDoc(
          uid: user.uid,
          email: user.email,
          fullName: user.displayName,
        );
  } catch (_) {
    // Rede/permissão falhou — o save de perfil recria o doc depois.
  }
}

typedef RunPostLoginBootstrap = Future<PostLoginBootstrapResult> Function({
  PostLoginBootstrapProgress? onProgress,
});

final runPostLoginBootstrapProvider = Provider<RunPostLoginBootstrap>((ref) {
  return ({onProgress}) => runPostLoginBootstrap(ref, onProgress: onProgress);
});
