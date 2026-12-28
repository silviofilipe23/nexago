import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/links/open_external_url.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/time/nexago_event_timezone.dart';
import '../../arena/domain/aulas/arena_class_logic.dart';
import '../../arenas/domain/arena_booking_success_actions.dart';
import '../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale;
import '../../athlete_training/presentation/athlete_training_find_professor_page.dart'
    show openProfessorProfile;
import '../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../professor_mode/presentation/widgets/professor_students_widgets.dart'
    show ProfessorRetryCard;
import '../application/class_directory_providers.dart';
import '../domain/class_directory.dart';
import '../domain/class_directory_logic.dart';
import '../domain/class_provider_palco.dart';
import 'class_trial_booking_page.dart';
import 'widgets/imersiva/class_look.dart';
import 'widgets/palco/palco_body.dart';
import 'widgets/palco/palco_class_card.dart';
import 'widgets/palco/palco_day_rail.dart';
import 'widgets/palco/palco_dock_bar.dart';
import 'widgets/palco/palco_metrics.dart';
import 'widgets/palco/palco_program_chips.dart';
import 'widgets/palco/palco_sheet.dart';
import 'widgets/palco/palco_sheet_controller.dart';
import 'widgets/palco/palco_sheet_header.dart';
import 'widgets/palco/palco_stage.dart';

/// Mensagem do WhatsApp ao local, com a turma escolhida quando houver.
String classDirectoryContactMessage(
  ClassProviderDetail d,
  DirectoryClass? c,
) {
  final trial = d.trial != null;
  if (c == null) {
    return trial
        ? 'Olá! Vi as aulas de ${d.name} no NexaGO e quero agendar uma aula experimental.'
        : 'Olá! Vi as aulas de ${d.name} no NexaGO e quero saber mais.';
  }
  final days = c.weekdays.map(arenaClassWeekdayShort).join('/');
  final when = [days, c.startTime].where((s) => s.isNotEmpty).join(' ');
  final ask = c.openSpots == 0
      ? 'Ela está lotada — dá para entrar na lista de espera?'
      : trial
          ? 'Quero agendar uma aula experimental.'
          : 'Quero saber como entrar.';
  return 'Olá! Vi no NexaGO a turma ${c.name}'
      '${when.isEmpty ? '' : ' ($when)'} de ${d.name}. $ask';
}

/// H4 (arena) e H5 (CT) · o local no detalhe: turmas por dia com ocupação,
/// planos, professores, onde fica e o contato. Sem matrícula pelo app — a
/// arena/CT matricula pelo painel depois do contato.
///
/// Desenho "Palco": a capa de borda a borda e uma folha que sobe sobre ela em
/// dois encaixes. A folha e a cápsula do topo moram em `widgets/palco/`; aqui
/// ficam a escolha do dia, do programa e da turma, e o que cada toque abre.
class ClassProviderDetailPage extends ConsumerStatefulWidget {
  const ClassProviderDetailPage({
    super.key,
    required this.kind,
    required this.id,
  });

  final ClassProviderKind kind;
  final String id;

  @override
  ConsumerState<ClassProviderDetailPage> createState() =>
      _ClassProviderDetailPageState();
}

class _ClassProviderDetailPageState
    extends ConsumerState<ClassProviderDetailPage> {
  final PalcoSheetController _sheet = PalcoSheetController();
  final GlobalKey _plansKey = GlobalKey();

  int? _day;
  String? _program;

  /// Turma tocada; sem toque, vale a [palcoDefaultClass] do dia.
  String? _tappedClass;

  /// Até os planos: o respiro entre eles e a régua presa.
  static const double _plansGap = 14;

  ({ClassProviderKind kind, String id}) get _key =>
      (kind: widget.kind, id: widget.id);

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  void _back() => popOrGo(context, AppRoutes.classDirectory);

  void _pickDay(int day) {
    setState(() {
      _day = day;
      _tappedClass = null;
    });
    // Rolada até os planos, a troca aconteceria fora da vista.
    if (_sheet.scrolled > _sheet.headerExtent) _sheet.showClasses();
  }

  void _pickProgram(String? program) {
    setState(() {
      _program = program;
      _tappedClass = null;
    });
    if (_sheet.scrolled > _sheet.headerExtent) _sheet.showClasses();
  }

  void _seePlans() {
    final plans = _plansKey.currentContext;
    if (plans != null) _sheet.reveal(plans, gap: _plansGap);
  }

  void _bookTrial(ClassProviderDetail d, DirectoryClass? c) =>
      openClassTrialBooking(
        context,
        d,
        classId: c == null || c.openSpots == 0 ? null : c.classId,
      );

  Future<void> _openWhatsApp(String url) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await openExternalUrl(url)) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Não foi possível abrir o WhatsApp.')),
    );
  }

  /// `null` sem telefone publicado.
  VoidCallback? _contact(ClassProviderDetail d, DirectoryClass? c) {
    final url = ArenaBookingSuccessActions.buildWhatsAppUrl(
      phone: d.contactPhone,
      message: classDirectoryContactMessage(d, c),
    );
    return url == null ? null : () => _openWhatsApp(url);
  }

  /// Sem turma, a linha "0 turmas" sai: a folha já diz que não há nenhuma.
  static PalcoSummary _summaryOf(List<DirectoryClass> classes, String? level) {
    final s = palcoSummary(classes, athleteLevel: level);
    if (classes.isNotEmpty) return s;
    return PalcoSummary(
      title: s.title,
      short: s.short,
      hasOpening: s.hasOpening,
      subtitle: '',
      subtitleIsLevel: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(classProviderDetailProvider(_key));
    final d = async.valueOrNull;
    final level = ref.watch(athleteClassLevelProvider)?.code;
    final now = ref.watch(classDirectoryClockProvider);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      // Desenhado e aprovado nos tamanhos finais: fora da redução de 90%.
      body: SumulaTextScale(
        child: d == null
            ? _Waiting(
                error: async.hasError ? async.error : null,
                onBack: _back,
                onRetry: () =>
                    ref.invalidate(classProviderDetailProvider(_key)),
              )
            : LayoutBuilder(
                builder: (context, constraints) => _palco(
                  context,
                  d,
                  constraints.biggest,
                  level: level,
                  today: toNexagoEventLocal(now()).weekday,
                ),
              ),
      ),
    );
  }

  Widget _palco(
    BuildContext context,
    ClassProviderDetail d,
    Size size, {
    required String? level,
    required int today,
  }) {
    final colors = context.themeColors;
    final tone = ClassOriginTone.of(d.kind, colors);
    final classes = palcoClassesOf(d, _program);
    final days = directoryWeekdays(classes);
    final day = _day != null && days.contains(_day)
        ? _day!
        : directoryInitialWeekday(days, today);
    final dayClasses = directoryClassesOn(classes, day);
    final selected =
        dayClasses.where((c) => c.classId == _tappedClass).firstOrNull ??
            palcoDefaultClass(dayClasses, level);
    final contact = _contact(d, selected);
    final dock = palcoDock(
      d,
      classes: classes,
      selected: selected,
      weekday: day,
      hasContact: contact != null,
    );
    final summary = _summaryOf(classes, level);
    final plans = palcoPlansOf(d, _program);
    final priceFrom = palcoPriceFrom(plans);
    final hasChips = d.programs.length > 1;
    final metrics = PalcoMetrics.of(
      context,
      size: size,
      name: d.name,
      summary: summary,
      priceFrom: priceFrom,
      hasSports: d.sports.isNotEmpty,
      hasRail: days.isNotEmpty,
      hasChips: hasChips,
      cardHeight: PalcoClassCard.heightFor(MediaQuery.textScalerOf(context)),
    );
    _sheet.configure(
      travel: metrics.travel,
      still: MediaQuery.disableAnimationsOf(context),
    );
    final text = metrics.margins +
        const EdgeInsets.symmetric(horizontal: ClassLook.textInset);
    final gutters = metrics.margins +
        const EdgeInsets.symmetric(horizontal: ClassLook.gutter);

    return Stack(
      fit: StackFit.expand,
      children: [
        PalcoStage(
          controller: _sheet,
          metrics: metrics,
          name: d.name,
          kindLabel: d.kind.tagLabel,
          sports: d.sports,
          meta: palcoStageMeta(d),
          coverUrl: d.coverUrl,
          summary: summary,
          tone: tone,
        ),
        PalcoSheet(
          controller: _sheet,
          metrics: metrics,
          tone: tone,
          header: Padding(
            padding: text,
            child: PalcoSheetHeader(
              summary: summary,
              priceFrom: priceFrom,
              tone: tone,
              onSeePlans: _seePlans,
            ),
          ),
          rail: days.isEmpty && !hasChips
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasChips)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: PalcoProgramChips(
                          programs: d.programs,
                          selected: _program,
                          onChanged: _pickProgram,
                          tone: tone,
                          padding: gutters,
                        ),
                      ),
                    if (days.isNotEmpty)
                      Padding(
                        padding: gutters.copyWith(top: 14, bottom: 10),
                        child: PalcoDayRail(
                          days: palcoDays(
                            classes,
                            today: today,
                            athleteLevel: level,
                          ),
                          selected: day,
                          onChanged: _pickDay,
                          tone: tone,
                        ),
                      ),
                  ],
                ),
          body: PalcoBody(
            detail: d,
            classes: classes,
            plans: plans,
            days: days,
            day: day,
            selected: selected,
            athleteLevel: level,
            tone: tone,
            margins: metrics.margins,
            plansKey: _plansKey,
            onDay: _pickDay,
            onClass: (c) => setState(() {
              _day = day;
              _tappedClass = c.classId;
            }),
            onTrial: () => _bookTrial(d, selected),
            onProfessor: (uid) => openProfessorProfile(context, uid),
            onContact: _contact(d, null),
          ),
          dock: PalcoDockBar(
            state: dock,
            tone: tone,
            onAction: dock.action == PalcoDockAction.bookTrial
                ? () => _bookTrial(d, selected)
                : contact,
          ),
        ),
        Positioned(
          left: metrics.margins.left +
              ClassLook.gutter -
              (PalcoBackButton.target - PalcoMetrics.backSize) / 2,
          top: metrics.backTop -
              (PalcoBackButton.target - PalcoMetrics.backSize) / 2,
          child: PalcoBackButton(onTap: _back),
        ),
      ],
    );
  }
}

/// Enquanto o detalhe não chega, ou quando ele falha.
class _Waiting extends StatelessWidget {
  const _Waiting({
    required this.error,
    required this.onBack,
    required this.onRetry,
  });

  /// `null` = ainda carregando.
  final Object? error;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  static const String _action = 'Não foi possível carregar as aulas';

  static String _message(Object error) {
    // O repositório já lança a frase inteira: sem isto ela sairia repetida.
    final own = friendlyErrorReason(error);
    if (own != null && own.startsWith(_action)) return own;
    return friendlyErrorMessage(
      error,
      action: _action,
      logReason: 'class_provider_detail:load',
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: ProfessorLinksRoundButton(
                icon: Icons.arrow_back_rounded,
                semanticLabel: 'Voltar',
                onTap: onBack,
              ),
            ),
            Expanded(
              child: Center(
                child: error == null
                    ? const CircularProgressIndicator(color: AppColors.brand)
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: ProfessorRetryCard(
                          message: _message(error!),
                          onRetry: onRetry,
                        ),
                      ),
              ),
            ),
          ],
        ),
      );
}
