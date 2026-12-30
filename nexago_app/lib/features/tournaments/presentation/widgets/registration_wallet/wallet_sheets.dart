import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../../squad/domain/squad_models.dart';
import '../../../../squad/domain/squad_rules.dart';
import '../../../../squad/presentation/widgets/squad_ui.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'wallet_amount_picker.dart';
import 'wallet_look.dart';

/// Abre um painel da carteira por cima da tela.
Future<T?> showWalletSheet<T>(
  BuildContext context, {
  required String label,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0x9E000000),
  barrierLabel: 'Fechar',
  elevation: 0,
  constraints: const BoxConstraints(),
  sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : null,
  builder: (context) => _SheetFrame(label: label, child: builder(context)),
);

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: PartnerSeatLook.maxTextScale,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: label,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(WalletLook.sheetRadius),
              ),
              gradient: SpotPalette.down(palette.sheet, stops: const [0, 0.7]),
            ),
            foregroundDecoration: ShapeDecoration(
              shape: _TopEdge(palette.sheetEdge),
            ),
            child: NexaReadableInset(
              maxWidth: SpotLook.columnWidth,
              builder: (_, inset) => SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  inset + 20,
                  28,
                  inset + 20,
                  bottom + 14,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O fio de luz na borda de cima, que some nos lados.
class _TopEdge extends RoundedRectangleBorder {
  const _TopEdge(this.color)
    : super(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(WalletLook.sheetRadius),
        ),
      );

  final Color color;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      canvas.drawPath(
        getOuterPath(rect.deflate(0.75), textDirection: textDirection),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(rect.left, rect.top, rect.width, 60)),
      );
}

/// O título e a explicação de um painel.
class WalletSheetHead extends StatelessWidget {
  const WalletSheetHead({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: SpotText.sora(
              22,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: -0.9,
              line: 28,
            ),
          ),
        ),
        Text(
          text,
          style: SpotText.sora(
            14.5,
            weight: FontWeight.w500,
            color: palette.link,
            spacing: -0.2,
            line: 21,
          ),
        ),
      ],
    );
  }
}

Widget _button(
  String label,
  WaitingRingButtonKind kind,
  VoidCallback? onTap, {
  required Key key,
  bool isBusy = false,
}) => WaitingRingButton(
  key: key,
  label: label,
  kind: kind,
  height: WalletLook.buttonHeight,
  radius: WalletLook.buttonRadius,
  isBusy: isBusy,
  onTap: onTap,
);

/// Pergunta antes de cancelar. Devolve `true` para cancelar.
class WalletCancelSheet extends StatelessWidget {
  const WalletCancelSheet({super.key});

  static const String title = 'Cancelar reserva?';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const WalletSheetHead(
        title: title,
        text:
            'Sua vaga será liberada e outra pessoa poderá se inscrever nesta '
            'categoria.',
      ),
      const SizedBox(height: 22),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: _button(
              'Manter a vaga',
              WaitingRingButtonKind.solid,
              () => Navigator.pop(context, false),
              key: const Key('wallet-cancel-keep'),
            ),
          ),
          Expanded(
            child: _button(
              'Cancelar reserva',
              WaitingRingButtonKind.dangerTint,
              () => Navigator.pop(context, true),
              key: const Key('wallet-cancel-confirm'),
            ),
          ),
        ],
      ),
    ],
  );
}

/// O código de embaixador no instante em que se olha.
@immutable
class WalletCodeState {
  const WalletCodeState({required this.check, required this.error});

  final SquadCodeCheck check;
  final String? error;

  bool get hasCode => check.origin == 'code' && check.code != null;
}

/// Digitar, aplicar ou tirar o código de embaixador.
class WalletCodeSheet extends StatefulWidget {
  const WalletCodeSheet({
    super.key,
    required this.controller,
    required this.read,
    required this.onApply,
    required this.onRemove,
  });

  final TextEditingController controller;
  final WalletCodeState Function() read;

  /// `true` quando o código foi aceito.
  final Future<bool> Function() onApply;
  final VoidCallback onRemove;

  @override
  State<WalletCodeSheet> createState() => _WalletCodeSheetState();
}

class _WalletCodeSheetState extends State<WalletCodeSheet> {
  bool _isChecking = false;

  static const int _maxLength = 20;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  Future<void> _apply() async {
    if (_isChecking) return;
    setState(() => _isChecking = true);
    await widget.onApply();
    if (mounted) setState(() => _isChecking = false);
  }

  String _explain(WalletCodeState state) {
    final check = state.check;
    if (check.origin == null) {
      return 'O desconto entra na hora no valor a pagar.';
    }
    if (check.discountPct <= 0) {
      return 'O desconto de indicação vale só na primeira inscrição.';
    }
    final pct = squadPercent(check.discountPct);
    if (state.hasCode) {
      final from = check.ambassadorName?.trim() ?? '';
      return '$pct de desconto aplicado no preço.'
          '${from.isEmpty ? '' : ' Convite de $from.'}';
    }
    return 'Sua indicação já dá $pct de desconto. Um código entra no lugar '
        'dela.';
  }

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final state = widget.read();
    final hasCode = state.hasCode;
    final canApply =
        !_isChecking && normalizeSquadCode(widget.controller.text).isNotEmpty;
    final error = state.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WalletSheetHead(title: 'Código de embaixador', text: _explain(state)),
        const SizedBox(height: 18),
        WalletRecess(
          fill: palette.tile,
          shade: palette.tileShade,
          light: palette.tileLight,
          radius: 22,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Center(
              child: hasCode
                  ? Text(
                      state.check.code ?? '',
                      key: const Key('squad-code-applied'),
                      style: _code(palette.text),
                    )
                  : TextField(
                      key: const Key('squad-code-field'),
                      controller: widget.controller,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      autocorrect: false,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        SquadCodeInputFormatter(maxLength: _maxLength),
                      ],
                      onSubmitted: canApply ? (_) => _apply() : null,
                      cursorColor: palette.clock,
                      style: _code(palette.text),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 16,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'CÓDIGO',
                        hintStyle: _code(palette.placeholder),
                      ),
                    ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: SpotText.sora(
                  13,
                  weight: FontWeight.w600,
                  color: palette.danger,
                  spacing: -0.2,
                  line: 18,
                ),
              ),
            ),
          ),
        const SizedBox(height: 18),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: hasCode
                  ? _button('Tirar código', WaitingRingButtonKind.quiet, () {
                      widget.onRemove();
                      setState(() {});
                    }, key: const Key('squad-code-remove'))
                  : _button(
                      'Fechar',
                      WaitingRingButtonKind.quiet,
                      () => Navigator.pop(context),
                      key: const Key('squad-code-close'),
                    ),
            ),
            Expanded(
              child: hasCode
                  ? _button(
                      'Manter',
                      WaitingRingButtonKind.solid,
                      () => Navigator.pop(context),
                      key: const Key('squad-code-keep'),
                    )
                  : _button(
                      'Aplicar',
                      WaitingRingButtonKind.solid,
                      canApply ? _apply : null,
                      key: const Key('squad-code-apply'),
                      isBusy: _isChecking,
                    ),
            ),
          ],
        ),
      ],
    );
  }

  TextStyle _code(Color color) => ClassTicketText.mono(
    24,
    color: color,
    line: 32,
  ).copyWith(fontWeight: FontWeight.w700, letterSpacing: 2);
}
