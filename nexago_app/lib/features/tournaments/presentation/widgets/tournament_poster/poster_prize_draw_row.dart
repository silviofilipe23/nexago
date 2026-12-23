import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../prize_draw/application/prize_draw_providers.dart';
import '../../../../prize_draw/domain/prize_draw.dart';
import '../../../../prize_draw/domain/prize_draw_entry.dart';
import '../../../../prize_draw/domain/prize_draw_labels.dart';
import '../../../../prize_draw/domain/prize_draw_logic.dart';
import '../tournament_match_live_badge.dart';
import 'poster_atoms.dart';
import 'poster_link_row.dart';

/// "Sorteio às 18:00": abre a tela do sorteio. Some sem sorteio publicado.
///
/// Embaixo do título vai quem pode entrar ou, para quem já entrou, "Você está
/// na lista"; o botão diz o que o toque faz (participar, acompanhar ao vivo,
/// ver resultado).
///
/// Traz o próprio respiro de seção em cima ([AppSpacing.sectionGap]): quem
/// monta a página não sabe se há sorteio, e assim não sobra buraco.
class PosterPrizeDrawRow extends ConsumerWidget {
  const PosterPrizeDrawRow({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draw = ref.watch(prizeDrawProvider(tournamentId)).valueOrNull;
    if (draw == null || !shouldShowPrizeDrawCard(draw)) {
      return const SizedBox.shrink();
    }
    // Só depois de saber que há sorteio: sem ele, a entrada nem é lida.
    final entry = ref.watch(prizeDrawEntryProvider(tournamentId)).valueOrNull;

    final isLive = draw.status == PrizeDrawStatus.live;
    final isInList = _isInList(draw, entry);
    final title = _titleOf(draw);
    final subtitle = _subtitleOf(draw, DateTime.now());
    final note = _noteOf(draw, isInList: isInList);
    void open() => context.pushNamed(
      AppRouteNames.tournamentPrizeDraw,
      pathParameters: {'tournamentId': tournamentId},
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.sectionGap,
        AppSpacing.screenH,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: PosterPressable(
                onTap: open,
                semanticLabel: [
                  title,
                  subtitle,
                  note,
                ].where((part) => part.isNotEmpty).join('. '),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PosterOpenRowTitles(title: title, subtitle: subtitle),
                    if (note.isNotEmpty) _Note(text: note, isInList: isInList),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          PosterPillButton(
            label: _buttonLabelOf(draw, isInList: isInList),
            leading: isLive ? const _LiveDot() : null,
            primary: false,
            height: 44,
            onTap: open,
          ),
        ],
      ),
    );
  }
}

/// Linha de baixo: quem pode entrar ou, em verde, que o atleta já entrou.
class _Note extends StatelessWidget {
  const _Note({required this.text, required this.isInList});

  final String text;
  final bool isInList;

  @override
  Widget build(BuildContext context) {
    final color = isInList ? context.themeColors.win : posterSecondary(context);
    final label = Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: isInList ? FontWeight.w700 : FontWeight.w500,
        color: color,
        height: 20 / 13,
      ),
    );
    if (!isInList) return label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_rounded, size: 15, color: color),
        const SizedBox(width: 5),
        Flexible(child: label),
      ],
    );
  }
}

/// Ponto vermelho do "ao vivo", que pulsa (menos com movimento reduzido).
///
/// O botão tem o fundo no contraste do tema, e o ponto escolhe o vermelho pelo
/// tema: por isso é desenhado com o tema oposto ao da tela.
class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: context.themeColors.isDark ? AppTheme.light : AppTheme.dark,
      child: const TournamentMatchCardLiveDot(size: 8),
    );
  }
}

/// O atleta está em pelo menos um brinde que ainda está publicado.
bool _isInList(PrizeDraw draw, PrizeDrawEntry? entry) {
  if (entry == null) return false;
  return draw.publishedPrizes.any((prize) => entry.isIn(prize.id));
}

String _titleOf(PrizeDraw draw) {
  if (draw.status == PrizeDrawStatus.live) return 'Sorteio ao vivo';
  if (draw.status == PrizeDrawStatus.closed) return 'Sorteio encerrado';
  final drawAt = draw.drawAt;
  if (drawAt == null) return 'Sorteio de brindes';
  // `drawAtLabel` = "Sáb · 18:00", já no fuso do aparelho.
  return 'Sorteio às ${drawAtLabel(drawAt).split(' · ').last}';
}

/// "Hoje, com 3 brindes", "Sáb, 05/12, com 3 brindes".
String _subtitleOf(PrizeDraw draw, DateTime now) {
  if (draw.status == PrizeDrawStatus.closed) {
    return 'Veja quem levou cada brinde';
  }
  final count = draw.publishedPrizes.length;
  final drawAt = draw.drawAt?.toLocal();
  if (drawAt == null || draw.status == PrizeDrawStatus.live) {
    return prizeDrawHeadline(count);
  }
  final prizes = count == 1 ? '1 brinde' : '$count brindes';
  if (DateUtils.isSameDay(drawAt, now)) return 'Hoje, com $prizes';
  final weekday = drawAtLabel(drawAt).split(' · ').first;
  final day = '${drawAt.day}'.padLeft(2, '0');
  final month = '${drawAt.month}'.padLeft(2, '0');
  return '$weekday, $day/$month, com $prizes';
}

/// "Você está na lista", "Aberto a todos", "Só inscritos" ou, com brindes dos
/// dois tipos, "2 abertos a todos · 1 só inscritos". Vazio com o sorteio
/// encerrado: já não dá para entrar.
String _noteOf(PrizeDraw draw, {required bool isInList}) {
  if (!prizeDrawAcceptsEntries(draw)) return '';
  if (isInList) return 'Você está na lista';
  final prizes = draw.publishedPrizes;
  final kinds = {for (final prize in prizes) prize.eligibility};
  return kinds.length == 1
      ? eligibilityLabel(kinds.first)
      : prizeDrawEligibilitySummary(prizes);
}

String _buttonLabelOf(PrizeDraw draw, {required bool isInList}) =>
    switch (draw.status) {
      PrizeDrawStatus.live => 'Acompanhar',
      PrizeDrawStatus.closed => 'Ver resultado',
      _ => isInList ? 'Ver sorteio' : 'Participar',
    };
