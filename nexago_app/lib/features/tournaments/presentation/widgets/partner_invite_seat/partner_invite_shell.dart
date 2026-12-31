import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_photo.dart';
import '../registration_spot/spot_header.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'partner_invite_look.dart';

/// As medidas que o corpo e os painéis da tela dividem.
@immutable
class PartnerInviteFrame {
  const PartnerInviteFrame({
    required this.width,
    required this.inset,
    required this.boardTop,
    required this.height,
  });

  /// A coluna de leitura e a folga de cada lado dela.
  final double width;
  final double inset;

  /// Onde acaba o cabeçalho.
  final double boardTop;
  final double height;

  double get scale => width / PartnerInvitePlan.width;

  /// O menor painel em que o termo ainda se lê.
  static const double _minSheet = 420;
  static const double _minPeek = 110;

  /// Quanto do palco sobra em cima do termo; zero quando a tela é baixa.
  double get termPeek {
    final peek = math.min(
      PartnerInvitePlan.termPeek * scale,
      height - boardTop - _minSheet,
    );
    return peek < _minPeek ? 0 : peek;
  }
}

/// Uma luz do tampo no lugar da do convite, em medidas de
/// [PartnerInvitePlan.width].
@immutable
class PartnerInviteLight {
  const PartnerInviteLight({
    required this.color,
    required this.at,
    required this.radius,
  });

  final Color color;
  final Offset at;
  final double radius;
}

/// A casca do convite: o tampo até perto do pé, o cabeçalho, o corpo e as
/// ações embaixo, sempre à mão.
class PartnerInviteShell extends StatelessWidget {
  const PartnerInviteShell({
    super.key,
    required this.tone,
    required this.header,
    required this.body,
    required this.footer,
    this.overlay,
    this.light,
    this.footerGap,
  });

  final PartnerInviteTone tone;

  /// Recebe a largura livre do cabeçalho.
  final Widget Function(double width) header;
  final Widget Function(BuildContext context, PartnerInviteFrame frame) body;
  final Widget footer;

  /// O painel que cobre o pé.
  final Widget Function(BuildContext context, PartnerInviteFrame frame)?
  overlay;

  /// Sem ela, a luz é a de [tone] em volta do lugar do convite.
  final PartnerInviteLight? light;

  /// A folga entre o tampo e as ações.
  final double? footerGap;

  static const double _minTop = 24;
  static const double _shortScreen = 700;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.themeColors.canvas,
    body: MediaQuery.withClampedTextScaling(
      maxScaleFactor: PartnerSeatLook.maxTextScale,
      child: NexaReadableInset(
        maxWidth: SpotLook.columnWidth,
        builder: (context, inset) => LayoutBuilder(
          builder: (context, box) => _build(context, box, inset),
        ),
      ),
    ),
  );

  Widget _build(BuildContext context, BoxConstraints box, double inset) {
    final safe = MediaQuery.paddingOf(context);
    final top = math.max(safe.top, _minTop);
    final isShort = box.maxHeight < _shortScreen;
    final frame = PartnerInviteFrame(
      width: box.maxWidth - inset * 2,
      inset: inset,
      boardTop: top + SpotLook.minTarget + 1,
      height: box.maxHeight,
    );
    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PartnerInviteTable(
                      tone: tone,
                      frame: frame,
                      light: light,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(inset, top, inset, 0),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            SpotLook.margin,
                            0,
                            SpotLook.margin,
                            1,
                          ),
                          child: header(frame.width - SpotLook.margin * 2),
                        ),
                        Expanded(child: body(context, frame)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                inset + SpotLook.margin,
                footerGap ?? (isShort ? 18 : 30),
                inset + SpotLook.margin,
                math.max(safe.bottom + 8, isShort ? 12 : 20),
              ),
              child: footer,
            ),
          ],
        ),
        ?overlay?.call(context, frame),
      ],
    );
  }
}

/// O tampo, com a luz do momento em volta do lugar.
class PartnerInviteTable extends StatelessWidget {
  const PartnerInviteTable({
    super.key,
    required this.tone,
    required this.frame,
    this.light,
  });

  final PartnerInviteTone tone;
  final PartnerInviteFrame frame;
  final PartnerInviteLight? light;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final at =
        light?.at ??
        (tone == PartnerInviteTone.joined
            ? const Offset(195, 170)
            : PartnerInvitePlan.seat);
    final color = light?.color ?? tone.glow(palette);
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: color),
      duration: SpotLook.motion(context, PartnerInviteLook.move),
      builder: (_, glow, _) => CustomPaint(
        painter: PartnerInviteTablePainter(
          palette: palette,
          glow: glow ?? color,
          center: Offset(
            frame.inset + at.dx * frame.scale,
            frame.boardTop + at.dy * frame.scale,
          ),
          radius: (light?.radius ?? 320) * frame.scale,
        ),
      ),
    );
  }
}

/// O tampo com uma luz só, para as telas que põem as peças em cima dele.
class PartnerInviteTablePainter extends CustomPainter {
  const PartnerInviteTablePainter({
    required this.palette,
    required this.glow,
    required this.center,
    required this.radius,
  });

  final SpotPalette palette;
  final Color glow;
  final Offset center;
  final double radius;

  /// A espessura do tampo, embaixo dele.
  static const double _lip = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    RRect plate(Rect rect) => RRect.fromRectAndCorners(
      rect,
      bottomLeft: const Radius.circular(PartnerInviteLook.tableRadius),
      bottomRight: const Radius.circular(PartnerInviteLook.tableRadius),
    );
    final top = plate(rect);
    final lip = plate(rect.shift(const Offset(0, _lip)));
    canvas
      ..drawRRect(
        lip.shift(const Offset(0, 14)),
        Paint()
          ..color = palette.caseShadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      )
      ..drawRRect(
        lip.shift(const Offset(0, 1)),
        Paint()..color = palette.lipEdge,
      )
      ..drawRRect(lip, Paint()..color = palette.lip)
      ..drawRRect(
        top,
        Paint()
          ..shader = SpotPalette.down(
            PartnerInviteLook.table(palette),
            stops: PartnerInviteLook.tableStops,
          ).createShader(rect),
      )
      ..drawRRect(
        top,
        Paint()
          ..shader = RadialGradient(
            stops: const [0, 0.55, 1],
            colors: [
              glow,
              glow.withValues(alpha: glow.a / 3),
              glow.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      )
      ..save()
      ..clipRect(
        Rect.fromLTRB(
          0,
          size.height - PartnerInviteLook.tableRadius,
          size.width,
          size.height,
        ),
      )
      ..drawRRect(
        top.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = PartnerInviteLook.tableEdge(palette),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PartnerInviteTablePainter old) =>
      old.palette.isDark != palette.isDark ||
      old.glow != glow ||
      old.center != center ||
      old.radius != radius;
}

/// O convite que não dá para mostrar: um recado e, quando há, o que fazer.
class PartnerInviteMessage extends StatelessWidget {
  const PartnerInviteMessage({
    super.key,
    required this.message,
    required this.onBack,
    this.actionLabel,
    this.onAction,
    this.header = _header,
  });

  final String message;
  final VoidCallback onBack;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// O que o cabeçalho diz, no lugar do nome do torneio.
  final String header;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    return PartnerInviteShell(
      tone: PartnerInviteTone.gone,
      header: (width) => _plainHeader(width, onBack, header),
      body: (context, _) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(SpotLook.textInset),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: SpotText.sora(
              20,
              weight: FontWeight.w800,
              color: SpotPalette.of(context).text,
              spacing: -0.7,
              line: 26,
            ),
          ),
        ),
      ),
      footer: SizedBox(
        width: double.infinity,
        child: WaitingRingButton(
          label: label ?? 'Voltar',
          kind: WaitingRingButtonKind.solid,
          height: PartnerInviteLook.buttonHeight,
          radius: PartnerInviteLook.buttonRadius,
          onTap: label == null ? onBack : onAction,
        ),
      ),
    );
  }
}

/// Enquanto o convite não chega, com a saída à mão.
class PartnerInviteLoading extends StatelessWidget {
  const PartnerInviteLoading({
    super.key,
    required this.onBack,
    this.header = _header,
  });

  final VoidCallback onBack;
  final String header;

  @override
  Widget build(BuildContext context) => PartnerInviteShell(
    tone: PartnerInviteTone.gone,
    header: (width) => _plainHeader(width, onBack, header),
    body: (context, _) => Center(
      child: Semantics(
        label: 'Carregando o convite',
        child: SpotSpinner(
          size: 34,
          stroke: 4,
          color: SpotPalette.of(context).support,
        ),
      ),
    ),
    footer: const SizedBox(height: PartnerInviteLook.buttonHeight),
  );
}

const String _header = 'Convite';

SpotHeader _plainHeader(double width, VoidCallback onBack, String name) =>
    SpotHeader(
      name: name,
      details: '',
      cover: const SpotCover(url: null, sport: ''),
      width: width,
      onBack: onBack,
      backLabel: 'Sair do convite',
    );
