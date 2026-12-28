import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../domain/booking_result.dart';
import '../../../../domain/booking_result_record.dart';
import '../../../../domain/pelada.dart';
import '../pelada_widgets.dart';
import 'sumula_look.dart';
import 'sumula_marks.dart';
import 'sumula_pressable.dart';

/// Tudo que a súmula mostra depois de aberta. Entra por baixo da linha fechada
/// ([progress]), que continua dona da medalha, do placar e da seta.
class SumulaOpenBody extends StatefulWidget {
  const SumulaOpenBody({
    super.key,
    required this.saved,
    required this.mine,
    required this.uid,
    required this.viewerUid,
    required this.progress,
    required this.photo,
    required this.onCollapse,
    required this.onOpenDetail,
    required this.onShare,
  });

  final SavedBookingResult saved;
  final PeladaMine mine;
  final String uid;
  final String viewerUid;
  final Animation<double> progress;

  /// Asset do esporte; `null` deixa o alto da súmula na cor do cartão.
  final String? photo;
  final VoidCallback onCollapse;
  final VoidCallback onOpenDetail;
  final VoidCallback onShare;

  @override
  State<SumulaOpenBody> createState() => _SumulaOpenBodyState();
}

class _SumulaOpenBodyState extends State<SumulaOpenBody> {
  /// Jogo tocado, pelo número dele.
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final s = widget.saved;
    final games = peladaMyGames(s, widget.uid);
    final team = widget.mine.team;
    ResultTeam? rivalOf(ResultGame g) =>
        s.result.teamById(g.teamA == team.id ? g.teamB : g.teamA);
    final selected =
        games.where((g) => g.order == _selected).map((g) => g.game).firstOrNull;
    final rival = selected == null ? null : rivalOf(selected);
    String nameOf(ResultTeam? t) =>
        t == null ? 'o rival' : peladaTeamNameFor(t, widget.viewerUid);
    final self = widget.uid == widget.viewerUid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            if (widget.photo case final photo?)
              Positioned.fill(
                bottom: context.themeColors.isDark ? -_Photo.fade : 0,
                child: IgnorePointer(
                  child: FadeTransition(
                    opacity: widget.progress.drive(_clamped),
                    child: _Photo(asset: photo),
                  ),
                ),
              ),
            // O leitor de tela já ouviu tudo isto no botão da linha.
            ExcludeSemantics(
              child: IgnorePointer(
                child: _Arriving(
                  progress: widget.progress,
                  child: _Header(
                    saved: s,
                    mine: widget.mine,
                    who: self ? 'Você' : _firstName(team, widget.uid),
                    onPhoto: widget.photo != null,
                  ),
                ),
              ),
            ),
            // O alto inteiro recolhe, como a linha fechada; os primeiros pontos
            // são da própria linha, que fica por cima.
            Positioned.fill(
              top: 100,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: widget.onCollapse,
              ),
            ),
          ],
        ),
        _Arriving(
          progress: widget.progress,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!s.isConfirmed) ...[
                  _StatusNote(saved: s, uid: widget.viewerUid),
                  const SizedBox(height: 10),
                ],
                const _SectionHeader(title: 'Classificação', note: 'saldo'),
                const SizedBox(height: 4),
                for (final row in s.result.standings)
                  _StandingRow(
                    row: row,
                    name: nameOf(row.team),
                    viewerUid: widget.viewerUid,
                    mine: row.team.id == team.id,
                    rival: row.team.id == rival?.id,
                    faded: rival != null &&
                        row.team.id != rival.id &&
                        row.team.id != team.id,
                  ),
                const SizedBox(height: 10),
                _SectionHeader(
                  title: self ? 'Seus jogos' : 'Jogos',
                  note: selected == null
                      ? 'Toque num jogo'
                      : 'J$_selected contra ${nameOf(rival)}',
                  strong: selected != null,
                  live: true,
                ),
                const SizedBox(height: 4),
                _Games(
                  games: games,
                  teamId: team.id,
                  selected: _selected,
                  rivalName: (g) => nameOf(rivalOf(g)),
                  onTap: (order) => setState(
                    () => _selected = _selected == order ? null : order,
                  ),
                ),
                const SizedBox(height: 14),
                _Actions(
                  bookingId: s.bookingId,
                  onOpenDetail: widget.onOpenDetail,
                  onShare: widget.onShare,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _firstName(ResultTeam team, String uid) =>
      team.players.where((p) => p.id == uid).firstOrNull?.firstName ?? '';
}

final Animatable<double> _clamped =
    Animatable<double>.fromCallback((o) => o.clamp(0.0, 1.0));

/// O miolo aparece na segunda metade da abertura, subindo de leve.
class _Arriving extends StatelessWidget {
  const _Arriving({required this.progress, required this.child});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: progress,
        builder: (_, child) {
          final o = progress.value;
          return Opacity(
            opacity: (2 * o - 1).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - o)),
              child: child,
            ),
          );
        },
        child: child,
      );
}

/// Foto do esporte com os véus que seguram o texto: da esquerda, onde ele
/// fica, e de baixo, onde ela termina.
class _Photo extends StatelessWidget {
  const _Photo({required this.asset});

  final String asset;

  /// No escuro ela se desfaz dentro do cartão, por baixo da classificação. No
  /// claro termina com o cabeçalho, senão o véu preto sujaria o branco.
  static const double fade = 24;

  static const Color _g = SumulaLook.ground;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.max(430.0, box.maxWidth + 72);
        const above = 30.0;
        // Com a fonte grande o cabeçalho passa do fim da foto: os véus terminam
        // com ela, e dali para baixo é só o fundo.
        final height = math.min(box.maxHeight, width * 2 / 3 - above);
        return ColoredBox(
          color: _g,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: height,
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned(
                      left: -64,
                      top: -above,
                      width: width,
                      height: width * 2 / 3,
                      child: Image.asset(
                        asset,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Positioned.fill(child: _veil(_fromLeft)),
                    Positioned.fill(child: _veil(_fromBottom)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _veil(Gradient gradient) =>
      DecoratedBox(decoration: BoxDecoration(gradient: gradient));

  static final Gradient _fromLeft = LinearGradient(
    colors: [
      _g.withValues(alpha: 0.82),
      _g.withValues(alpha: 0.42),
      _g.withValues(alpha: 0.08),
    ],
    stops: const [0.20, 0.58, 0.84],
  );

  static final Gradient _fromBottom = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [_g, _g.withValues(alpha: 0.86), _g.withValues(alpha: 0)],
    stops: const [0.04, 0.38, 0.78],
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.saved,
    required this.mine,
    required this.who,
    required this.onPhoto,
  });

  final SavedBookingResult saved;
  final PeladaMine mine;
  final String who;
  final bool onPhoto;

  /// Da medalha aberta (60 × 1,4) e da faixa onde a arena começa.
  static const double _medal = SumulaMedal.size * 1.4;
  static const double _minHeight = 188;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final stacked = SumulaScale.of(context).stacked;
    final ink = onPhoto ? SumulaLook.onPhoto : colors.onSurface;
    final mid = onPhoto ? SumulaLook.onPhotoSoft : SumulaLook.mid(colors);
    final soft = onPhoto ? SumulaLook.onPhotoFaint : SumulaLook.soft(colors);

    final title = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SumulaBalancedText(
          peladaHeroTitle(mine, who: who),
          style: SumulaType.sora(
            21,
            line: 25,
            weight: FontWeight.w800,
            spacing: -0.7,
            color: ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          peladaHeroSubtitle(mine),
          style: SumulaType.sora(
            14,
            line: 20,
            weight: FontWeight.w600,
            color: onPhoto ? const Color(0xFFE3E3E8) : mid,
          ),
        ),
      ],
    );

    final small = SumulaType.sora(12.5, line: 18, color: mid);
    final when = Text.rich(
      TextSpan(
        style: small,
        children: [
          TextSpan(text: '${peladaShortDate(saved)} · '),
          TextSpan(
            text: peladaTimeRange(saved),
            style: SumulaType.mono(
              12.5,
              line: 18,
              weight: FontWeight.w600,
              spacing: -0.3,
            ),
          ),
          if (saved.courtName != null) TextSpan(text: ' · ${saved.courtName}'),
        ],
      ),
    );
    final where = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          saved.arenaName,
          style: SumulaType.sora(
            15,
            line: 20,
            weight: FontWeight.w700,
            spacing: -0.3,
            color: ink,
          ),
        ),
        const SizedBox(height: 2),
        when,
        const SizedBox(height: 2),
        Text(
          peladaFormatLine(saved, withCourt: false),
          style: SumulaType.sora(12.5, line: 18, color: soft),
        ),
      ],
    );

    final win = onPhoto ? AppColors.win : PeladaStyle.win(colors);
    final score = sumulaScoreSpan(mine, win: win, ink: ink);
    final balance = sumulaBalanceSpan(mine, soft: soft, ink: ink);

    if (stacked) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: _medal + 14),
            title,
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [Text.rich(score), Text.rich(balance)],
            ),
            const SizedBox(height: 10),
            where,
          ],
        ),
      );
    }

    // O placar chega aqui com 1,5x e o saldo com 1,14x: o texto da arena
    // quebra antes deles.
    final reserved = math.max(
      sumulaTextWidth(context, score) * 1.5,
      sumulaTextWidth(context, balance) * 1.14,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 114, right: 58),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _medal),
                child: Align(alignment: Alignment.centerLeft, child: title),
              ),
            ),
            const SizedBox(height: 15),
            Padding(
              padding: EdgeInsets.only(left: 16, right: 16 + reserved + 6),
              child: where,
            ),
          ],
        ),
      ),
    );
  }
}

/// Texto que divide as linhas por igual, em vez de deixar uma palavra sozinha
/// na última ("Você venceu a / pelada").
class SumulaBalancedText extends StatelessWidget {
  const SumulaBalancedText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: box.maxWidth);
          final lines = painter.computeLineMetrics().length;
          var fits = box.maxWidth;
          if (lines > 1) {
            var tight = painter.minIntrinsicWidth;
            while (fits - tight > 1) {
              final middle = (fits + tight) / 2;
              painter.layout(maxWidth: middle);
              if (painter.computeLineMetrics().length > lines) {
                tight = middle;
              } else {
                fits = middle;
              }
            }
          }
          painter.dispose();
          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: fits),
            child: Text(text, style: style),
          );
        },
      );
}

/// Placar que ainda não vale: o selo e a frase do detalhe, que diz de quem é a
/// vez. Confirmar, contestar e corrigir ficam em "Ver pelada".
class _StatusNote extends StatelessWidget {
  const _StatusNote({required this.saved, required this.uid});

  final SavedBookingResult saved;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      key: Key('sumula-status-${saved.bookingId}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: sumulaPendingEdge(colors)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: PeladaStatusTagView(saved: saved),
          ),
          const SizedBox(height: 4),
          Text(
            bookingResultViewerStatusLine(saved, uid),
            style: SumulaType.sora(
              13,
              line: 18,
              color: SumulaLook.mid(colors),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.note,
    this.strong = false,
    this.live = false,
  });

  final String title;
  final String note;
  final bool strong;

  /// O leitor de tela anuncia quando [note] muda.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        style: SumulaType.sora(
          14,
          line: 20,
          weight: FontWeight.w700,
          spacing: -0.2,
          color: colors.onSurface,
        ),
      ),
    );
    final status = Semantics(
      liveRegion: live,
      child: Text(
        note,
        textAlign: TextAlign.end,
        style: SumulaType.sora(
          12,
          line: 18,
          weight: live ? FontWeight.w600 : FontWeight.w500,
          color: strong ? colors.onSurface : SumulaLook.soft(colors),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24),
        child: SumulaScale.of(context).stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [heading, status],
              )
            : Row(
                children: [
                  heading,
                  const SizedBox(width: 12),
                  Expanded(child: status),
                ],
              ),
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({
    required this.row,
    required this.name,
    required this.viewerUid,
    required this.mine,
    required this.rival,
    required this.faded,
  });

  final ResultStanding row;
  final String name;
  final String viewerUid;
  final bool mine;

  /// É o adversário do jogo tocado.
  final bool rival;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final stacked = SumulaScale.of(context).stacked;
    final soft = SumulaLook.soft(colors);
    final ink = mine || rival ? colors.onSurface : SumulaLook.quiet(colors);
    final numbers = SumulaType.mono(
      15,
      line: 20,
      spacing: -0.4,
      weight: FontWeight.w800,
      color: ink,
    );
    final record = Text.rich(
      TextSpan(
        text: '${row.wins}V',
        children: [
          TextSpan(
            text: ' ${row.losses}D',
            style:
                const TextStyle(fontWeight: FontWeight.w600, wordSpacing: -3),
          ),
        ],
      ),
      style: numbers,
    );
    final balance = Text(
      peladaBalanceLabel(row.pointDiff),
      textAlign: TextAlign.end,
      style: numbers,
    );
    final title = Text(
      name,
      maxLines: stacked ? null : 1,
      overflow: stacked ? null : TextOverflow.ellipsis,
      style: SumulaType.sora(
        15,
        line: 20,
        weight: mine ? FontWeight.w800 : FontWeight.w500,
        spacing: -0.3,
        color: ink,
      ),
    );

    return Semantics(
      container: true,
      label: '${row.position}º, $name. '
          '${peladaRecordSpoken(row.wins, row.losses, row.pointDiff)}',
      excludeSemantics: true,
      child: Opacity(
        opacity: faded ? 0.5 : 1,
        child: Container(
          key: Key('sumula-standing-${row.team.id}'),
          constraints: const BoxConstraints(minHeight: 46),
          padding: EdgeInsets.fromLTRB(0, stacked ? 8 : 0, 10, stacked ? 8 : 0),
          decoration: BoxDecoration(
            color: mine ? SumulaLook.fill(colors, 0.13) : null,
            borderRadius: BorderRadius.circular(16),
          ),
          // Por cima: um contorno na `decoration` empurraria o conteúdo.
          foregroundDecoration: rival
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colors.onSurface.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                )
              : null,
          child: Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 30),
                child: Text(
                  '${row.position}',
                  textAlign: TextAlign.center,
                  style: numbers.copyWith(
                    color: row.position == 1
                        ? colors.brandText
                        : (mine ? colors.onSurface : soft),
                  ),
                ),
              ),
              SumulaFaces(
                players: row.team.players,
                size: 32,
                overlap: 8,
                bareFirst: true,
                uid: viewerUid,
                border: mine
                    ? Color.alphaBlend(
                        SumulaLook.fill(colors, 0.13),
                        SumulaLook.card(colors),
                      )
                    : SumulaLook.card(colors),
              ),
              const SizedBox(width: 10),
              if (stacked)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title,
                      Wrap(spacing: 14, children: [record, balance]),
                    ],
                  ),
                )
              else ...[
                Expanded(child: title),
                const SizedBox(width: 8),
                record,
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 44),
                  child: balance,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Um bloco por jogo. Cabem sete numa linha com alvo de 44 pontos; daí em
/// diante quebra em linhas iguais, e não rola escondido para o lado.
class _Games extends StatelessWidget {
  const _Games({
    required this.games,
    required this.teamId,
    required this.selected,
    required this.rivalName,
    required this.onTap,
  });

  final List<({int order, ResultGame game})> games;
  final int teamId;
  final int? selected;
  final String Function(ResultGame game) rivalName;
  final ValueChanged<int> onTap;

  static const double _gap = 4;
  static const double _minTarget = 44;

  @override
  Widget build(BuildContext context) {
    final scale = SumulaScale.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final fit = ((box.maxWidth + _gap) / scale.grow(_minTarget)).floor();
        final rows = (games.length / math.max(1, fit)).ceil();
        final perRow = rows == 0 ? 1 : (games.length / rows).ceil();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var r = 0; r < rows; r++) ...[
              if (r > 0) const SizedBox(height: _gap),
              Row(
                children: [
                  for (var c = 0; c < perRow; c++) ...[
                    if (c > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: r * perRow + c < games.length
                          ? _cell(games[r * perRow + c])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _cell(({int order, ResultGame game}) entry) => _GameCell(
        key: Key('sumula-game-${entry.order}'),
        order: entry.order,
        mine: entry.game.scoreOf(teamId),
        theirs: entry.game.scoreOf(
          entry.game.teamA == teamId ? entry.game.teamB : entry.game.teamA,
        ),
        won: entry.game.winner == teamId,
        rivalName: rivalName(entry.game),
        selected: entry.order == selected,
        onTap: () => onTap(entry.order),
      );
}

class _GameCell extends StatelessWidget {
  const _GameCell({
    super.key,
    required this.order,
    required this.mine,
    required this.theirs,
    required this.won,
    required this.rivalName,
    required this.selected,
    required this.onTap,
  });

  final int order;
  final int mine;
  final int theirs;
  final bool won;
  final String rivalName;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = colors.onSurface;
    final soft = SumulaLook.soft(colors);
    final faint = colors.isDark ? soft : SumulaLook.mid(colors);
    return SumulaPressable(
      label: 'Jogo $order, ${won ? 'vitória' : 'derrota'} por $mine a $theirs '
          'contra $rivalName',
      selected: selected,
      radius: 14,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 96),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color:
              won ? SumulaLook.winFill(colors) : SumulaLook.fill(colors, 0.055),
          borderRadius: BorderRadius.circular(14),
        ),
        foregroundDecoration: selected
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: ink.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              )
            : null,
        child: Column(
          children: [
            Text(
              'J$order',
              maxLines: 1,
              style: SumulaType.mono(
                11,
                line: 14,
                weight: FontWeight.w600,
                color: faint,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              '$mine',
              maxLines: 1,
              style: SumulaType.mono(
                20,
                line: 23,
                spacing: -0.8,
                weight: FontWeight.w800,
                color: won ? ink : faint,
              ),
            ),
            Text(
              '$theirs',
              maxLines: 1,
              style: SumulaType.mono(
                15,
                line: 18,
                spacing: -0.5,
                weight: won ? FontWeight.w600 : FontWeight.w800,
                color: won ? faint : ink,
              ),
            ),
            const SizedBox(height: 5),
            _Mark(won: won),
          ],
        ),
      ),
    );
  }
}

/// `V` cheio, `D` vazado: a cor não é a única diferença.
class _Mark extends StatelessWidget {
  const _Mark({required this.won});

  final bool won;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox.square(
      dimension: 20,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: won ? PeladaStyle.win(colors) : null,
          border: won
              ? null
              : Border.all(
                  color: colors.isDark
                      ? const Color(0xFF8A8A94)
                      : colors.onSurfaceMuted,
                  width: 1.5,
                ),
        ),
        child: MediaQuery.withNoTextScaling(
          child: Center(
            child: Text(
              won ? 'V' : 'D',
              style: SumulaType.mono(
                11,
                line: 13,
                weight: FontWeight.w800,
                color: won
                    ? (colors.isDark
                        ? const Color(0xFF04170C)
                        : AppColors.white)
                    : colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Ver pelada" e "Compartilhar resultado", lado a lado quando cabem.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.bookingId,
    required this.onOpenDetail,
    required this.onShare,
  });

  final String bookingId;
  final VoidCallback onOpenDetail;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    TextStyle style(FontWeight weight, Color color) => SumulaType.sora(
          14,
          line: 20,
          weight: weight,
          spacing: -0.3,
          color: color,
        );
    final openStyle = style(FontWeight.w800, SumulaLook.onBrand);
    final shareStyle = style(FontWeight.w700, colors.onSurface);

    Widget pill(Color color, EdgeInsets padding, Widget child) => Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: padding,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(26),
          ),
          child: child,
        );

    final open = SumulaPressable(
      key: Key('sumula-open-$bookingId'),
      label: 'Ver pelada',
      radius: 26,
      onTap: onOpenDetail,
      child: pill(
        AppColors.brand,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        Text('Ver pelada', textAlign: TextAlign.center, style: openStyle),
      ),
    );
    final share = SumulaPressable(
      key: Key('sumula-share-$bookingId'),
      label: 'Compartilhar resultado',
      radius: 26,
      onTap: onShare,
      child: pill(
        SumulaLook.fill(colors, 0.12),
        const EdgeInsets.fromLTRB(13, 8, 16, 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.ios_share_rounded, size: 20, color: colors.onSurface),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                'Compartilhar resultado',
                style: shareStyle,
              ),
            ),
          ],
        ),
      ),
    );

    double widthOf(String text, TextStyle style) =>
        sumulaTextWidth(context, TextSpan(text: text, style: style));
    final needed = widthOf('Ver pelada', openStyle) +
        24 +
        8 +
        widthOf('Compartilhar resultado', shareStyle) +
        56;
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= needed
          ? Row(
              children: [
                Expanded(child: open),
                const SizedBox(width: 8),
                share,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [open, const SizedBox(height: 8), share],
            ),
    );
  }
}
