import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/router/routes.dart';
import '../../data/my_tournament_registrations_repository.dart';
import '../../domain/registration_credential/credential_models.dart';
import '../../domain/registration_credential/credential_scene.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_registration_providers.dart';
import '../registration_wallet/registration_exits.dart';
import '../widgets/registration_credential/credential_blank.dart';
import '../widgets/registration_credential/registration_credential_view.dart';
import '../widgets/registration_spot/spot_photo.dart';
import 'registration_credential_actions.dart';
import 'registration_credential_providers.dart';

/// "Minha inscrição" num torneio: a credencial de quem se inscreveu.
///
/// Sem [registrationId], abre na inscrição que mais pede atenção. As outras do
/// mesmo torneio ficam penduradas no canto.
class RegistrationCredentialPage extends ConsumerStatefulWidget {
  const RegistrationCredentialPage({
    super.key,
    required this.tournamentId,
    this.registrationId,
  });

  final String tournamentId;
  final String? registrationId;

  @override
  ConsumerState<RegistrationCredentialPage> createState() =>
      _RegistrationCredentialPageState();
}

class _RegistrationCredentialPageState
    extends ConsumerState<RegistrationCredentialPage>
    with RegistrationExits, RegistrationCredentialActions {
  static const Duration _second = Duration(seconds: 1);
  static const Duration _calm = Duration(seconds: 30);

  /// As que estão saindo ou já saíram: somem da lista, mas não da mão.
  final Map<String, RegistrationCredential> _held = {};
  late String? _selected = _given;
  Timer? _clock;

  String? get _given {
    final id = widget.registrationId?.trim() ?? '';
    return id.isEmpty ? null : id;
  }

  @override
  String get exitTournamentId => widget.tournamentId;
  @override
  String get exitRegistrationId => _selected ?? '';
  @override
  String? get exitCategoryId => null;

  @override
  void didUpdateWidget(RegistrationCredentialPage old) {
    super.didUpdateWidget(old);
    if (old.registrationId != widget.registrationId) _selected = _given;
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  void hold(RegistrationCredential credential) =>
      setState(() => _held[credential.registrationId] = credential);

  @override
  void letGo(RegistrationCredential credential) =>
      setState(() => _held.remove(credential.registrationId));

  void _wait(Duration time) {
    _clock?.cancel();
    _clock = Timer(time, () {
      if (mounted) setState(() {});
    });
  }

  void _exit() => context.canPop()
      ? context.pop()
      : context.goNamed(
          AppRouteNames.tournamentDetail,
          pathParameters: {'tournamentId': widget.tournamentId},
        );

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(myTournamentRegistrationsProvider);
    final ids = {
      for (final reg in all.valueOrNull ?? const [])
        if (reg.tournamentId == widget.tournamentId)
          reg.registrationId as String,
      ..._held.keys,
    }.toList();
    if (ids.isEmpty && !all.hasValue) {
      return all.hasError ? _failed(all.error!) : _loading();
    }
    if (ids.isEmpty) return _given == null ? _none() : _missing();

    final read = {
      for (final id in ids)
        id: _held[id] == null
            ? ref.watch(registrationCredentialProvider(id))
            : AsyncData<RegistrationCredential?>(_held[id]),
    };
    final now = ref.watch(credentialClockProvider)();
    final scenes = [
      for (final id in ids)
        if (read[id]?.valueOrNull case final c?) CredentialScene.of(c, now),
    ];
    // A que estava aberta deixou de existir: fica a próxima.
    if (_given == null &&
        _selected != null &&
        (!read.containsKey(_selected) ||
            read[_selected] ==
                const AsyncData<RegistrationCredential?>(null))) {
      _selected = null;
    }
    final scene = _pick(scenes, read);
    if (scene != null) return _view(scene, scenes);

    final wanted = _selected;
    final states = wanted == null ? read.values : [?read[wanted]];
    for (final state in states) {
      if (state.hasError) return _failed(state.error!);
    }
    return states.any((s) => s.isLoading) ? _loading() : _missing();
  }

  /// A escolhida; na primeira vez, a que mais pede atenção. Depois disso a
  /// tela não troca sozinha, mesmo que a ordem mude.
  CredentialScene? _pick(
    List<CredentialScene> scenes,
    Map<String, AsyncValue<RegistrationCredential?>> read,
  ) {
    if (_selected == null) {
      final isWaiting = read.values.any((v) => v.isLoading && !v.hasValue);
      if (isWaiting || scenes.isEmpty) return null;
      final first = scenes.reduce(
        (a, b) =>
            credentialPriority(b.stage) < credentialPriority(a.stage) ? b : a,
      );
      _selected = first.credential.registrationId;
    }
    for (final scene in scenes) {
      if (scene.credential.registrationId == _selected) return scene;
    }
    return null;
  }

  Widget _view(CredentialScene scene, List<CredentialScene> scenes) {
    _wait(scene.isCounting ? _second : _calm);
    final detail = ref
        .watch(tournamentDetailProvider(widget.tournamentId))
        .valueOrNull;
    final other = scenes.length < 2
        ? null
        : scenes[(scenes.indexOf(scene) + 1) % scenes.length];
    return RegistrationCredentialView(
      scene: scene,
      cover: SpotCover(url: detail?.imageUrl, sport: detail?.sport ?? ''),
      other: other,
      handlers: CredentialHandlers(
        onAction: (action) => run(scene, action),
        onPerson: openPerson,
        onSaveUniform: (uniform) => saveUniform(scene.credential, uniform),
        onCancel: (reason) => cancelRegistration(scene, reason),
        onOther: () =>
            setState(() => _selected = other?.credential.registrationId),
        onExit: _exit,
      ),
    );
  }

  Widget _loading() => CredentialBlank(onBack: _exit);

  Widget _failed(Object error) => CredentialBlank(
    onBack: _exit,
    title: 'Não deu para abrir',
    message: friendlyErrorMessage(
      error,
      action: 'carregar a inscrição',
      logReason: 'registration_credential',
    ),
    button: 'Tentar de novo',
    onButton: () {
      ref.invalidate(myTournamentRegistrationsProvider);
      ref.invalidate(tournamentRegistrationSnapshotProvider);
    },
  );

  Widget _none() => CredentialBlank(
    onBack: _exit,
    title: 'Sem inscrição aqui',
    message: 'Você ainda não tem inscrição neste torneio.',
    button: 'Ver o torneio',
    onButton: _openTournament,
  );

  Widget _missing() => CredentialBlank(
    onBack: _exit,
    title: 'Inscrição não encontrada',
    message: 'Ela pode ter sido cancelada ou o link está desatualizado.',
    button: 'Ver o torneio',
    onButton: _openTournament,
  );

  void _openTournament() => unawaited(
    context.pushNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': widget.tournamentId},
    ),
  );
}
