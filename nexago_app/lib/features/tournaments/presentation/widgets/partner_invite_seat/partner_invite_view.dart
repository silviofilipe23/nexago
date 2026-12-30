import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/partner_invite_seat/partner_invite_copy.dart';
import '../../../domain/partner_invite_seat/partner_invite_scene.dart';
import '../registration_spot/spot_header.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_photo.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'partner_invite_board.dart';
import 'partner_invite_look.dart';
import 'partner_invite_refuse_panel.dart';
import 'partner_invite_shell.dart';
import 'partner_invite_term_panel.dart';

/// O que se pode fazer na tela do convite.
class PartnerInviteActions {
  const PartnerInviteActions({
    required this.onBack,
    required this.onInviter,
    required this.onTournament,
    required this.onAccept,
    required this.onProfile,
    required this.onAskRefuse,
    required this.onRefuse,
    required this.onToggleTerm,
    required this.onConfirmTerm,
    required this.onEnding,
  });

  /// A seta: fecha o painel aberto ou sai da tela.
  final VoidCallback onBack;
  final VoidCallback onInviter;
  final VoidCallback onTournament;
  final VoidCallback onAccept;
  final VoidCallback onProfile;
  final VoidCallback onAskRefuse;
  final VoidCallback onRefuse;
  final VoidCallback onToggleTerm;
  final VoidCallback onConfirmTerm;
  final VoidCallback onEnding;
}

/// O convite recebido: quem chamou, o lugar vazio e o disco de quem responde.
class PartnerInviteView extends StatefulWidget {
  const PartnerInviteView({
    super.key,
    required this.scene,
    required this.actions,
  });

  final PartnerInviteScene scene;
  final PartnerInviteActions actions;

  @override
  State<PartnerInviteView> createState() => _PartnerInviteViewState();
}

class _PartnerInviteViewState extends State<PartnerInviteView> {
  final _scroll = ScrollController();
  bool _isInside = false;

  PartnerInviteScene get _scene => widget.scene;
  PartnerInviteActions get _actions => widget.actions;

  /// Tudo parado enquanto a resposta vai ao servidor.
  bool get _isLocked =>
      _scene.isBusy || _scene.stage == PartnerInviteStage.joining;

  bool get _hasPanel =>
      _scene.stage == PartnerInviteStage.term ||
      _scene.stage == PartnerInviteStage.refusing;

  @override
  void didUpdateWidget(PartnerInviteView old) {
    super.didUpdateWidget(old);
    if (old.scene.stage == _scene.stage) return;
    _isInside = false;
    // O palco volta ao topo: rolado, ele sumiria atrás do painel.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_scene.isInvite && _scene.error != null) _showError();
  }

  /// Em tela baixa o erro nasce abaixo da dobra.
  void _showError() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PartnerInviteShell(
    tone: PartnerInviteTone.of(_scene, isInside: _isInside && _scene.isInvite),
    header: _header,
    body: (context, frame) => IgnorePointer(
      ignoring: _hasPanel || _isLocked,
      child: ExcludeSemantics(
        excluding: _hasPanel,
        child: PartnerInviteBoard(
          scene: _scene,
          frame: frame,
          scroll: _scroll,
          onAccept: _scene.isBlocked ? _actions.onProfile : _actions.onAccept,
          onInviter: _actions.onInviter,
          onTournament: _actions.onTournament,
          onInside: (isInside) => setState(() => _isInside = isInside),
        ),
      ),
    ),
    footer: _footer(),
    overlay: _hasPanel ? _panel : null,
  );

  Widget _header(double width) {
    final copy = _scene.copy;
    final tournament = copy.tournamentName;
    final when = [
      copy.dateLabel,
      copy.place,
    ].where((part) => part.isNotEmpty).join(' · ');
    final (name, details, color) = switch (_scene.stage) {
      PartnerInviteStage.joined when tournament != null => (
        tournament,
        when,
        null,
      ),
      PartnerInviteStage.joined => (copy.header, '', null),
      PartnerInviteStage.gone => (copy.header, _gone.header, null),
      _ => (
        copy.header,
        'Vence em ${_scene.time.label}',
        SpotPalette.of(context).pending,
      ),
    };
    return SpotHeader(
      name: name,
      details: details,
      detailsColor: color,
      cover: SpotCover(url: _scene.coverUrl, sport: _scene.sport),
      width: width,
      onBack: _isLocked ? null : _actions.onBack,
      backLabel: _backLabel,
      onCover: _isLocked ? null : _actions.onTournament,
      coverLabel: tournament == null
          ? 'Abrir o torneio'
          : 'Abrir o torneio $tournament',
      hasSportArt: true,
    );
  }

  String get _backLabel => switch (_scene.stage) {
    PartnerInviteStage.term ||
    PartnerInviteStage.refusing => 'Voltar para o convite',
    PartnerInviteStage.joined || PartnerInviteStage.gone => 'Sair do convite',
    _ => 'Voltar. O convite continua valendo',
  };

  PartnerInviteGoneCopy get _gone =>
      _scene.copy.gone(_scene.goneReason ?? PartnerInviteGone.unavailable);

  Widget _panel(BuildContext context, PartnerInviteFrame frame) {
    final bottom = math.max(MediaQuery.paddingOf(context).bottom + 6, 16.0);
    if (_scene.stage == PartnerInviteStage.refusing) {
      return Positioned(
        left: frame.inset,
        right: frame.inset,
        bottom: 0,
        child: PartnerInviteRefusePanel(
          scene: _scene,
          bottom: bottom,
          onKeep: _actions.onBack,
          onRefuse: _actions.onRefuse,
        ),
      );
    }
    return Positioned(
      left: frame.inset,
      right: frame.inset,
      top: frame.boardTop + math.max(frame.termPeek, 8),
      bottom: 0,
      child: PartnerInviteTermPanel(
        scene: _scene,
        bottom: bottom,
        onToggle: _actions.onToggleTerm,
        onBack: _actions.onBack,
        onConfirm: _actions.onConfirmTerm,
      ),
    );
  }

  /// O pé guarda o lugar dele mesmo coberto: o tampo não muda de tamanho.
  Widget _footer() {
    final isShown = !_hasPanel && _scene.stage != PartnerInviteStage.joining;
    return IgnorePointer(
      ignoring: !isShown,
      child: ExcludeSemantics(
        excluding: !isShown,
        child: AnimatedOpacity(
          opacity: isShown ? 1 : 0,
          duration: SpotLook.motion(context, PartnerInviteLook.appear),
          child: Row(
            spacing: 10,
            children: [
              if (!_scene.isJoined && !_scene.isGone)
                SizedBox(
                  width: 104,
                  child: _button(
                    const Key('partner-invite-ask-refuse'),
                    'Recusar',
                    WaitingRingButtonKind.quiet,
                    _actions.onAskRefuse,
                  ),
                ),
              Expanded(child: _primary()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _primary() {
    final ending = _scene.ending;
    final isQuietEnd =
        _scene.isGone || (ending != null && ending.due?.time == null);
    return _button(
      const Key('partner-invite-primary'),
      _scene.actionLabel,
      isQuietEnd ? WaitingRingButtonKind.solid : WaitingRingButtonKind.accent,
      switch (_scene.stage) {
        PartnerInviteStage.joined => _actions.onEnding,
        PartnerInviteStage.gone => _actions.onTournament,
        _ when _scene.isBlocked => _actions.onProfile,
        _ => _actions.onAccept,
      },
      isBusy: _scene.isBusy,
    );
  }

  Widget _button(
    Key key,
    String label,
    WaitingRingButtonKind kind,
    VoidCallback onTap, {
    bool isBusy = false,
  }) => WaitingRingButton(
    key: key,
    label: label,
    kind: kind,
    height: PartnerInviteLook.buttonHeight,
    radius: PartnerInviteLook.buttonRadius,
    textSize: kind == WaitingRingButtonKind.quiet ? 15 : 16.5,
    isBusy: isBusy,
    onTap: _isLocked ? null : onTap,
  );
}
