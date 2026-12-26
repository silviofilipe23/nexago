import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/ui/nexa_skeleton.dart';
import '../../../athlete_training/application/athlete_training_providers.dart'
    show athleteTrainingCentersProvider;
import '../../../athlete_training/domain/training_center.dart'
    show TrainingCenterLink;
import '../../application/messages_providers.dart';
import '../../domain/inbox_sections.dart';
import '../center_chat_contacts_sheet.dart';
import '../messages_widgets.dart' show openConversationWith;
import 'roda_style.dart';

/// Folha "Nova mensagem" do aluno: os centros de treinamento e os
/// professores dele (`getMyProfessors`), com "Agendar particular". Arrasta
/// para fechar.
Future<void> showStudentNewMessageSheet(BuildContext context) {
  final colors = context.themeColors;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.rodaSheet,
    barrierColor: const Color(0xFF020203).withValues(alpha: 0.62),
    clipBehavior: Clip.antiAlias,
    constraints: BoxConstraints(
      maxWidth: 640,
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (_) => const _NewMessageSheet(),
  );
}

class _NewMessageSheet extends ConsumerWidget {
  const _NewMessageSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final async = ref.watch(myProfessorsProvider);
    final professors = async.valueOrNull;
    final repo = ref.read(messagesRepositoryProvider);
    // Centros de treinamento do aluno: falar com a recepção ou o professor.
    final centers =
        ref.watch(athleteTrainingCentersProvider).valueOrNull ??
        const <TrainingCenterLink>[];

    /// Fecha a folha e segue na tela de baixo.
    void leave(void Function(BuildContext outer) go) {
      final outer = Navigator.of(context).context;
      Navigator.of(context).pop();
      go(outer);
    }

    return Column(
      key: const Key('new-message-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 5,
            margin: const EdgeInsets.only(top: 10, bottom: 17),
            decoration: BoxDecoration(
              color: colors.onSurface.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: 16 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Nova mensagem',
                          style: rodaSora(
                              25, 32, FontWeight.w800, colors.onSurface,
                              spacing: -1),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        centers.isEmpty
                            ? 'Para um professor das suas aulas'
                            : 'Para o centro ou um professor das suas aulas',
                        style: rodaSora(
                            14, 20, FontWeight.w600, colors.rodaSoft,
                            spacing: 0),
                      ),
                    ],
                  ),
                ),
                for (final c in centers)
                  _ContactRow(
                    key: Key('new-message-center-${c.centerId}'),
                    avatar: RodaAvatar(
                      initials: conversationInitials(c.name),
                      tone: colors.isDark
                          ? AppColors.brandHover
                          : colors.brandText,
                      size: 52,
                      mark: RodaPlaceMark.sun,
                    ),
                    name: c.name,
                    role: 'Centro de treinamento · recepção ou professor',
                    onTap: () => leave(
                      (outer) => showCenterChatContactsSheet(
                        outer,
                        centerId: c.centerId,
                      ),
                    ),
                  ),
                if (professors == null && async.hasError)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: RodaMessage(
                      title: 'Não foi possível carregar seus professores',
                      actionKey: const Key('new-message-retry'),
                      actionLabel: 'Tentar de novo',
                      onAction: () => ref.invalidate(myProfessorsProvider),
                    ),
                  )
                else if (professors == null)
                  for (var i = 0; i < 2; i++) const _ContactSkeleton()
                else if (professors.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                    child: Text(
                      'Você ainda não tem professor no nexaGO. Quando entrar '
                      'numa turma ou na carteira de um professor, ele aparece '
                      'aqui.',
                      style: rodaSora(14, 21, FontWeight.w400, colors.rodaSoft,
                          spacing: 0),
                    ),
                  )
                else
                  for (final p in professors)
                    _ContactRow(
                      key: Key('new-message-professor-${p.professorUid}'),
                      avatar: RodaAvatar(
                        initials: conversationInitials(p.name),
                        photoUrl: p.photoUrl,
                        tone: professorTone(p.professorUid, colors),
                        size: 52,
                      ),
                      name: p.name,
                      role: 'Professor',
                      onTap: () => leave(
                        (outer) => openConversationWith(
                          outer,
                          () => repo.openStudentConversation(p.professorUid),
                          professorMode: false,
                        ),
                      ),
                      // Fase 10: agendar particular com o professor.
                      action: RodaPillButton(
                        key: Key('new-message-book-${p.professorUid}'),
                        label: 'Agendar particular',
                        semanticLabel: 'Agendar particular com ${p.name}',
                        fontSize: 13,
                        padding: 15,
                        onTap: () => leave(
                          (outer) => outer.pushNamed(
                            AppRouteNames.athletePrivateLessonBook,
                            pathParameters: {'professorUid': p.professorUid},
                            extra: p.name,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    super.key,
    required this.avatar,
    required this.name,
    required this.role,
    required this.onTap,
    this.action,
  });

  final Widget avatar;
  final String name;
  final String role;
  final VoidCallback onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: rodaSora(16, 21, FontWeight.w700, colors.onSurface,
              spacing: -0.5),
        ),
        const SizedBox(height: 2),
        Text(
          role,
          style: rodaSora(13, 18, FontWeight.w600, colors.rodaSoft, spacing: 0),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, box) {
          // Sem espaço ao lado do nome, o botão desce para baixo dele.
          final below = action != null &&
              box.maxWidth <
                  350 * MediaQuery.textScalerOf(context).scale(16) / 16;
          return RodaPressable(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            pressedScale: 0.97,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 80),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    ExcludeSemantics(child: avatar),
                    const SizedBox(width: 13),
                    Expanded(
                      child: below
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                text,
                                const SizedBox(height: 8),
                                action!,
                              ],
                            )
                          : text,
                    ),
                    if (action != null && !below) ...[
                      const SizedBox(width: 8),
                      action!,
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ContactSkeleton extends StatelessWidget {
  const _ContactSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Row(
          children: [
            NexaSkeleton.circle(size: 52),
            SizedBox(width: 13),
            NexaSkeleton(width: 140, height: 16),
          ],
        ),
      );
}
