import 'package:flutter/material.dart';

import '../../../../friendly_match/presentation/widgets/hub_ticket/ticket_balanced_text.dart';
import '../../../domain/registration_terms_copy.dart';
import 'spot_atoms.dart';
import 'spot_glyph.dart';
import 'spot_look.dart';
import 'spot_photo.dart';
import 'spot_text.dart';

/// Voltar, o torneio e a capa dele.
class SpotHeader extends StatelessWidget {
  const SpotHeader({
    super.key,
    required this.name,
    required this.details,
    required this.cover,
    required this.width,
    required this.onBack,
    this.step,
  });

  final String name;

  /// O passo do wizard, em destaque antes de [details].
  final String? step;

  /// "16–17 Jan · Arena Areia Viva".
  final String details;
  final SpotCover cover;
  final double width;

  /// `null` com tudo travado.
  final VoidCallback? onBack;

  /// Acima disso o nome vai em corpo menor, com a etapa na linha de baixo.
  static const int _longName = 40;
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Row(
      spacing: _gap,
      children: [
        _BackButton(onTap: onBack),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              _name(palette),
              if (details.isNotEmpty || step != null)
                Text.rich(
                  TextSpan(
                    children: [
                      if (step case final step?)
                        TextSpan(
                          text: step,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: palette.badge,
                          ),
                        ),
                      if (step != null && details.isNotEmpty)
                        const TextSpan(text: ' · '),
                      TextSpan(text: details),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SpotText.support(palette),
                ),
            ],
          ),
        ),
        if (cover.hasPhoto)
          ExcludeSemantics(child: SpotCoverThumb(cover: cover)),
      ],
    );
  }

  Widget _name(SpotPalette palette) {
    final isLong = name.length > _longName;
    const side = SpotLook.minTarget + _gap;
    return _BalancedText(
      isLong ? name.replaceFirst(' · ', '\n') : name,
      maxLines: 3,
      width: width - side * (cover.hasPhoto ? 2 : 1),
      style: SpotText.sora(
        isLong ? 13.5 : 15,
        color: palette.text,
        spacing: -0.3,
        line: isLong ? 18 : 20,
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    const size = SpotLook.minTarget;
    return SpotPressable(
      key: const Key('spot-back'),
      label: 'Voltar',
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: palette.edge(
          size / 2,
          top: palette.plateEdge,
          bottom: palette.glassEdge,
        ),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.isDark
                ? palette.text.withValues(alpha: 0.08)
                : palette.glass.first,
          ),
          child: SpotIcon(
            SpotGlyph.back,
            size: 22,
            color: palette.text,
            stroke: 2.2,
          ),
        ),
      ),
    );
  }
}

/// O passo, a variante e o que está em jogo nela.
class SpotHeading extends StatelessWidget {
  const SpotHeading({super.key, required this.copy, required this.width});

  final RegistrationTermsCopy copy;
  final double width;

  static const String _step = 'CONDIÇÕES';

  /// Título que cabe numa linha só na largura do celular.
  static const int _shortTitle = 28;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final isShort = copy.title.length < _shortTitle;
    final body = copy.body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          children: [
            Text('$_step · ', style: SpotText.eyebrow(palette.quiet)),
            Text(
              copy.eyebrow,
              style: SpotText.eyebrow(
                copy.isInvite ? palette.match : palette.badge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: _BalancedText(
            copy.title,
            width: width,
            style: SpotText.sora(
              isShort ? 24 : 27,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: isShort ? -1 : -1.1,
              line: isShort ? 30 : 31,
            ),
          ),
        ),
        if (body != null) ...[
          const SizedBox(height: 6),
          _BalancedText(
            body,
            width: width,
            style: SpotText.support(palette, px: 13),
          ),
        ],
      ],
    );
  }
}

/// Texto que quebra em linhas parecidas dentro de [width], sem deixar uma
/// palavra sozinha embaixo.
class _BalancedText extends StatelessWidget {
  const _BalancedText(
    this.text, {
    required this.style,
    required this.width,
    this.maxLines,
  });

  final String text;
  final TextStyle style;
  final double width;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: TicketBalancedText.widthFor(
        context,
        text: text,
        style: style,
        available: width,
        maxLines: maxLines,
      ),
    ),
    child: Text(
      text,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: style,
    ),
  );
}
