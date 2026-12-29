import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/registration_spot/registration_spot.dart';
import '../../../domain/registration_spot/registration_spot_deadline.dart';
import '../../../domain/registration_terms_copy.dart';
import 'spot_actions.dart';
import 'spot_case.dart';
import 'spot_deadline_row.dart';
import 'spot_header.dart';
import 'spot_look.dart';
import 'spot_photo.dart';
import 'spot_slot.dart';

/// O torneio no cabeçalho.
@immutable
class SpotTournament {
  const SpotTournament({
    required this.name,
    required this.details,
    required this.cover,
  });

  final String name;
  final String details;
  final SpotCover cover;
}

/// A tela de condições: a inscrição como uma vaga com lugares. Em cima rola;
/// as saídas ficam fixas no pé.
class RegistrationSpotView extends StatefulWidget {
  const RegistrationSpotView({
    super.key,
    required this.tournament,
    required this.copy,
    required this.spot,
    required this.deadline,
    required this.main,
    required this.hold,
    required this.onBack,
    required this.onSeat,
    required this.onOtherCategories,
  });

  final SpotTournament tournament;
  final RegistrationTermsCopy copy;
  final RegistrationSpot spot;

  /// `null` quando o organizador não definiu prazo.
  final RegistrationSpotDeadline? deadline;
  final SpotAction main;
  final SpotAction? hold;
  final VoidCallback onBack;

  /// Tocar em quem já está na vaga.
  final VoidCallback onSeat;
  final VoidCallback? onOtherCategories;

  bool get isBusy => main.isBusy || (hold?.isBusy ?? false);

  @override
  State<RegistrationSpotView> createState() => _RegistrationSpotViewState();
}

class _RegistrationSpotViewState extends State<RegistrationSpotView> {
  /// O dedo está em "Guardar minha vaga".
  bool _isPeeking = false;

  void _peek(bool isPeeking) {
    if (_isPeeking == isPeeking) return;
    setState(() => _isPeeking = isPeeking);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: NexaReadableInset(
        maxWidth: SpotLook.columnWidth,
        builder: (context, inset) {
          final width = MediaQuery.sizeOf(context).width - inset * 2;
          return Stack(
            children: [
              _Halo(
                isLit: !_isPeeking,
                isCentered: widget.spot.opening == null,
              ),
              Column(
                children: [
                  Expanded(child: _content(inset, width)),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: inset + SpotLook.margin,
                    ),
                    child: _actions(context),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _content(double inset, double width) => LayoutBuilder(
    builder: (context, box) => Stack(
      children: [
        SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.min(box.maxHeight, _SpotColumn.stretchedHeight),
            ),
            child: _SpotColumn(
              view: widget,
              width: width,
              isHeld: _isPeeking && !widget.isBusy,
            ),
          ),
        ),
        const Positioned(left: 0, right: 0, bottom: 0, child: _FootFade()),
      ],
    ),
  );

  Widget _actions(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SpotActions(
        main: widget.main,
        size: widget.spot.size,
        hold: widget.hold,
        onHoldPeek: _peek,
      ),
    ),
  );
}

/// O que rola. As folgas crescem para ocupar a tela, e somem quando não
/// há espaço.
class _SpotColumn extends StatelessWidget {
  const _SpotColumn({
    required this.view,
    required this.width,
    required this.isHeld,
  });

  final RegistrationSpotView view;
  final double width;
  final bool isHeld;

  static const double _minTop = 24;

  /// Em tela mais alta que isto (tablet) as peças param de se afastar.
  static const double stretchedHeight = 760;

  /// O que sobra se divide igual entre os filhos: um vazio no meio dá a duas
  /// peças o dobro de folga.
  static const Widget _double = SizedBox.shrink();
  static const EdgeInsets _card = EdgeInsets.symmetric(
    horizontal: SpotLook.margin,
  );
  static const EdgeInsets _text = EdgeInsets.symmetric(
    horizontal: SpotLook.textInset,
  );

  @override
  Widget build(BuildContext context) {
    final deadline = view.deadline;
    final isLocked = view.isBusy;
    final top = math.max(MediaQuery.paddingOf(context).top, _minTop);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(top: top, bottom: 10),
          child: _top(isLocked: isLocked),
        ),
        Padding(padding: _card, child: _case()),
        _double,
        if (deadline != null) ...[
          Padding(
            padding: _text + const EdgeInsets.only(top: 18),
            child: SpotDeadlineRow(deadline),
          ),
          _double,
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _top({required bool isLocked}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: _card,
        child: SpotHeader(
          name: view.tournament.name,
          details: view.tournament.details,
          cover: view.tournament.cover,
          width: width - SpotLook.margin * 2,
          onBack: isLocked ? null : view.onBack,
        ),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: _text,
        child: SpotHeading(
          copy: view.copy,
          width: width - SpotLook.textInset * 2,
        ),
      ),
    ],
  );

  Widget _case() => SpotCase(
    spot: view.spot,
    slot: SpotSlotState(
      cover: view.tournament.cover,
      isBusy: view.isBusy,
      isHeld: isHeld,
      openingLabel: _openingLabel(),
      seatLabel: _seatLabel(),
      onOpening: view.isBusy ? null : view.main.onTap,
      onSeat: view.isBusy ? null : view.onSeat,
    ),
    guarantee: view.copy.guarantee,
    guardsMoney: view.copy.guardsMoney,
    isLocked: view.isBusy,
    width: width - SpotLook.margin * 2,
    onOtherCategories: view.onOtherCategories,
  );

  String _openingLabel() {
    final opening = view.spot.opening;
    if (opening == null) return '';
    return [
      '${view.copy.ctaLabel}: ${opening.title.toLowerCase()}',
      ?opening.note,
    ].join('. ');
  }

  String _seatLabel() {
    final seat = view.spot.seated;
    return [seat.name, ?seat.note].join('. ');
  }
}

/// A luz do lugar vazio, espalhada no fundo da tela.
class _Halo extends StatelessWidget {
  const _Halo({required this.isLit, required this.isCentered});

  final bool isLit;
  final bool isCentered;

  static const double _size = 580;
  static const double _centerY = 320;

  /// Quanto o lugar aceso fica à direita do meio da tela.
  static const double _wellShift = 88;
  static const double _dim = 0.25;

  @override
  Widget build(BuildContext context) {
    final halo = SpotPalette.of(context).halo;
    final center = MediaQuery.sizeOf(context).width / 2;
    return Positioned(
      left: center + (isCentered ? 0 : _wellShift) - _size / 2,
      top: _centerY - _size / 2,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: isLit ? 1 : _dim,
          duration: SpotLook.motion(context, SpotLook.light),
          child: SizedBox.square(
            dimension: _size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  stops: const [0, 0.48, 1],
                  colors: [
                    halo,
                    halo.withValues(alpha: halo.a / 3),
                    halo.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Some com o que rola antes de chegar nas saídas.
class _FootFade extends StatelessWidget {
  const _FootFade();

  static const double _height = 12;

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    return IgnorePointer(
      child: SizedBox(
        height: _height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: SpotPalette.down([canvas.withValues(alpha: 0), canvas]),
          ),
        ),
      ),
    );
  }
}
