import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/app_currency_format.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../application/athlete_training_providers.dart';
import '../domain/athlete_training.dart';
import '../domain/training_center.dart';
import '../domain/training_plans.dart';
import '../infrastructure/class_presence_repository.dart'
    show ClassPresenceException;
import '../infrastructure/training_centers_repository.dart';
import 'widgets/training_add_art.dart';
import 'widgets/training_add_deck.dart';
import 'widgets/training_origin_widgets.dart';

/// O3 · Adicionar treino — um deck com um cartão por caminho (o convite do
/// centro, professor particular, turma de arena e centro de treinamento) e um
/// único botão fixo embaixo, que faz o que o cartão em foco oferece.
class AthleteTrainingAddPage extends ConsumerStatefulWidget {
  const AthleteTrainingAddPage({super.key});

  @override
  ConsumerState<AthleteTrainingAddPage> createState() =>
      _AthleteTrainingAddPageState();
}

/// Resposta a um convite, do toque até o cartão sair do deck.
enum _InviteStep { accepting, declining, leaving, accepted }

/// Convite que o servidor já não devolve, mas ainda está na tela.
typedef _HeldInvite = ({int index, CenterInvite invite});

class _AthleteTrainingAddPageState
    extends ConsumerState<AthleteTrainingAddPage> {
  static const _email = 'email';
  static const _private = 'private';
  static const _arena = 'arena';
  static const _center = 'center';
  static String _inviteId(CenterInvite i) => 'invite-${i.studentId}';

  /// Tempo do "Pronto!" na tela antes de abrir o centro.
  static const _celebration = Duration(milliseconds: 900);

  final _scroll = ScrollController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();

  /// Cartão em foco; `null` até a pessoa mexer (vale o primeiro do deck).
  String? _active;

  // Medidas do último layout, para levar o deck até um cartão.
  List<String> _ids = const [];
  double _step = 0;
  bool _driving = false;
  int _drive = 0;

  /// O convite chegou depois da tela aberta e tomou o lugar do cartão em
  /// foco: o botão espera um instante, para um toque a caminho de "Encontrar
  /// professor" não virar "Aceitar convite".
  bool _settling = false;
  Timer? _settleTimer;

  final _steps = <String, _InviteStep>{};
  final _held = <String, _HeldInvite>{};
  final _answered = <String>{};

  bool _codeOpen = false;
  bool _joining = false;
  String? _codeError;
  int _shakes = 0;
  ({String centerId, String centerName, bool already})? _joined;

  Timer? _codeFocusTimer;
  Timer? _openTimer;
  Timer? _toastTimer;
  String? _toast;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _code.addListener(_onCodeChanged);
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    _codeFocusTimer?.cancel();
    _openTimer?.cancel();
    _toastTimer?.cancel();
    _scroll.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  bool get _calm => MediaQuery.disableAnimationsOf(context);

  String get _focused =>
      _ids.contains(_active) || _ids.isEmpty ? _active ?? _private : _ids.first;

  // ── deck ───────────────────────────────────────────────────────────────

  void _onScroll() {
    if (_driving || !_scroll.hasClients || _ids.isEmpty || _step == 0) return;
    if (_steps.containsValue(_InviteStep.leaving)) return;
    final p = _scroll.position;
    if (!p.hasContentDimensions) return;
    final i = TrainingAddSnapPhysics.indexAt(
      p.pixels,
      _step,
      _ids.length,
      p.maxScrollExtent,
    );
    _focus(_ids[i]);
  }

  void _focus(String id) {
    if (id == _focused) return;
    HapticFeedback.selectionClick();
    _codeFocusTimer?.cancel();
    _codeFocus.unfocus();
    // Saiu do "Pronto!": não abre o centro por cima do que está vendo.
    _openTimer?.cancel();
    setState(() => _active = id);
  }

  Future<void> _goTo(String id) async {
    final index = _ids.indexOf(id);
    if (index < 0) return;
    _focus(id);
    if (!_scroll.hasClients) return;
    final to = TrainingAddSnapPhysics.offsetOf(
      index,
      _step,
      _scroll.position.maxScrollExtent,
    );
    if (_calm) {
      _scroll.jumpTo(to);
      return;
    }
    final drive = ++_drive;
    _driving = true;
    await _scroll.animateTo(
      to,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
    if (drive == _drive) _driving = false;
  }

  /// Encosta o deck no cartão em foco sem animar (mudou a lista de cartões
  /// ou a largura da tela).
  void _realign() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    final index = _ids.indexOf(_focused);
    if (index < 0) return;
    final p = _scroll.position;
    final to = TrainingAddSnapPhysics.offsetOf(index, _step, p.maxScrollExtent);
    if ((p.pixels - to).abs() < 1) return;
    _driving = true;
    _scroll.jumpTo(to);
    _driving = false;
  });

  void _onData(
    AsyncValue<MyTrainingCentersData>? _,
    AsyncValue<MyTrainingCentersData> now,
  ) {
    if (now.isLoading || !now.hasValue) return;
    // Lista nova do servidor: ela já sabe o que foi respondido.
    _answered.clear();
    final data = now.requireValue;
    if (_active == null &&
        _focused == _private &&
        data.unverifiedInvites == 0 &&
        data.invites.isNotEmpty) {
      _settling = true;
      _settleTimer?.cancel();
      _settleTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted) setState(() => _settling = false);
      });
    }
  }

  List<CenterInvite> _invites(MyTrainingCentersData? data) {
    final out = [
      for (final i in data?.invites ?? const <CenterInvite>[])
        if (!_answered.contains(i.studentId) && !_held.containsKey(i.studentId))
          i,
    ];
    final held = _held.values.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    for (final h in held) {
      out.insert(math.min(h.index, out.length), h.invite);
    }
    return out;
  }

  Future<void> _refresh() async {
    refreshAthleteTrainingCenters(ref);
    await ref.read(athleteTrainingCentersDataProvider.future);
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  // ── convite ────────────────────────────────────────────────────────────

  Future<void> _answer(CenterInvite invite, int index, bool accept) async {
    final id = invite.studentId;
    if (_steps.containsKey(id)) return;
    // A tela pode fechar antes da resposta: o contêiner continua valendo.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(
      () => _steps[id] = accept ? _InviteStep.accepting : _InviteStep.declining,
    );
    try {
      await ref
          .read(trainingCentersRepositoryProvider)
          .answerInvite(
            centerId: invite.centerId,
            studentId: id,
            accept: accept,
          );
    } on ClassPresenceException catch (e) {
      if (mounted) {
        setState(() => _steps.remove(id));
        _showToast(e.message);
      }
      return;
    } catch (_) {
      if (mounted) setState(() => _steps.remove(id));
      rethrow;
    }
    container.invalidate(athleteTrainingCentersDataProvider);
    if (!mounted) return;
    _answered.add(id);
    if (accept) {
      setState(() {
        _held[id] = (index: index, invite: invite);
        _steps[id] = _InviteStep.accepted;
      });
      if (_focused == _inviteId(invite)) {
        _openTimer = Timer(_celebration, () => _openInviteCenter(invite));
      }
      return;
    }
    // O foco passa para quem vai ocupar o lugar deste cartão.
    final at = _ids.indexOf(_inviteId(invite));
    final next = at >= 0 && at + 1 < _ids.length ? _ids[at + 1] : _private;
    final wasFocused = _focused == _inviteId(invite);
    setState(() {
      if (wasFocused) _active = next;
      if (_calm) {
        _steps.remove(id);
      } else {
        _held[id] = (index: index, invite: invite);
        _steps[id] = _InviteStep.leaving;
      }
    });
    _showToast('Convite recusado');
  }

  void _dropInvite(String studentId) {
    if (!mounted) return;
    setState(() {
      _held.remove(studentId);
      _steps.remove(studentId);
    });
  }

  Future<void> _openInviteCenter(CenterInvite invite) async {
    await _openCenter(
      invite.centerId,
      'Pronto! Você agora é aluno do ${invite.centerName}.',
    );
    _dropInvite(invite.studentId);
  }

  /// Abre o centro com o recado de sempre; volta quando a pessoa volta.
  Future<void> _openCenter(String centerId, String message) async {
    _openTimer?.cancel();
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    await context.pushNamed(
      AppRouteNames.athleteTrainingCenter,
      pathParameters: {'centerId': centerId},
    );
  }

  // ── código ─────────────────────────────────────────────────────────────

  String _lastCode = '';

  void _onCodeChanged() {
    final value = _code.value;
    // As casas só mostram o fim: o cursor escondido fica sempre lá.
    if (value.selection.isCollapsed &&
        value.selection.isValid &&
        value.selection.end != value.text.length) {
      _code.selection = TextSelection.collapsed(offset: value.text.length);
      return;
    }
    if (value.text == _lastCode) return;
    _lastCode = value.text;
    if (mounted) setState(() => _codeError = null);
  }

  bool get _codeReady =>
      _code.text.length == kTrainingAddCodeLength + 1 && _codeError == null;

  void _openCode() {
    setState(() => _codeOpen = true);
    // O teclado sobe quando o cartão já virou.
    _codeFocusTimer = Timer(Duration(milliseconds: _calm ? 0 : 320), () {
      if (mounted && _codeOpen) _codeFocus.requestFocus();
    });
  }

  void _closeCode() {
    _codeFocusTimer?.cancel();
    _codeFocus.unfocus();
    setState(() {
      _codeOpen = false;
      _codeError = null;
      _joined = null;
    });
    _code.clear();
  }

  Future<void> _join() async {
    if (_joining || !_codeReady) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _joining = true);
    try {
      final r = await ref
          .read(trainingCentersRepositoryProvider)
          .joinByCode(_code.text);
      container.invalidate(athleteTrainingCentersDataProvider);
      if (!mounted) return;
      _codeFocus.unfocus();
      setState(() => _joined = r);
      if (_focused == _center) {
        _openTimer = Timer(_celebration, () => _openJoined(r));
      }
    } on ClassPresenceException catch (e) {
      if (mounted) {
        setState(() {
          _codeError = e.message;
          _shakes++;
        });
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  static String _joinedMessage(
    ({String centerId, String centerName, bool already}) r,
  ) => r.already
      ? 'Você já é aluno do ${r.centerName}.'
      : 'Você agora é aluno do ${r.centerName}.';

  Future<void> _openJoined(
    ({String centerId, String centerName, bool already}) r,
  ) async {
    await _openCenter(
      r.centerId,
      r.already ? _joinedMessage(r) : 'Pronto! ${_joinedMessage(r)}',
    );
    if (mounted) _closeCode();
  }

  // ── tela ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.listen(athleteTrainingCentersDataProvider, _onData);
    final colors = context.themeColors;
    final data = ref.watch(athleteTrainingCentersDataProvider).valueOrNull;
    final invites = _invites(data);
    // O convite que está saindo já não conta na navegação.
    final counted = [
      for (final i in invites)
        if (_steps[i.studentId] != _InviteStep.leaving) i,
    ];
    final ids = [
      if ((data?.unverifiedInvites ?? 0) > 0) _email,
      for (final i in counted) _inviteId(i),
      _private,
      _arena,
      _center,
    ];
    if (!listEquals(ids, _ids)) {
      _ids = ids;
      if (!_steps.containsValue(_InviteStep.leaving)) _realign();
    }

    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final typing = keyboard > 0;
    final room = media.size.height - keyboard;
    final bottomGap = typing ? 10.0 : math.max(media.padding.bottom, 16.0);
    final codeOnTop =
        _codeOpen && !_joining && _joined == null && _focused == _center;

    return PopScope(
      canPop: !codeOnTop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeCode();
      },
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: NexaReadableInset(
          builder: (context, inset) => Padding(
            padding: EdgeInsets.only(
              top: media.padding.top + 7,
              bottom: bottomGap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(left: 8 + inset, right: 20 + inset),
                  child: _Header(
                    onBack: codeOnTop
                        ? _closeCode
                        : () => popOrGo(context, AppRoutes.athleteTrainings),
                  ),
                ),
                // Com o teclado numa tela baixa, o espaço é do código.
                if (!typing || room >= 500) ...[
                  const SizedBox(height: 8),
                  TrainingAddPills(
                    inset: 20 + inset,
                    active: _focused,
                    pills: _pills(counted),
                    onSelect: _goTo,
                  ),
                ],
                SizedBox(height: typing ? 8 : 12),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _deck(invites, inset, typing),
                      if (_toast case final text?)
                        Positioned(
                          left: 20 + inset,
                          right: 20 + inset,
                          bottom: 4,
                          child: Center(
                            child: TrainingAddToast(text, key: ValueKey(text)),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: typing ? 10 : 16),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20 + inset),
                  child: AbsorbPointer(
                    absorbing: _settling,
                    child: _dock(invites),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<TrainingAddPill> _pills(List<CenterInvite> invites) => [
    if (_ids.contains(_email))
      const TrainingAddPill(
        id: _email,
        label: 'E-mail',
        color: AppColors.pending,
        flex: 100,
      ),
    for (final (n, i) in invites.indexed)
      TrainingAddPill(
        id: _inviteId(i),
        label: invites.length == 1 ? 'Convite' : 'Convite ${n + 1}',
        color: _steps[i.studentId] == _InviteStep.accepted
            ? AppColors.win
            : trainingCenterColor,
        flex: invites.length == 1 ? 110 : 125,
      ),
    TrainingAddPill(
      id: _private,
      label: 'Particular',
      color: trainingOriginColor(TrainingOrigin.private),
      flex: 125,
    ),
    TrainingAddPill(
      id: _arena,
      label: 'Arena',
      color: trainingOriginColor(TrainingOrigin.arena),
      flex: 95,
    ),
    TrainingAddPill(
      id: _center,
      label: 'Centro',
      color: _joined != null ? AppColors.win : trainingCenterColor,
      flex: 100,
    ),
  ];

  Widget _deck(
    List<CenterInvite> invites,
    double inset,
    bool typing,
  ) => LayoutBuilder(
    builder: (context, box) {
      final lead = 20 + inset;
      // 326 num celular de 390: sobra a beirada do vizinho.
      final width = math.min(box.maxWidth - 2 * inset - 64, 420.0);
      // Numa tela muito alta o cartão não vira uma tira.
      final height = math.min(box.maxHeight, width * 2);
      final step = width + kTrainingAddCardGap;
      if (step != _step) {
        _step = step;
        _realign();
      }
      final spare = box.maxWidth - lead - width;
      // No celular o último cartão encosta na direita; na tela larga ele
      // ainda precisa conseguir chegar ao começo.
      final trail = spare > step / 2 ? spare : 20.0;
      final active = _ids.indexOf(_focused);

      Widget slot(String id, Widget child, {CenterInvite? invite}) {
        final leaving =
            invite != null && _steps[invite.studentId] == _InviteStep.leaving;
        return TrainingAddDeckSlot(
          key: ValueKey('training-add-slot-$id'),
          width: width,
          last: id == _center,
          focused: id == _focused,
          before: _ids.indexOf(id) < active,
          leaving: leaving,
          onFocus: () => _goTo(id),
          onLeft: () {
            if (invite != null) _dropInvite(invite.studentId);
          },
          child: child,
        );
      }

      return RefreshIndicator(
        color: AppColors.brand,
        onRefresh: _refresh,
        // Quem puxa é o conteúdo do cartão, dentro da rolagem lateral.
        notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            overscroll: false,
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          child: NotificationListener<ScrollStartNotification>(
            onNotification: (n) {
              // O dedo pegou o deck no meio do caminho: volta a mandar.
              if (n.dragDetails != null) _driving = false;
              return false;
            },
            child: SingleChildScrollView(
              key: const Key('training-add-deck'),
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              // O giro e o convite que sai passam da altura do deck.
              clipBehavior: Clip.none,
              physics: TrainingAddSnapPhysics(step: () => _step),
              padding: EdgeInsets.only(left: lead, right: trail),
              child: Center(
                child: SizedBox(
                  height: height,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_ids.contains(_email))
                        slot(
                          _email,
                          TrainingAddPosterCard(
                            key: const Key('center-invite-unverified'),
                            art: TrainingAddArt.mail,
                            color: AppColors.pending,
                            height: height,
                            focused: _focused == _email,
                            title: 'Confirme\nseu e-mail',
                            lead: 'Tem um convite de\ncentro para você.',
                            text:
                                'Confirme o e-mail da sua conta, pelo link '
                                'no seu e\u2011mail, para ver e aceitar.',
                          ),
                        ),
                      for (final i in invites)
                        slot(
                          _inviteId(i),
                          TrainingAddInviteCard(
                            key: Key('center-invite-${i.studentId}'),
                            invite: i,
                            height: height,
                            focused: _focused == _inviteId(i),
                            accepted:
                                _steps[i.studentId] == _InviteStep.accepted,
                          ),
                          invite: i,
                        ),
                      slot(_private, _privateCard(height)),
                      slot(_arena, _arenaCard(height)),
                      slot(_center, _centerCard(Size(width, height), typing)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _privateCard(double height) => TrainingAddPosterCard(
    key: const Key('training-add-private'),
    art: TrainingAddArt.whistle,
    color: trainingOriginColor(TrainingOrigin.private),
    height: height,
    focused: _focused == _private,
    title: 'Professor\nparticular',
    lead: 'Um professor só para você.',
    points: const [
      (TrainingAddGlyph.search, 'Você encontra e agenda'),
      (TrainingAddGlyph.calendar, 'Aula avulsa ou pacote'),
      (TrainingAddGlyph.card, 'Paga direto ao professor'),
    ],
  );

  Widget _arenaCard(double height) => TrainingAddPosterCard(
    key: const Key('training-add-arena'),
    art: TrainingAddArt.net,
    color: trainingOriginColor(TrainingOrigin.arena),
    height: height,
    focused: _focused == _arena,
    title: 'Turma\nde arena',
    lead: 'Treine em grupo, perto de você.',
    points: const [
      (TrainingAddGlyph.repeat, 'Turma fixa'),
      (TrainingAddGlyph.people, 'Professores da equipe da arena'),
      (TrainingAddGlyph.card, 'Paga à arena'),
    ],
  );

  Widget _centerCard(Size size, bool typing) => TrainingAddFlipCard(
    key: const Key('training-add-center'),
    flipped: _codeOpen,
    front: TrainingAddPosterCard(
      art: TrainingAddArt.stairs,
      color: trainingCenterColor,
      height: size.height,
      focused: _focused == _center && !_codeOpen,
      title: 'Centro de\ntreinamento',
      lead: 'Um programa para subir de nível.',
      points: const [
        (TrainingAddGlyph.levels, 'Níveis, com matrícula'),
        (TrainingAddGlyph.key, 'Entra com o código do centro'),
        (TrainingAddGlyph.card, 'Mensalidade do centro'),
      ],
    ),
    back: switch (_joined) {
      final r? => TrainingAddDoneCard(text: _joinedMessage(r)),
      null => TrainingAddCodeCard(
        key: const Key('training-add-code'),
        size: size,
        controller: _code,
        focusNode: _codeFocus,
        typing: typing,
        sending: _joining,
        error: _codeError,
        shakes: _shakes,
        onSubmit: _join,
        onClose: _closeCode,
      ),
    },
  );

  Widget _dock(List<CenterInvite> invites) {
    final id = _focused;
    for (final (index, i) in invites.indexed) {
      if (_inviteId(i) == id) return _inviteDock(i, index);
    }
    return TrainingAddDock(
      action: switch (id) {
        _email => TrainingAddAction(
          keyName: 'training-add-email-ok',
          label: 'Entendi',
          background: TrainingAddStyle.neutral(context.themeColors),
          foreground: context.themeColors.onSurface,
          onTap: () => _goTo(_ids[1]),
        ),
        _arena => TrainingAddAction(
          keyName: 'training-add-arena-go',
          label: 'Ver arenas perto de mim',
          background: trainingOriginColor(TrainingOrigin.arena),
          onTap: () => context.go(AppRoutes.discover),
        ),
        _center => _centerAction(),
        _ => TrainingAddAction(
          keyName: 'training-add-private-go',
          label: 'Encontrar professor',
          background: trainingOriginColor(TrainingOrigin.private),
          onTap: () =>
              context.pushNamed(AppRouteNames.athleteTrainingFindProfessor),
        ),
      },
    );
  }

  Widget _inviteDock(CenterInvite i, int index) {
    final step = _steps[i.studentId];
    if (step == _InviteStep.accepted) {
      return TrainingAddDock(
        action: TrainingAddAction(
          keyName: 'training-add-open-center',
          label: 'Abrir o centro',
          background: AppColors.win,
          onTap: () => _openInviteCenter(i),
        ),
      );
    }
    final accepting = step == _InviteStep.accepting;
    return TrainingAddDock(
      action: TrainingAddAction(
        keyName: 'center-invite-accept-${i.studentId}',
        label: accepting ? 'Aceitando…' : 'Aceitar convite',
        background: trainingCenterColor,
        arrow: false,
        busy: accepting,
        onTap: step != null ? null : () => _answer(i, index, true),
      ),
      decline: TrainingAddDecline(
        keyName: 'center-invite-decline-${i.studentId}',
        busy: step == _InviteStep.declining,
        enabled: step == null,
        onTap: () => _answer(i, index, false),
      ),
    );
  }

  TrainingAddAction _centerAction() {
    final colors = context.themeColors;
    if (_joined case final r?) {
      return TrainingAddAction(
        keyName: 'training-add-open-center',
        label: 'Abrir o centro',
        background: AppColors.win,
        onTap: () => _openJoined(r),
      );
    }
    if (!_codeOpen) {
      return TrainingAddAction(
        keyName: 'training-add-code-toggle',
        label: 'Entrar com código',
        background: trainingCenterColor,
        onTap: _openCode,
      );
    }
    final on = _joining || _codeReady;
    return TrainingAddAction(
      keyName: 'training-add-code-join',
      label: _joining ? 'Entrando…' : 'Entrar',
      background: on
          ? trainingCenterColor
          : TrainingAddStyle.offBackground(colors),
      foreground: on ? trainingAddInk : TrainingAddStyle.offForeground(colors),
      arrow: false,
      busy: _joining,
      onTap: _joining || !_codeReady ? null : _join,
    );
  }
}

/// Voltar e o nome da tela, sem subtítulo.
class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Semantics(
            container: true,
            button: true,
            label: 'Voltar',
            child: TrainingAddPressable(
              key: const Key('training-add-back'),
              onTap: onBack,
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: TrainingAddIcon(
                    TrainingAddGlyph.back,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Adicionar treino',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TrainingAddStyle.display(
                  22,
                  28,
                  tracking: -.02,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Convite pendente do centro: turma, horário e mensalidade, com
/// "Recusar" / "Aceitar". Aceitar vincula a conta ao cadastro do centro.
class CenterInviteCard extends ConsumerStatefulWidget {
  const CenterInviteCard({super.key, required this.invite});

  final CenterInvite invite;

  @override
  ConsumerState<CenterInviteCard> createState() => _CenterInviteCardState();
}

class _CenterInviteCardState extends ConsumerState<CenterInviteCard> {
  bool? _sending; // true = aceitar

  Future<void> _answer(bool accept) async {
    setState(() => _sending = accept);
    try {
      await ref
          .read(trainingCentersRepositoryProvider)
          .answerInvite(
            centerId: widget.invite.centerId,
            studentId: widget.invite.studentId,
            accept: accept,
          );
      refreshAthleteTrainingCenters(ref);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              accept
                  ? 'Pronto! Você agora é aluno do ${widget.invite.centerName}.'
                  : 'Convite recusado.',
            ),
          ),
        );
      if (accept) {
        context.pushNamed(
          AppRouteNames.athleteTrainingCenter,
          pathParameters: {'centerId': widget.invite.centerId},
        );
      }
    } on ClassPresenceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final i = widget.invite;
    final tone = colors.readableTone(trainingCenterColor);
    final lines = [
      for (final e in i.enrollments)
        [
          e.className,
          arenaPlanScheduleLabel([
            for (final w in e.weekdays)
              ArenaPlanSlot(
                className: e.className,
                weekday: w,
                startTime: e.startTime,
              ),
          ]),
          '${formatBRLFromCents(e.priceCents)}${e.isPack ? '' : '/mês'}',
        ].where((s) => s.isNotEmpty).join(' · '),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: trainingCenterColor.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: trainingCenterColor.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'CONVITE PENDENTE',
                style: ProfessorLinksStyle.mono(9.5, color: tone),
              ),
              const Spacer(),
              if (i.invitedAt != null)
                Text(
                  trainingPlanShortDate(i.invitedAt!).toUpperCase(),
                  style: ProfessorLinksStyle.mono(
                    9.5,
                    color: ProfessorLinksStyle.dim(colors),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TrainingOriginMark(
                origin: TrainingOrigin.center,
                name: i.centerName,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i.centerName,
                      style: ProfessorLinksStyle.display(
                        14,
                        weight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lines.isEmpty
                          ? (i.placeLabel.isEmpty
                                ? 'O centro cadastrou você pelo seu e-mail.'
                                : i.placeLabel)
                          : lines.join('\n'),
                      style: AppTypography.bodyS.copyWith(
                        fontSize: 12,
                        height: 1.35,
                        color: ProfessorLinksStyle.mute(colors),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Ao aceitar, o centro passa a ver sua conta NexaGO e você '
            'concorda com o uso dos seus dados para as aulas e cobranças '
            '(LGPD).',
            style: AppTypography.bodyS.copyWith(
              fontSize: 11,
              height: 1.4,
              color: ProfessorLinksStyle.dim(colors),
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                flex: 10,
                child: ProfessorLinksGhostButton(
                  key: Key('center-invite-decline-${i.studentId}'),
                  label: 'Recusar',
                  height: 42,
                  loading: _sending == false,
                  onPressed: _sending != null ? null : () => _answer(false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 14,
                child: ProfessorLinksPrimaryButton(
                  key: Key('center-invite-accept-${i.studentId}'),
                  label: 'Aceitar convite',
                  height: 42,
                  loading: _sending == true,
                  onPressed: _sending != null ? null : () => _answer(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
