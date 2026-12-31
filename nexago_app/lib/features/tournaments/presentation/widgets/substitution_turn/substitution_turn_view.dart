import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/substitution_turn/substitution_turn_people.dart';
import '../../../domain/substitution_turn/substitution_turn_scene.dart';
import '../partner_invite_seat/partner_invite_look.dart';
import '../partner_invite_seat/partner_invite_shell.dart';
import '../registration_spot/spot_header.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_photo.dart';
import '../registration_waiting_ring/waiting_ring_window.dart';
import 'substitution_turn_board.dart';
import 'substitution_turn_cancel_panel.dart';
import 'substitution_turn_dock.dart';
import 'substitution_turn_look.dart';
import 'substitution_turn_motion.dart';
import 'substitution_turn_rows.dart';
import 'substitution_turn_tongue.dart';

/// O que se pode fazer na tela da troca.
class SubstitutionTurnActions {
  const SubstitutionTurnActions({
    required this.onBack,
    required this.onTournament,
    required this.onProfile,
    required this.onAction,
    required this.onPay,
    required this.onAskCancel,
    required this.onKeep,
    required this.onCancel,
  });

  /// A seta: sai da tela.
  final VoidCallback onBack;
  final VoidCallback onTournament;
  final ValueChanged<SubstitutionTurnPerson> onProfile;

  /// A ação principal ou a de apoio.
  final ValueChanged<SubstitutionTurnAction> onAction;
  final VoidCallback onPay;
  final VoidCallback onAskCancel;
  final VoidCallback onKeep;
  final VoidCallback onCancel;
}

/// A troca, do convite à resposta: a dupla de agora, quem pode entrar e a peça
/// que leva um ao lugar do outro.
class SubstitutionTurnView extends StatefulWidget {
  const SubstitutionTurnView({
    super.key,
    required this.scene,
    required this.actions,
  });

  final SubstitutionTurnScene scene;
  final SubstitutionTurnActions actions;

  @override
  State<SubstitutionTurnView> createState() => _SubstitutionTurnViewState();
}

class _SubstitutionTurnViewState extends State<SubstitutionTurnView>
    with TickerProviderStateMixin {
  late final SubstitutionTurnMotion _motion = SubstitutionTurnMotion(
    vsync: this,
    isDone: widget.scene.stage.isDone,
    isEnded: widget.scene.stage.isEnded,
  );
  final _scroll = ScrollController();
  bool _canScroll = false;

  SubstitutionTurnScene get _scene => widget.scene;
  SubstitutionTurnActions get _actions => widget.actions;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.isStill = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(SubstitutionTurnView old) {
    super.didUpdateWidget(old);
    final before = old.scene;
    if (before.stage != _scene.stage) _follow(before);
    if (!before.isAsking && _scene.isAsking) _motion.release();
    if (!before.isSent && _scene.isSent) HapticFeedback.lightImpact();
  }

  /// A cena mudou com a tela aberta.
  void _follow(SubstitutionTurnScene before) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final stage = _scene.stage;
    if (before.stage.isWaiting && stage.isDone) {
      HapticFeedback.mediumImpact();
      unawaited(_motion.accept());
    } else if (before.stage.isWaiting) {
      unawaited(_motion.dismiss());
    } else {
      _motion.settle(isDone: stage.isDone, isEnded: stage.isEnded);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Dentro do quadro que mede a tela: a troca do gesto fica para o próximo.
  bool _measure(ScrollMetricsNotification notification) {
    final canScroll = notification.metrics.maxScrollExtent > 0;
    if (canScroll == _canScroll) return false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _canScroll = canScroll);
    });
    return false;
  }

  @override
  Widget build(BuildContext context) => PartnerInviteShell(
    tone: PartnerInviteTone.gone,
    light: SubstitutionTurnLook.light(SpotPalette.of(context), _scene.stage),
    footerGap: SubstitutionTurnDock.topGap(_scene),
    header: _header,
    body: (context, frame) => ExcludeSemantics(
      excluding: _scene.isAsking,
      child: LayoutBuilder(
        builder: (context, box) => ListenableBuilder(
          listenable: _motion,
          builder: (context, _) => _body(context, frame, box.maxHeight),
        ),
      ),
    ),
    footer: ExcludeSemantics(
      excluding: _scene.isAsking,
      child: SubstitutionTurnDock(
        scene: _scene,
        onAction: _actions.onAction,
        onAskCancel: _actions.onAskCancel,
      ),
    ),
    overlay: _scene.isAsking
        ? (context, frame) => Positioned.fill(
            child: SubstitutionTurnCancelPanel(
              scene: _scene,
              inset: frame.inset,
              bottom: math.max(MediaQuery.paddingOf(context).bottom + 8, 16),
              onKeep: _actions.onKeep,
              onCancel: _actions.onCancel,
            ),
          )
        : null,
  );

  Widget _header(double width) {
    final copy = _scene.copy;
    final facts = copy.facts;
    final name = facts.tournamentName;
    return SpotHeader(
      name: copy.header,
      details: copy.headerNote,
      detailsColor: _scene.stage.isWaiting
          ? SpotPalette.of(context).badge
          : null,
      cover: SpotCover(url: facts.coverUrl, sport: facts.sport ?? ''),
      width: width,
      onBack: _actions.onBack,
      backLabel: _scene.stage.isWaiting
          ? 'Voltar. O convite continua valendo'
          : 'Voltar',
      onCover: _actions.onTournament,
      coverLabel: name == null ? 'Abrir o torneio' : 'Abrir o torneio $name',
      hasSportArt: true,
      target: SubstitutionTurnLook.minTarget,
    );
  }

  /// Em tela baixa o palco encolhe um pouco antes de a tela rolar.
  static const double _minShrink = 0.9;
  static const double _rowsHeight = 126;
  static const double _rowsGap = 9;

  Widget _body(BuildContext context, PartnerInviteFrame frame, double height) {
    final isDone = _scene.stage.isDone && !_motion.isTurning;
    final extra = SubstitutionTurnStatusText.overflowFor(context);
    final boardHeight = SubstitutionTurnBoard.heightFor(
      isDone: isDone,
      extra: extra,
    );
    final shrink = isDone
        ? 1.0
        : ((height - _rowsHeight) / (boardHeight * frame.scale)).clamp(
            _minShrink,
            1.0,
          );
    final scale = frame.scale * shrink;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _measure,
      child: WaitingRingWindow(
        controller: _scroll,
        child: Column(
          children: [
            SizedBox(
              width: SubstitutionTurnPlan.width * scale,
              height: boardHeight * scale,
              child: FittedBox(
                child: SizedBox(
                  width: SubstitutionTurnPlan.width,
                  height: boardHeight,
                  child: SubstitutionTurnBoard(
                    scene: _scene,
                    motion: _motion,
                    isDone: isDone,
                    extra: extra,
                    outY:
                        SubstitutionTurnPlan.doneHeight +
                        SubstitutionTurnDoneText.leavingDrop / scale,
                    canScroll: _canScroll,
                    onProfile: _actions.onProfile,
                    onAnother: () =>
                        _actions.onAction(SubstitutionTurnAction.another),
                  ),
                ),
              ),
            ),
            if (isDone)
              SubstitutionTurnDoneText(
                scene: _scene,
                onProfile: _actions.onProfile,
              )
            else if (!_scene.stage.isDone) ...[
              const SizedBox(height: _rowsGap),
              SubstitutionTurnRows(rows: _scene.rows, onPay: _actions.onPay),
            ],
          ],
        ),
      ),
    );
  }
}
