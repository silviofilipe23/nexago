import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../focus_palette.dart';

/// Uma partida do atleta como aba do baralho.
class FocusDeckItem {
  const FocusDeckItem({
    required this.matchId,
    required this.time,
    required this.title,
    required this.trailing,
    required this.tone,
  });

  final String matchId;

  /// "09:20", ou "21/12 · 09:20" quando não é hoje. `null` sem horário.
  final String? time;
  final String title;
  final String trailing;
  final FocusDeckTone tone;

  String get spoken => [?time, title, trailing, 'Ver partida'].join(', ');
}

enum FocusDeckTone { win, loss, live, neutral }

/// Separa as partidas do atleta em antes e depois do passe.
///
/// Encerrada vai para cima e o resto para baixo, seja qual for o horário: a
/// mesa inverte a ordem dos jogos, e "acima" quer dizer que já foi. A do
/// passe ([heroMatchId]) não se repete.
({List<FocusDeckItem> past, List<FocusDeckItem> ahead}) focusDeckOf(
  List<TimelineEntry> entries, {
  required String? heroMatchId,
  Set<String> canceledIds = const {},
}) {
  final past = <FocusDeckItem>[];
  final ahead = <FocusDeckItem>[];
  for (final e in entries) {
    final id = e.matchId;
    if (id == null || id == heroMatchId) continue;
    final done = e.state == TimelineState.done;
    final item = FocusDeckItem(
      matchId: id,
      time: (e.time ?? '').isEmpty ? null : e.time,
      // As listas do app separam a dupla com barra; o Focus escreve "A & B".
      title: (e.opponentName ?? e.phaseLabel).replaceAll(' / ', ' & '),
      trailing: canceledIds.contains(id)
          ? 'Cancelada'
          : done
          ? _outcomeText(e)
          : e.state == TimelineState.live
          ? 'Ao vivo'
          : [e.phaseLabel, ?e.courtLabel].join(' · '),
      tone: switch ((e.outcome, e.state)) {
        (TimelineOutcome.win, _) => FocusDeckTone.win,
        (TimelineOutcome.loss, _) => FocusDeckTone.loss,
        (_, TimelineState.live) => FocusDeckTone.live,
        _ => FocusDeckTone.neutral,
      },
    );
    (done ? past : ahead).add(item);
  }
  return (past: past, ahead: ahead);
}

/// "V 2–0" (da linha do dia) por extenso: "Vitória 2–0".
String _outcomeText(TimelineEntry e) {
  final outcome = e.outcome;
  if (outcome == null) return 'Encerrada';
  final score = (e.outcomeLabel ?? '').replaceFirst(RegExp(r'^[VD]\s*'), '');
  // W.O. e placar não lançado vêm "0–0": o número diria que não houve jogo.
  final shown = score == '0–0' ? '' : ' $score';
  return '${outcome == TimelineOutcome.win ? 'Vitória' : 'Derrota'}$shown';
}

/// O passe com as outras partidas do atleta como abas atrás dele: as que já
/// foram acima, as que faltam abaixo.
class FocusMatchDeck extends StatefulWidget {
  const FocusMatchDeck({
    super.key,
    required this.past,
    required this.ahead,
    required this.onOpen,
    required this.child,
  });

  final List<FocusDeckItem> past;
  final List<FocusDeckItem> ahead;
  final ValueChanged<String> onOpen;

  /// O passe.
  final Widget child;

  /// Acima disso as mais antigas viram uma aba só: o passe não pode sair da
  /// primeira tela porque o atleta já jogou muito.
  static const int maxPastTabs = 3;

  @override
  State<FocusMatchDeck> createState() => _FocusMatchDeckState();
}

class _FocusMatchDeckState extends State<FocusMatchDeck>
    with AutomaticKeepAliveClientMixin {
  bool _expanded = false;

  /// Aberto, sobrevive a sair da tela: a lista da seção o descartaria e o
  /// atleta voltaria para um baralho fechado.
  @override
  bool get wantKeepAlive => _expanded;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final past = widget.past;
    final folded = !_expanded && past.length > FocusMatchDeck.maxPastTabs;
    final shown = folded
        ? past.sublist(past.length - (FocusMatchDeck.maxPastTabs - 1))
        : past;
    final hidden = past.length - shown.length;
    final above = shown.length + (folded ? 1 : 0);

    final deck = Column(
      mainAxisSize: MainAxisSize.min,
      // De baixo para cima porque a ordem dos filhos é a ordem de pintura: as
      // abas de baixo saem primeiro, da mais distante para a mais próxima, e o
      // passe cobre todas. O leitor de tela segue a posição, não esta ordem.
      verticalDirection: VerticalDirection.up,
      children: [
        for (var i = widget.ahead.length - 1; i >= 0; i--)
          _DeckTab.match(
            widget.ahead[i],
            depth: i + 1,
            below: true,
            onOpen: widget.onOpen,
          ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (folded)
              _DeckTab(
                key: const Key('focus-deck-more'),
                time: null,
                title: '+ $hidden jogos antes destes',
                trailing: 'Mostrar',
                tone: FocusDeckTone.neutral,
                spoken: 'Mostrar mais $hidden jogos seus que já terminaram',
                depth: above,
                below: false,
                onTap: () {
                  setState(() => _expanded = true);
                  updateKeepAlive();
                },
              ),
            for (var i = 0; i < shown.length; i++)
              _DeckTab.match(
                shown[i],
                depth: shown.length - i,
                below: false,
                onOpen: widget.onOpen,
              ),
            widget.child,
          ],
        ),
      ],
    );

    if (MediaQuery.disableAnimationsOf(context)) return deck;
    return AnimatedSize(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      child: deck,
    );
  }
}

/// As mesmas partidas soltas do passe, numa lista: para a chamada e o ao vivo,
/// que ocupam a tela sozinhos.
class FocusMatchList extends StatelessWidget {
  const FocusMatchList({super.key, required this.items, required this.onOpen});

  final List<FocusDeckItem> items;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceSheet,
      borderRadius: AppRadii.xlAll,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: FocusPalette.divider,
              ),
            Semantics(
              button: true,
              label: item.spoken,
              excludeSemantics: true,
              onTap: () => onOpen(item.matchId),
              child: InkWell(
                key: ValueKey('focus-deck-${item.matchId}'),
                onTap: () => onOpen(item.matchId),
                child: SizedBox(
                  height: 56,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _DeckRow(
                      time: item.time,
                      title: item.title,
                      trailing: item.trailing,
                      tone: item.tone,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeckTab extends StatelessWidget {
  const _DeckTab({
    super.key,
    required this.time,
    required this.title,
    required this.trailing,
    required this.tone,
    required this.spoken,
    required this.depth,
    required this.below,
    required this.onTap,
  });

  _DeckTab.match(
    FocusDeckItem item, {
    required int depth,
    required bool below,
    required ValueChanged<String> onOpen,
  }) : this(
         key: ValueKey('focus-deck-${item.matchId}'),
         time: item.time,
         title: item.title,
         trailing: item.trailing,
         tone: item.tone,
         spoken: item.spoken,
         depth: depth,
         below: below,
         onTap: () => onOpen(item.matchId),
       );

  /// Parte da aba que fica de fora. No canvas são 40; aqui 48, o alvo mínimo.
  static const double _visible = 48;

  /// Quanto a aba entra por baixo da vizinha, para aparecer nos cantos dela.
  static const double _tuck = 32;

  /// Recuo por nível, até o terceiro: mais do que isso e a aba mais funda não
  /// teria largura para o nome.
  static const double _step = 8;
  static const int _maxDepth = 3;

  final String? time;
  final String title;
  final String trailing;
  final FocusDeckTone tone;
  final String spoken;

  /// 1 = colada no passe.
  final int depth;
  final bool below;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final level = depth.clamp(1, _maxDepth);
    // Embaixo a primeira aba já entra recuada: acima dela não há outra que
    // desenhe o degrau.
    final inset = level * _step + (below ? 4 : 0);
    const corner = Radius.circular(AppRadii.xl);
    final radius = below
        ? const BorderRadius.vertical(bottom: corner)
        : const BorderRadius.vertical(top: corner);
    final color = depth == 1 && !below
        ? FocusPalette.deckNear
        : AppColors.surfaceSheet;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: SizedBox(
        height: _visible,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: below ? -_tuck : 0,
              bottom: below ? 0 : -_tuck,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.canvas.withValues(alpha: 0.45),
                      blurRadius: 16,
                      offset: Offset(0, below ? 6 : -6),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: Semantics(
                button: true,
                label: spoken,
                excludeSemantics: true,
                onTap: onTap,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: radius,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _DeckRow(
                        time: time,
                        title: title,
                        trailing: trailing,
                        tone: tone,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeckRow extends StatelessWidget {
  const _DeckRow({
    required this.time,
    required this.title,
    required this.trailing,
    required this.tone,
  });

  final String? time;
  final String title;
  final String trailing;
  final FocusDeckTone tone;

  @override
  Widget build(BuildContext context) {
    final muted = AppTypography.mono(
      fontSize: 13,
      color: AppColors.onSurfaceMuted,
    );
    // Outro dia vem "21/12 · 09:20": em duas linhas, para o nome não perder a
    // largura.
    final parts = time?.split(' · ') ?? const <String>[];

    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          if (parts.length > 1)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final part in parts)
                  Text(
                    part,
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: muted.copyWith(fontSize: 11, height: 1.25),
                  ),
              ],
            )
          else if (parts.isNotEmpty)
            Text(
              parts.single,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: muted,
            ),
          if (parts.isNotEmpty) const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ConstrainedBox(
            // O nome fica com a sobra: em tela estreita o resultado cede antes de
            // empurrar a linha para fora.
            constraints: BoxConstraints(
              maxWidth: math.min(120, constraints.maxWidth * 0.52),
            ),
            child: Text(
              trailing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 13,
                color: switch (tone) {
                  FocusDeckTone.win => AppColors.win,
                  FocusDeckTone.loss => FocusPalette.lossText,
                  FocusDeckTone.live => FocusPalette.liveText,
                  FocusDeckTone.neutral => AppColors.onSurfaceMuted,
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
