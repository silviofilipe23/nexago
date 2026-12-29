import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/application/professor_links_providers.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../application/athlete_training_providers.dart';
import '../../domain/athlete_training.dart';
import '../../domain/class_presence.dart';
import '../../infrastructure/class_presence_repository.dart';
import 'not_going/not_going_look.dart';
import 'not_going/not_going_sheet.dart';

/// Presença do aluno nas aulas da turma (T1, T3, T6): botão do "Próximo
/// treino", "Vou / Não vou" na lista e a folha do "Não vou".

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
  TrainingSession t,
) async {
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
    builder: (_) => TrainingNotGoingSheet(training: t),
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

/// Rodapé da linha em Minhas aulas (T3): "Vou / Não vou" enquanto não
/// respondeu; depois, o que ficou e como mudar.
class TrainingRsvpFooter extends ConsumerStatefulWidget {
  const TrainingRsvpFooter({super.key, required this.training});

  final TrainingSession training;

  /// Tem o que mostrar para este treino?
  static bool appliesTo(TrainingSession t, DateTime now) =>
      trainingCanCheckIn(t, now) || trainingCanRespond(t, now);

  @override
  ConsumerState<TrainingRsvpFooter> createState() => _TrainingRsvpFooterState();
}

class _TrainingRsvpFooterState extends ConsumerState<TrainingRsvpFooter> {
  bool _busy = false;

  Future<void> _going() async {
    setState(() => _busy = true);
    await confirmTrainingPresence(context, ref, widget.training);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = widget.training;
    final now = ref.watch(professorLinksClockProvider)();
    final id = t.id;
    if (trainingCanCheckIn(t, now)) {
      return _MiniButton(
        key: Key('training-row-checkin-$id'),
        label: 'Fazer check-in',
        icon: Icons.location_on_outlined,
        color: AppColors.brand,
        on: true,
        onTap: () => openTrainingCheckIn(context, t),
      );
    }
    final rsvp = trainingRsvp(t);
    if (rsvp == null) {
      return Row(
        children: [
          Expanded(
            child: _MiniButton(
              key: Key('training-row-going-$id'),
              label: 'Vou',
              icon: Icons.check_rounded,
              color: colors.win,
              on: true,
              loading: _busy,
              onTap: _busy ? null : _going,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _MiniButton(
              key: Key('training-row-not-going-$id'),
              label: 'Não vou',
              onTap: _busy ? null : () => showTrainingNotGoingSheet(context, t),
            ),
          ),
        ],
      );
    }
    final credits = ref.watch(athleteClassCreditsProvider).valueOrNull;
    final credit = credits != null && creditForTraining(credits, t) != null;
    final (
      String text,
      Color tone,
      String action,
      VoidCallback onAction,
    ) = switch (rsvp) {
      ClassRsvp.going => (
        'Presença confirmada',
        colors.win,
        'Não vou',
        () => showTrainingNotGoingSheet(context, t),
      ),
      ClassRsvp.notGoing when credit => (
        '+1 crédito de reposição · escolher horário',
        ProfessorLinksStyle.blue,
        'Vou',
        _going,
      ),
      ClassRsvp.notGoing => (
        'Você avisou que não vai',
        colors.live,
        'Vou',
        _going,
      ),
    };
    final makeupLink = rsvp == ClassRsvp.notGoing && credit;
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            key: Key('training-row-status-$id'),
            behavior: HitTestBehavior.opaque,
            onTap: makeupLink
                ? () => openTrainingMakeup(
                    context,
                    creditId: creditForTraining(credits, t)?.creditId,
                  )
                : null,
            child: Text(
              text,
              maxLines: 2,
              style: AppTypography.bodyS.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colors.readableTone(tone),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          key: Key('training-row-change-$id'),
          onPressed: _busy ? null : onAction,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 32),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            foregroundColor: ProfessorLinksStyle.mute(colors),
          ),
          child: _busy
              ? const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(action),
        ),
      ],
    );
  }
}

/// Botão pequeno do protótipo (`AtMini`).
class _MiniButton extends StatelessWidget {
  const _MiniButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.on = false,
    this.loading = false,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final bool on;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final c = color ?? AppColors.brand;
    final fg = on ? colors.readableTone(c) : colors.onSurface;
    return Material(
      color: on ? c.withValues(alpha: 0.12) : ProfessorLinksStyle.soft(colors),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: on
              ? c.withValues(alpha: 0.47)
              : ProfessorLinksStyle.line2(colors),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 34,
          child: Center(
            child: loading
                ? SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 13, color: fg),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        label,
                        style: AppTypography.bodyS.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
