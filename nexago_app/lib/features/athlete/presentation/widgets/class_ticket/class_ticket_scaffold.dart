import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/agenda/class_ticket_models.dart';
import 'class_ticket_button.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';
import 'class_ticket_metrics.dart';
import 'class_ticket_view.dart';

/// A tela do Ingresso: voltar, o bilhete no centro e as ações no polegar, sem
/// rolar. Quando nem apertado cabe (fonte grande em tela baixa), rola.
class ClassTicketScaffold extends StatelessWidget {
  const ClassTicketScaffold({
    super.key,
    required this.tone,
    required this.hasBack,
    required this.onClose,
    required this.ticket,
    required this.footer,
  });

  final ClassTicketTone tone;
  final bool hasBack;
  final VoidCallback onClose;
  final Widget Function(ClassTicketMetrics metrics) ticket;

  /// `null` = sem ações: o bilhete fica no meio da tela.
  final Widget Function({required bool isCompact})? footer;

  /// No tablet, um bilhete de verdade, e não um pôster.
  static const double _maxWidth = 460;
  static const double _tabletHeight = 1000;
  static const double _columnHeight = 860;

  static const double _headerGap = 9;
  static const double _compactHeaderGap = 4;
  static const double _minFoot = 12;

  /// Folga de cima e de baixo do bilhete sem ações, na tela comum.
  static const double _aloneTop = 28;
  static const double _aloneFoot = 97;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: Stack(
        children: [
          NexaReadableInset(
            maxWidth: _maxWidth,
            builder: (context, inset) {
              final height = MediaQuery.sizeOf(context).height;
              final metrics = ClassTicketMetrics(
                screenHeight: height,
                hasBack: hasBack,
              );
              final spare = height > _tabletHeight
                  ? (height - _columnHeight) / 2
                  : 0.0;
              return Stack(
                children: [
                  Positioned.fill(
                    top: spare,
                    child: ClassTicketHalo(tone: tone),
                  ),
                  CustomScrollView(
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            ClassTicketLook.margin + inset,
                            safe.top + spare,
                            ClassTicketLook.margin + inset,
                            math.max(safe.bottom, _minFoot) + spare,
                          ),
                          child: _column(metrics),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _column(ClassTicketMetrics metrics) {
    final below = footer?.call(isCompact: metrics.isCompact);
    final isAlone = below == null && !metrics.isCompact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ClassTicketIconButton(
            label: 'Voltar',
            glyph: ClassTicketGlyph.back,
            size: ClassTicketLook.minTarget,
            radius: ClassTicketLook.minTarget / 2,
            stroke: 2.2,
            onTap: onClose,
          ),
        ),
        SizedBox(
          height: switch (metrics) {
            _ when isAlone => _aloneTop,
            ClassTicketMetrics(isCompact: true) => _compactHeaderGap,
            _ => _headerGap,
          },
        ),
        Expanded(child: ticket(metrics)),
        if (below != null)
          below
        else if (isAlone)
          const SizedBox(height: _aloneFoot),
      ],
    );
  }
}
