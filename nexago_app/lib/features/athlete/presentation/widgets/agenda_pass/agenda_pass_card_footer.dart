import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import 'agenda_pass_palette.dart';

/// Rodapé do passe: bolinhas de quem vai (ou um ícone), a frase e o selo.
class AgendaPassFooterRow extends StatelessWidget {
  const AgendaPassFooterRow({
    super.key,
    required this.footer,
    required this.palette,
    this.noteIcon,
  });

  final AgendaPassFooter footer;
  final AgendaPassPalette palette;

  /// Só aparece quando não há bolinhas.
  final IconData? noteIcon;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: palette.ink,
      letterSpacing: -0.3,
      height: 16 / 13,
    );
    final icon = noteIcon;
    final badge = footer.badge;
    return Row(
      children: [
        if (footer.initials.isNotEmpty) ...[
          _Faces(initials: footer.initials, palette: palette),
          const SizedBox(width: 7),
        ] else if (icon != null) ...[
          Icon(icon, size: 18, color: palette.ink),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            footer.note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: 8),
          Icon(Icons.error_outline_rounded, size: 17, color: palette.ink),
          const SizedBox(width: 5),
          Text(badge, maxLines: 1, style: style),
        ],
      ],
    );
  }
}

class _Faces extends StatelessWidget {
  const _Faces({required this.initials, required this.palette});

  static const _size = 30.0;
  static const _overlap = 7.0;

  final List<String> initials;
  final AgendaPassPalette palette;

  @override
  Widget build(BuildContext context) {
    const step = _size - _overlap;
    return SizedBox(
      width: step * (initials.length - 1) + _size,
      height: _size,
      child: Stack(
        children: [
          for (final (index, text) in initials.indexed)
            Positioned(left: step * index, child: _face(text)),
        ],
      ),
    );
  }

  Widget _face(String text) {
    final isSelf = text == kAgendaPassSelfInitials;
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: isSelf ? AppColors.brand : palette.accent,
        shape: BoxShape.circle,
        // O anel na cor do papel separa as bolinhas sobrepostas.
        border: Border.all(color: palette.background, width: 2),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          style: AppTypography.soraRegular(
            fontSize: 11,
            color: isSelf ? AppColors.black : palette.onAccent,
          ),
        ),
      ),
    );
  }
}
