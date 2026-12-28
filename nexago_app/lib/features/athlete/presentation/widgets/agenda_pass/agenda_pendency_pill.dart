import 'package:flutter/material.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'agenda_pendency_stack_data.dart';
import 'agenda_pendency_surface.dart';

const kAgendaPendencyPillHeight = 58.0;
const kAgendaPendencyRadius = 22.0;

/// Com fonte do sistema maior que isto a pílula, que tem altura fixa, para de
/// crescer.
const _maxTextScale = 1.3;

/// A pílula "Precisa de você": fechada, é o resumo da pilha; [open], vira o
/// cabeçalho do leque, no mesmo lugar e sem fundo.
class AgendaPendencyPill extends StatelessWidget {
  const AgendaPendencyPill({
    super.key,
    required this.data,
    required this.onTap,
    this.open = false,
  });

  final AgendaPendencyStackData data;
  final VoidCallback onTap;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final text = _PillText.of(data, open: open);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kAgendaPendencyRadius),
      side: open ? BorderSide.none : AgendaPassSurface.border(colors),
    );
    return Semantics(
      button: true,
      expanded: open,
      label: text.spoken,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: open ? Colors.transparent : AgendaPassSurface.fill(colors),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: _maxTextScale,
            child: SizedBox(
              height: kAgendaPendencyPillHeight,
              child: Padding(
                padding: const EdgeInsets.only(left: 11, right: 14),
                child: _PillRow(text: text, open: open),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O que a pílula diz em cada estado.
class _PillText {
  const _PillText({
    required this.title,
    required this.hint,
    required this.spoken,
    this.count,
    this.total = '',
  });

  factory _PillText.of(AgendaPendencyStackData data, {required bool open}) {
    final summary = data.summary;
    final action = open ? 'Recolher' : 'Abrir pendências';
    if (summary == null) {
      final review = data.review;
      final question = review == null
          ? ''
          : agendaPendencyReviewQuestion(review);
      // Aberta, a pergunta já está no cartão logo abaixo.
      final title = open ? 'Avalie a arena' : question;
      final hint = open ? 'Sua última reserva' : 'Toque para avaliar';
      return _PillText(
        title: title,
        hint: hint,
        spoken: open ? '$title. Recolher' : '$question $hint',
      );
    }
    final total = summary.totalReais > 0 ? formatBRL(summary.totalReais) : '';
    final hint = !open
        ? summary.headline
        : (summary.count == 1 ? '1 pendência' : 'Mais urgente primeiro');
    return _PillText(
      title: 'Precisa de você',
      hint: hint,
      count: summary.count,
      total: total,
      spoken: [
        'Precisa de você, ${summary.count}',
        if (total.isNotEmpty) total,
        hint,
        action,
      ].join('. '),
    );
  }

  final String title;
  final String hint;
  final String spoken;

  /// `null` quando só há a avaliação: o disco mostra a estrela.
  final int? count;
  final String total;
}

class _PillRow extends StatelessWidget {
  const _PillRow({required this.text, required this.open});

  final _PillText text;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final title = Text(
      text.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 19 / 15,
        color: colors.onSurface,
      ),
    );
    return Row(
      children: [
        _Disc(count: text.count),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // O título fixo encolhe em tela estreita; a pergunta da
              // avaliação, que leva o nome da arena, corta com reticências.
              if (text.count == null)
                title
              else
                FittedBox(fit: BoxFit.scaleDown, child: title),
              const SizedBox(height: 1),
              Text(
                text.hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.3,
                  height: 16 / 12.5,
                  color: colors.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
        if (text.total.isNotEmpty) ...[
          const SizedBox(width: 8),
          Text(
            text.total,
            maxLines: 1,
            style: AppTypography.mono(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: colors.onSurface,
            ),
          ),
        ],
        const SizedBox(width: 10),
        Icon(
          open
              ? Icons.keyboard_arrow_up_rounded
              : Icons.keyboard_arrow_down_rounded,
          size: 22,
          color: colors.onSurfaceMuted,
        ),
      ],
    );
  }
}

/// Disco amarelo com a contagem, ou a estrela quando só falta avaliar.
class _Disc extends StatelessWidget {
  const _Disc({required this.count});

  final int? count;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    return Container(
      width: 36,
      height: 36,
      padding: const EdgeInsets.all(4),
      alignment: Alignment.center,
      // Fundo cheio com preto por cima: o âmbar cru vale nos dois temas.
      decoration: const BoxDecoration(
        color: AppColors.pending,
        shape: BoxShape.circle,
      ),
      child: count == null
          ? const Icon(
              Icons.star_outline_rounded,
              size: 22,
              color: AppColors.black,
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$count',
                style: AppTypography.mono(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.black,
                ),
              ),
            ),
    );
  }
}
