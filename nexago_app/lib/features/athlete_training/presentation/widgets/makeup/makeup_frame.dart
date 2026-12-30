import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_button.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_glyph.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'makeup_look.dart';

/// A moldura da tela: voltar e título em cima, o conteúdo no meio e as ações
/// no polegar.
class MakeupFrame extends StatelessWidget {
  const MakeupFrame({
    super.key,
    required this.onBack,
    required this.body,
    required this.footer,
    this.title = 'Escolher reposição',
  });

  final VoidCallback onBack;

  /// Ocupa a largura toda: quem rola cuida das próprias margens.
  final Widget body;
  final Widget? footer;

  /// `null` depois de marcada: o cartão já diz tudo.
  final String? title;

  /// No tablet, a mesma pilha do celular, no meio da tela.
  static const double _maxWidth = 460;
  static const double _tabletHeight = 1000;
  static const double _columnHeight = 860;

  static const double _headerGap = 9;
  static const double _footerGap = 14;
  static const double _minFoot = 12;

  /// Com fonte enorme ou tela deitada, as ações rolam a partir daqui, com o
  /// botão à vista.
  static const double _maxFoot = 0.5;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final safe = MediaQuery.paddingOf(context);
    final height = MediaQuery.sizeOf(context).height;
    final spare = height > _tabletHeight ? (height - _columnHeight) / 2 : 0.0;
    final foot = footer;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: colors.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: NexaReadableInset(
          maxWidth: _maxWidth,
          builder: (context, inset) => Padding(
            padding: EdgeInsets.fromLTRB(
              inset + safe.left,
              safe.top + spare,
              inset + safe.right,
              math.max(safe.bottom, _minFoot) + spare,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _pad(_header(colors)),
                const SizedBox(height: _headerGap),
                Expanded(child: body),
                if (foot != null) ...[
                  const SizedBox(height: _footerGap),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: height * _maxFoot),
                    child: SingleChildScrollView(
                      reverse: true,
                      // A sombra do botão passa da borda.
                      clipBehavior: ClassTicketLook.isLargeText(context)
                          ? Clip.hardEdge
                          : Clip.none,
                      child: _pad(foot),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _pad(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: MakeupLook.margin),
    child: child,
  );

  Widget _header(AppThemeColors colors) {
    final text = title;
    return Row(
      children: [
        ClassTicketIconButton(
          label: 'Voltar',
          glyph: ClassTicketGlyph.back,
          size: ClassTicketLook.minTarget,
          radius: ClassTicketLook.minTarget / 2,
          stroke: 2.2,
          onTap: onBack,
        ),
        if (text != null) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  style: ClassTicketText.sora(
                    18,
                    color: colors.onSurface,
                    spacing: -0.36,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
