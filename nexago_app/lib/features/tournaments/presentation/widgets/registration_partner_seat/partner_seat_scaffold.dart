import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../registration_spot/registration_spot_view.dart';
import '../registration_spot/spot_halo.dart';
import '../registration_spot/spot_header.dart';
import '../registration_spot/spot_look.dart';
import 'partner_seat_look.dart';

/// A casca do passo: a luz da vaga no fundo, o torneio em cima, o conteúdo e,
/// no pé, a busca ou a ação.
class PartnerSeatScaffold extends StatelessWidget {
  const PartnerSeatScaffold({
    super.key,
    required this.tournament,
    required this.step,
    required this.onBack,
    required this.body,
    this.footer,
    this.isLit = true,
    this.isAmber = false,
    this.isSearching = false,
    this.exit = SpotHeaderExit.back,
    this.halo,
  });

  final SpotTournament tournament;
  final String step;

  /// `null` com tudo travado.
  final VoidCallback? onBack;

  /// Recebe a largura da coluna.
  final Widget Function(BuildContext context, double width) body;
  final Widget? footer;
  final bool isLit;

  /// A luz fica âmbar com o convite a caminho.
  final bool isAmber;

  /// Com o teclado aberto: em tela baixa o cabeçalho sai para sobrar lista.
  final bool isSearching;
  final SpotHeaderExit exit;

  /// A luz do fundo, no lugar da que [isLit] e [isAmber] dão.
  final Widget? halo;

  static const double _minTop = 24;
  static const double _shortStage = 400;
  static const double _headerGap = 13;
  static const double _footerGap = 8;
  static const double _amberHalo = 0.20;

  @override
  Widget build(BuildContext context) {
    // Lida fora do `Scaffold`, que não repassa o teclado ao corpo.
    final media = MediaQuery.of(context);
    final free =
        media.size.height - media.viewInsets.bottom - media.padding.top;
    return _build(context, isShort: isSearching && free < _shortStage);
  }

  Widget _build(BuildContext context, {required bool isShort}) => Scaffold(
    backgroundColor: context.themeColors.canvas,
    body: NexaReadableInset(
      maxWidth: SpotLook.columnWidth,
      builder: (context, inset) {
        final media = MediaQuery.of(context);
        final width = media.size.width - inset * 2;
        final foot = footer;
        return Stack(
          children: [
            halo ??
                SpotHalo(
                  isLit: isLit,
                  color: isAmber
                      ? PartnerSeatLook.amber.withValues(alpha: _amberHalo)
                      : null,
                ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                inset,
                math.max(media.padding.top, _minTop),
                inset,
                0,
              ),
              child: Column(
                children: [
                  if (!isShort)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        SpotLook.margin,
                        0,
                        SpotLook.margin,
                        _headerGap,
                      ),
                      child: SpotHeader(
                        name: tournament.name,
                        step: step,
                        details: tournament.details,
                        cover: tournament.cover,
                        width: width - SpotLook.margin * 2,
                        onBack: onBack,
                        exit: exit,
                      ),
                    ),
                  Expanded(child: body(context, width)),
                  if (foot != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        SpotLook.margin,
                        _footerGap,
                        SpotLook.margin,
                        math.max(media.padding.bottom + 4, 12),
                      ),
                      child: foot,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
