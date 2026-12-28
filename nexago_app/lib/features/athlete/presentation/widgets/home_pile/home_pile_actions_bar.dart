import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/home_pile/home_pile_actions.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_action_runner.dart';
import 'home_pile_body_style.dart';

/// Como os botões se arrumam no pé do cartão.
enum HomePileActionsLayout {
  /// O botão cheio e, embaixo, os menores.
  stacked,

  /// "Vou" e "Não vou" lado a lado, grandes, e embaixo os menores.
  tiles,

  /// Uma fileira só: o cheio e os outros redondos, só com o ícone.
  row,
}

const double _primaryHeight = 54;
const double _secondaryHeight = 44;
const double _rowHeight = 48;
const double _gap = 8;
const double _tileMin = 54;
const double _tileMax = 132;

/// Daqui para cima o ladrilho tem o ícone em cima e o texto embaixo.
const double _tallTile = 92;

/// Os botões de um cartão, na ordem em que aparecem.
@immutable
class HomePileActionSet {
  const HomePileActionSet({
    required this.primary,
    this.alternative,
    this.small = const [],
  });

  /// Com "Já vi", ele ocupa o lugar do "Depois": um só jeito de tirar o cartão
  /// da frente pelo botão. O outro continua no arrasto.
  factory HomePileActionSet.of(
    HomePileActions actions, {
    required bool canDefer,
  }) {
    final dismissal = actions.acknowledge ?? (canDefer ? actions.later : null);
    return HomePileActionSet(
      primary: actions.primary,
      alternative: actions.alternative,
      small: [...actions.secondary, ?dismissal],
    );
  }

  final HomePileAction primary;
  final HomePileAction? alternative;
  final List<HomePileAction> small;

  HomePileActionsLayout layoutFor(HomePileCard card, {required bool isTight}) {
    // No Focus o "Depois" é só um relógio ao lado: nada compete com entrar.
    if (isTight || card is HomePileFocusCard) return HomePileActionsLayout.row;
    return alternative == null
        ? HomePileActionsLayout.stacked
        : HomePileActionsLayout.tiles;
  }

  /// Altura da barra. [spare] é o que o conteúdo do cartão deixa livre: os
  /// ladrilhos ocupam.
  double heightFor(
    HomePileActionsLayout layout, {
    required bool isTight,
    double spare = 0,
  }) {
    final smallRow = small.isEmpty ? 0.0 : _gap + _secondaryHeight;
    return switch (layout) {
      HomePileActionsLayout.row => isTight ? _rowHeight : _primaryHeight + 6,
      HomePileActionsLayout.stacked => _primaryHeight + smallRow,
      HomePileActionsLayout.tiles =>
        (spare - smallRow).clamp(_tileMin, _tileMax) + smallRow,
    };
  }
}

/// Os botões do cartão. Enquanto uma ação espera o servidor, ela mostra a
/// espera e nenhuma outra responde.
class HomePileActionsBar extends ConsumerStatefulWidget {
  const HomePileActionsBar({
    super.key,
    required this.card,
    required this.actions,
    required this.layout,
    required this.ink,
  });

  final HomePileCard card;
  final HomePileActionSet actions;
  final HomePileActionsLayout layout;
  final HomePileInk ink;

  @override
  ConsumerState<HomePileActionsBar> createState() => _HomePileActionsBarState();
}

class _HomePileActionsBarState extends ConsumerState<HomePileActionsBar> {
  HomePileActionKind? _running;
  bool _isWaiting = false;

  Future<void> _run(HomePileAction action) async {
    if (_running != null) return;
    setState(() => _running = action.kind);
    try {
      await runHomePileAction(
        context,
        ref,
        widget.card,
        action.kind,
        onWaiting: () {
          if (mounted) setState(() => _isWaiting = true);
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _running = null;
          _isWaiting = false;
        });
      }
    }
  }

  _Button _button(HomePileAction action, _ButtonLook look) => _Button(
    key: ValueKey('home-pile-action-${action.kind.name}'),
    action: action,
    look: look,
    ink: widget.ink,
    isWaiting: _isWaiting && _running == action.kind,
    isDimmed: _isWaiting && _running != action.kind,
    onTap: _running == null ? () => _run(action) : null,
  );

  @override
  Widget build(BuildContext context) {
    final actions = widget.actions;
    final alternative = actions.alternative;
    if (widget.layout == HomePileActionsLayout.row) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          Expanded(child: _button(actions.primary, _ButtonLook.primary)),
          if (alternative != null)
            Expanded(child: _button(alternative, _ButtonLook.alternative)),
          for (final action in actions.small)
            AspectRatio(
              aspectRatio: 1,
              child: _button(action, _ButtonLook.icon),
            ),
        ],
      );
    }
    return Column(
      spacing: _gap,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              Expanded(child: _button(actions.primary, _ButtonLook.primary)),
              if (alternative != null)
                Expanded(child: _button(alternative, _ButtonLook.alternative)),
            ],
          ),
        ),
        if (actions.small.isNotEmpty)
          SizedBox(
            height: _secondaryHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _gap,
              children: [
                for (final action in actions.small)
                  Expanded(
                    // Quem tem mais letras ganha mais largura.
                    flex: action.label.length + 5,
                    child: _button(action, _ButtonLook.small),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

enum _ButtonLook { primary, alternative, small, icon }

class _Button extends StatelessWidget {
  const _Button({
    super.key,
    required this.action,
    required this.look,
    required this.ink,
    required this.isWaiting,
    required this.isDimmed,
    required this.onTap,
  });

  final HomePileAction action;
  final _ButtonLook look;
  final HomePileInk ink;
  final bool isWaiting;
  final bool isDimmed;
  final VoidCallback? onTap;

  bool get _isPrimary => look == _ButtonLook.primary;
  Color get _foreground => _isPrimary ? AppColors.black : ink.text;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: isWaiting ? '${action.label}, enviando' : action.label,
    excludeSemantics: true,
    onTap: onTap,
    child: AnimatedOpacity(
      opacity: isDimmed ? 0.45 : 1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 160),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTall = constraints.maxHeight >= _tallTile;
          final radius = isTall ? 24.0 : constraints.maxHeight / 2;
          return Material(
            color: _isPrimary
                ? AppColors.brand
                : ink.faint(ink.isDark ? 0.1 : 0.08),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
            ),
            child: InkWell(
              onTap: onTap,
              child: isTall ? _tall() : _flat(context, constraints.maxWidth),
            ),
          );
        },
      ),
    ),
  );

  Widget _icon(double size) => isWaiting
      ? SizedBox.square(
          dimension: size,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: _foreground,
            ),
          ),
        )
      : Icon(homePileActionIcon(action.kind), size: size, color: _foreground);

  Widget _tall() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _icon(32),
        Flexible(child: _label(26, FontWeight.w800, Alignment.bottomLeft)),
      ],
    ),
  );

  Widget _flat(BuildContext context, double width) {
    if (look == _ButtonLook.icon) return Center(child: _icon(20));
    final isBig = look != _ButtonLook.small;
    final (iconSize, gap) = isBig ? (20.0, 9.0) : (17.0, 6.0);
    final inset = math.min(14.0, width * 0.08);
    final label = Flexible(
      child: _label(
        _labelSize,
        isBig ? FontWeight.w700 : FontWeight.w600,
        Alignment.center,
      ),
    );
    // Sem largura para os dois, o texto fica e o ícone sai; esperando, fica
    // só a espera.
    final fits = _labelWidth(context) + iconSize + gap + inset * 2 <= width;
    // O relógio do "Depois" é o único ícone na fileira de baixo.
    final wantsIcon =
        isWaiting || isBig || action.kind == HomePileActionKind.later;
    final hasIcon = wantsIcon && (fits || isWaiting);
    final icon = hasIcon ? _icon(iconSize) : null;
    final isArrow =
        !isWaiting &&
        homePileActionIcon(action.kind) == Icons.arrow_forward_rounded;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: gap,
        children: [
          if (!isArrow) ?icon,
          if (fits || !isWaiting) label,
          // A seta aponta para onde o toque leva: vem depois do texto.
          if (isArrow) ?icon,
        ],
      ),
    );
  }

  double get _labelSize => look == _ButtonLook.small ? 14 : 17;

  double _labelWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: action.label,
        style: _labelStyle(_labelSize, FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  TextStyle _labelStyle(double size, FontWeight weight) =>
      homePileText(size, _foreground, weight: weight, tracking: -size * 0.027);

  Widget _label(double size, FontWeight weight, Alignment alignment) =>
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Text(
          action.label,
          maxLines: 1,
          style: _labelStyle(size, weight),
        ),
      );
}

IconData homePileActionIcon(HomePileActionKind kind) => switch (kind) {
  HomePileActionKind.openFocus => Icons.arrow_forward_rounded,
  HomePileActionKind.payBooking ||
  HomePileActionKind.payCharge => Icons.payments_rounded,
  HomePileActionKind.bookingCheckIn ||
  HomePileActionKind.trainingCheckIn => Icons.where_to_vote_rounded,
  HomePileActionKind.bookingDetails => Icons.info_outline_rounded,
  HomePileActionKind.directions => Icons.near_me_rounded,
  HomePileActionKind.inviteToBooking ||
  HomePileActionKind.findPartner => Icons.person_add_alt_1_rounded,
  HomePileActionKind.postBookingStory => Icons.auto_awesome_rounded,
  HomePileActionKind.trainingGoing ||
  HomePileActionKind.acknowledge => Icons.check_rounded,
  HomePileActionKind.trainingNotGoing ||
  HomePileActionKind.cancelRegistration ||
  HomePileActionKind.dismissNews => Icons.close_rounded,
  HomePileActionKind.openLessonPlan => Icons.menu_book_rounded,
  HomePileActionKind.openTrainings => Icons.school_outlined,
  HomePileActionKind.openCharges => Icons.receipt_long_rounded,
  HomePileActionKind.openBookingInvite ||
  HomePileActionKind.openPartnerInvite ||
  HomePileActionKind.openCenterInvite => Icons.mail_outline_rounded,
  HomePileActionKind.reviewTournament => Icons.star_rounded,
  HomePileActionKind.openInviteRegistration ||
  HomePileActionKind.continueRegistration ||
  HomePileActionKind.reserveCourt ||
  HomePileActionKind.openTournament ||
  HomePileActionKind.openNews => Icons.arrow_forward_rounded,
  HomePileActionKind.openFeedback => Icons.chat_bubble_outline_rounded,
  HomePileActionKind.browseTournaments => Icons.emoji_events_outlined,
  HomePileActionKind.later => Icons.schedule_rounded,
};
