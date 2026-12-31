import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../partner_invite_seat/partner_invite_shell.dart'
    show PartnerInviteTablePainter;
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_header.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_photo.dart';
import 'partner_swap_look.dart';

/// O que o cabeçalho diz em todos os momentos da troca.
@immutable
class PartnerSwapHeader {
  const PartnerSwapHeader({
    required this.title,
    required this.onBack,
    this.tournament = '',
    this.category = '',
    this.cover = const SpotCover(url: null, sport: ''),
  });

  /// "Trocar na dupla".
  final String title;
  final String tournament;
  final String category;
  final SpotCover cover;

  /// `null` com tudo travado.
  final VoidCallback? onBack;
}

/// A casca da troca: o tampo com o cabeçalho e o palco, o que vem embaixo dele
/// e o pé, sempre à mão. Tudo menos o pé rola quando a tela é baixa.
class PartnerSwapShell extends StatelessWidget {
  const PartnerSwapShell({
    super.key,
    required this.tone,
    required this.header,
    required this.stage,
    this.glowAt = const Offset(195, 226),
    this.below,
    this.footer,
    this.controller,
    this.overlay,
  });

  final PartnerSwapTone tone;
  final PartnerSwapHeader header;

  /// O que fica em cima do tampo, na largura inteira da coluna.
  final Widget stage;

  /// O meio da luz, no desenho: a origem é logo abaixo do cabeçalho.
  final Offset glowAt;
  final Widget? below;
  final Widget? footer;
  final ScrollController? controller;

  /// Por cima de tudo, na tela inteira.
  final Widget? overlay;

  static const double _minTop = 24;
  static const double _headerHeight = SpotLook.minTarget + 1;
  static const double _lip = 7;
  static const double _glowRadius = 300;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.themeColors.canvas,
    body: MediaQuery.withClampedTextScaling(
      maxScaleFactor: PartnerSeatLook.maxTextScale,
      child: NexaReadableInset(
        maxWidth: SpotLook.columnWidth,
        builder: (context, inset) => Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    controller: controller,
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _table(context, inset),
                        const SizedBox(height: _lip),
                        if (below case final below?)
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: inset),
                            child: below,
                          ),
                      ],
                    ),
                  ),
                ),
                if (footer case final footer?)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      inset + SpotLook.margin,
                      8,
                      inset + SpotLook.margin,
                      math.max(MediaQuery.paddingOf(context).bottom + 8, 16),
                    ),
                    child: footer,
                  ),
              ],
            ),
            if (overlay case final overlay?) Positioned.fill(child: overlay),
          ],
        ),
      ),
    ),
  );

  Widget _table(BuildContext context, double inset) {
    final palette = SpotPalette.of(context);
    final top = math.max(MediaQuery.paddingOf(context).top, _minTop);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - inset * 2;
        final scale = width / PartnerSwapLook.planWidth;
        final glow = tone.glow(palette);
        return TweenAnimationBuilder<Offset>(
          tween: Tween(end: glowAt),
          duration: SpotLook.motion(context, PartnerSwapLook.move),
          curve: SpotLook.curve,
          builder: (_, at, child) => TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: glow),
            duration: SpotLook.motion(context, PartnerSwapLook.move),
            builder: (_, color, child) => CustomPaint(
              painter: PartnerInviteTablePainter(
                palette: palette,
                glow: color ?? glow,
                center: Offset(
                  inset + at.dx * scale,
                  top + _headerHeight + at.dy * scale,
                ),
                radius: _glowRadius * scale,
              ),
              child: child,
            ),
            child: child,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(inset, top, inset, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SpotLook.margin,
                    0,
                    SpotLook.margin,
                    1,
                  ),
                  child: _header(width - SpotLook.margin * 2),
                ),
                stage,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(double width) => SpotHeader(
    name: header.title,
    details: [
      header.tournament,
      header.category,
    ].where((line) => line.isNotEmpty).join('\n'),
    cover: header.cover,
    width: width,
    onBack: header.onBack,
    hasSportArt: true,
  );
}

/// Uma cena desenhada na largura de [PartnerSwapLook.planWidth]: ela cresce ou
/// encolhe com a tela, e a altura anda de um momento ao outro.
class PartnerSwapScene extends StatelessWidget {
  const PartnerSwapScene({
    super.key,
    required this.height,
    required this.children,
  });

  final double height;

  /// Peças de [Stack], nas medidas do desenho.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => AnimatedContainer(
      duration: SpotLook.motion(context, PartnerSwapLook.move),
      curve: SpotLook.curve,
      width: box.maxWidth,
      height: height * box.maxWidth / PartnerSwapLook.planWidth,
      child: FittedBox(
        fit: BoxFit.fitWidth,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: PartnerSwapLook.planWidth,
          height: height,
          child: Stack(clipBehavior: Clip.none, children: children),
        ),
      ),
    ),
  );
}
