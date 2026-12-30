import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../professor_links/application/professor_links_providers.dart';
import '../../application/athlete_training_providers.dart';
import '../../domain/athlete_training.dart';
import '../../domain/class_presence.dart';
import '../../infrastructure/class_presence_repository.dart';
import 'not_going/not_going_look.dart';
import 'not_going/not_going_sheet.dart';

/// Presença do aluno nas aulas da turma (T1, T3, T6): botão do "Próximo
/// treino", as idas para o check-in e a reposição e a folha do "Não vou".

void openTrainingCheckIn(BuildContext context, TrainingSession t) {
  context.pushNamed(
    AppRouteNames.athleteTrainingCheckIn,
    pathParameters: {'sessionId': t.id},
  );
}

void openTrainingMakeup(BuildContext context, {String? creditId}) =>
    _pushMakeup(GoRouter.of(context), creditId);

void _pushMakeup(GoRouter router, String? creditId) => unawaited(
  router.pushNamed(
    AppRouteNames.athleteTrainingMakeup,
    queryParameters: {'credito': ?creditId},
  ),
);

void _toast(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// "Vou" — confirma (ou volta atrás no "Não vou").
Future<bool> confirmTrainingPresence(
  BuildContext context,
  WidgetRef ref,
  TrainingSession t,
) async {
  try {
    await ref
        .read(classPresenceRepositoryProvider)
        .respond(sessionId: t.id, going: true);
    refreshAthleteClassPresence(ref);
    if (context.mounted) _toast(context, 'Presença confirmada.');
    return true;
  } on ClassPresenceException catch (e) {
    if (context.mounted) _toast(context, e.message);
    return false;
  }
}

/// Folha "Não vou à aula" (T6). O resultado aparece na própria folha; daqui
/// só sai a ida para a escolha da reposição, quando o atleta pede.
Future<void> showTrainingNotGoingSheet(
  BuildContext context,
  TrainingSession t, {
  Future<void>? after,
}) async {
  // O aviso muda a agenda com a folha ainda aberta, e quem a abriu pode sair
  // da tela antes de ela fechar: a ida não depende do [context].
  final router = GoRouter.maybeOf(context);
  final creditId = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: NotGoingLook.veil,
    builder: (_) => TrainingNotGoingSheet(training: t, after: after),
  );
  if (creditId == null || router == null) return;
  _pushMakeup(router, creditId);
}

/// O que a presença do treino pede agora e o que o toque faz: abre o
/// check-in, confirma ("Vou", inclusive de volta de um "Não vou") ou, já
/// confirmada, abre a folha do "Não vou". O desenho é de quem usa.
class TrainingPresenceBuilder extends ConsumerStatefulWidget {
  const TrainingPresenceBuilder({
    super.key,
    required this.training,
    required this.builder,
  });

  final TrainingSession training;

  /// `status` nulo = este treino não tem presença pelo app; `onTap` nulo =
  /// nada a fazer agora (check-in feito ou resposta sendo enviada).
  final Widget Function(
    BuildContext context,
    TrainingPresenceStatus? status,
    VoidCallback? onTap,
    bool busy,
  )
  builder;

  @override
  ConsumerState<TrainingPresenceBuilder> createState() =>
      _TrainingPresenceBuilderState();
}

class _TrainingPresenceBuilderState
    extends ConsumerState<TrainingPresenceBuilder> {
  bool _busy = false;

  Future<void> _confirm() async {
    setState(() => _busy = true);
    await confirmTrainingPresence(context, ref, widget.training);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.training;
    final now = ref.watch(professorLinksClockProvider)();
    final status = trainingPresenceStatus(t, now);
    final onTap = switch (status) {
      null || TrainingPresenceStatus.checkedIn => null,
      TrainingPresenceStatus.checkIn => () => openTrainingCheckIn(context, t),
      TrainingPresenceStatus.going => () => showTrainingNotGoingSheet(
        context,
        t,
      ),
      TrainingPresenceStatus.notGoing ||
      TrainingPresenceStatus.awaiting => _busy ? null : _confirm,
    };
    return widget.builder(context, status, onTap, _busy);
  }
}
