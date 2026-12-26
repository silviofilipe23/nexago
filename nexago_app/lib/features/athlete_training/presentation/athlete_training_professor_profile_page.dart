import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../messages/application/messages_providers.dart';
import '../../messages/presentation/messages_widgets.dart';
import '../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../professor_mode/presentation/availability/athlete_private_lessons_pages.dart'
    show openPrivateLessonBooking;
import '../../professor_mode/presentation/widgets/professor_students_widgets.dart';
import '../application/athlete_training_providers.dart';
import '../domain/public_professor.dart';
import '../infrastructure/class_presence_repository.dart'
    show ClassPresenceException;
import 'widgets/professor_contact_request.dart'
    show sendProfessorContactRequest;
import 'widgets/professor_profile/professor_profile_arena_row.dart';
import 'widgets/professor_profile/professor_profile_contact_sheet.dart';
import 'widgets/professor_profile/professor_profile_cover.dart';
import 'widgets/professor_profile/professor_profile_dock.dart';
import 'widgets/professor_profile/professor_profile_plan_row.dart';
import 'widgets/professor_profile/professor_profile_style.dart';

/// T11 · Perfil do professor visto pelo atleta: onde dá aula (equipe da arena
/// × independente, porque muda quem cobra), nota dos feedbacks e os planos
/// de particular (só com a disponibilidade publicada no perfil).
///
/// Aluno dele: Mensagem e Agendar. Quem ainda não é aluno: "Pedir contato" —
/// o professor recebe o perfil e decide se convida para a carteira.
class AthleteTrainingProfessorProfilePage extends ConsumerStatefulWidget {
  const AthleteTrainingProfessorProfilePage({
    super.key,
    required this.professorUid,
  });

  final String professorUid;

  @override
  ConsumerState<AthleteTrainingProfessorProfilePage> createState() =>
      _AthleteTrainingProfessorProfilePageState();
}

class _AthleteTrainingProfessorProfilePageState
    extends ConsumerState<AthleteTrainingProfessorProfilePage>
    with SingleTickerProviderStateMixin {
  /// Abertura da folha de contato: a página recua junto com ela.
  late final AnimationController _sheet = AnimationController(vsync: this);

  bool _busy = false;

  /// Pedido feito nesta tela (o servidor confirma na próxima leitura).
  bool _requested = false;

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _message() async {
    setState(() => _busy = true);
    await openConversationWith(
      context,
      () => ref
          .read(messagesRepositoryProvider)
          .openStudentConversation(widget.professorUid),
      professorMode: false,
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _requestContact(PublicProfessor p) async {
    final still = MediaQuery.disableAnimationsOf(context);
    _sheet
      ..duration = still ? Duration.zero : AppMotion.slow
      ..reverseDuration = still ? Duration.zero : AppMotion.base;
    final message = await showProfessorProfileContactSheet(
      context,
      professorName: p.name,
      animation: _sheet,
    );
    if (message == null || !mounted) return;
    setState(() => _busy = true);
    final requested = await sendProfessorContactRequest(
      context,
      ref,
      professorUid: widget.professorUid,
      name: p.name,
      message: message,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (requested) _requested = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(publicProfessorProvider(widget.professorUid));
    final p = async.valueOrNull;

    if (p == null) {
      return ProfessorLinksScaffold(
        title: 'Professor',
        onBack: () => popOrGo(context, AppRoutes.athleteTrainingProfessors),
        body: NexaReadableInset(
          builder: (_, inset) => ListView(
            padding: EdgeInsets.fromLTRB(20 + inset, 8, 20 + inset, 40),
            children: [
              if (async.hasError)
                ProfessorRetryCard(
                  message: async.error is ClassPresenceException
                      ? (async.error! as ClassPresenceException).message
                      : 'Não foi possível abrir o perfil.',
                  onRetry: () => ref.invalidate(
                    publicProfessorProvider(widget.professorUid),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.brand),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return _SheetRecess(
      animation: _sheet,
      child: Scaffold(
        backgroundColor: context.themeColors.canvas,
        extendBody: true,
        // Só a folha tem campo de texto, e ela sobe sozinha com o teclado.
        resizeToAvoidBottomInset: false,
        bottomNavigationBar: ProfessorProfileDock(
          isMyProfessor: p.isMyProfessor,
          acceptsPrivate: p.acceptsPrivate,
          requested: _requested || p.contactRequested,
          busy: _busy,
          onMessage: _message,
          onBook: () => openPrivateLessonBooking(
            context,
            professorUid: p.professorUid,
            professorName: p.name,
          ),
          onContact: () => _requestContact(p),
        ),
        body: _ProfileBody(
          professor: p,
          requested: _requested || p.contactRequested,
        ),
      ),
    );
  }
}

/// Capa que colapsa + arenas + planos, numa rolagem só.
class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.professor, required this.requested});

  final PublicProfessor professor;
  final bool requested;

  @override
  Widget build(BuildContext context) {
    final p = professor;
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final cover = ProfessorProfileCoverDelegate(
          professor: p,
          requested: requested && !p.isMyProfessor,
          safeTop: padding.top,
          inset: NexaContentWidth.insetFor(box.maxWidth),
          onBack: () => popOrGo(context, AppRoutes.athleteTrainingProfessors),
        );
        return CustomScrollView(
          slivers: [
            SliverPersistentHeader(pinned: true, delegate: cover),
            SliverNexaContentWidth(
              sliver: SliverToBoxAdapter(
                child: ConstrainedBox(
                  // Conteúdo curto ainda rola o bastante para a capa virar
                  // barra: ela nunca para no meio do caminho.
                  constraints: BoxConstraints(
                    minHeight: (box.maxHeight - cover.minExtent).clamp(
                      0,
                      double.infinity,
                    ),
                  ),
                  child: Padding(
                    // Com `extendBody`, o `padding.bottom` já é o da doca.
                    padding: EdgeInsets.only(
                      top: 20,
                      bottom: padding.bottom + 38,
                    ),
                    child: _sections(context, p),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _sections(BuildContext context, PublicProfessor p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p.arenas.isNotEmpty) ...[
          const ProfessorProfileSectionTitle('Onde dá aula'),
          for (final a in p.arenas)
            ProfessorProfileArenaRow(
              key: Key('professor-profile-arena-${a.arenaId}'),
              arena: a,
              onTap: () => context.pushNamed(
                AppRouteNames.arenaDetail,
                pathParameters: {'arenaId': a.arenaId},
              ),
            ),
        ],
        if (p.plans.isNotEmpty) ...[
          ProfessorProfileSectionTitle(
            'Particular',
            top: p.arenas.isEmpty ? 0 : 30,
          ),
          Column(
            key: const Key('professor-profile-plans'),
            children: [
              for (final plan in p.plans) ProfessorProfilePlanRow(plan: plan),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Text(
              'Cobrados direto pelo professor, por Pix ou cartão.',
              style: ProfessorProfileStyle.text(
                12.5,
                line: 18,
                color: context.themeColors.onSurfaceMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A página recua (escala e cantos) enquanto a folha de contato está aberta.
class _SheetRecess extends StatelessWidget {
  const _SheetRecess({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ColoredBox(
      color: context.themeColors.canvas,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (_, child) {
          final t = still ? 0.0 : AppMotion.curve.transform(animation.value);
          return Transform.scale(
            scale: 1 - 0.05 * t,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28 * t),
              clipBehavior: t == 0 ? Clip.none : Clip.antiAlias,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
