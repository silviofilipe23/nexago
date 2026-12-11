part of 'organizer_match_live_table_start_serve.dart';

/// A quadra vista da mesa: quem fica em cada lado, quem saca e a camisa.
class _TabletCourt extends StatelessWidget {
  const _TabletCourt({required this.state});

  final _LiveTableStartServeScreenState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sun = MesaSun.isOn(context);
    final leftSide = state._left;
    final rightSide = leftSide == 'A' ? 'B' : 'A';
    final divider =
        sun ? MesaSun.ink : colors.onSurface.withValues(alpha: 0.15);
    return Container(
      key: const ValueKey('start-serve-court'),
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: sun ? MesaSun.orangeTint : colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: _tabletBorder(context, active: false),
        ),
      ),
      child: Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _TabletCourtHalf(
                  state: state,
                  side: leftSide,
                  caption: 'ESQUERDA',
                  alignEnd: false,
                ),
              ),
              CustomPaint(
                size: const Size(2, double.infinity),
                painter: _DashedLinePainter(color: divider),
              ),
              Expanded(
                child: _TabletCourtHalf(
                  state: state,
                  side: rightSide,
                  caption: 'DIREITA',
                  alignEnd: true,
                ),
              ),
            ],
          ),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: sun ? MesaSun.white : colors.surfaceRaised,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: sun
                      ? MesaSun.ink
                      : colors.onSurface.withValues(alpha: 0.15),
                ),
              ),
              child: Text(
                'REDE',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: sun ? MesaSun.ink : colors.onSurfaceMuted,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletCourtHalf extends StatelessWidget {
  const _TabletCourtHalf({
    required this.state,
    required this.side,
    required this.caption,
    required this.alignEnd,
  });

  final _LiveTableStartServeScreenState state;
  final String side;
  final String caption;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sun = MesaSun.isOn(context);
    final team = state._team(side);
    final kit = state._kit(side);
    final serving = state._serving == side;
    final muted = sun ? MesaSun.mute : colors.onSurfaceMuted;
    final cross = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final align = alignEnd ? TextAlign.right : TextAlign.left;
    final captionText = Text(
      caption,
      style: AppTypography.mono(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: muted,
        letterSpacing: 0.6,
      ),
    );
    final pill = serving
        ? Container(
            key: ValueKey('start-serve-court-serves-$side'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'SACA 1º',
              style: AppTypography.soraRegular(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
                letterSpacing: 0.6,
              ),
            ),
          )
        : const SizedBox.shrink();
    final dot = Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: kit.hex,
        shape: BoxShape.circle,
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.3)),
      ),
    );
    final name = Flexible(
      child: Text(
        team.label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: align,
        style: AppTypography.soraRegular(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
          height: 1.2,
        ),
      ),
    );
    final server = state._firstName(state._playerName(side, state._slot(side)));

    return ColoredBox(
      color:
          sun ? Colors.transparent : colors.surfaceSheet.withValues(alpha: 0.4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: cross,
          children: [
            Row(
              children: alignEnd
                  ? [pill, const Spacer(), captionText]
                  : [captionText, const Spacer(), pill],
            ),
            const Spacer(),
            Row(
              mainAxisAlignment:
                  alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
              children: alignEnd
                  ? [name, const SizedBox(width: 8), dot]
                  : [dot, const SizedBox(width: 8), name],
            ),
            const SizedBox(height: 4),
            Text(
              '1º sacador: $server',
              textAlign: align,
              style: AppTypography.soraRegular(fontSize: 13, color: muted),
            ),
            const Spacer(),
            Text(
              'Camisa ${kit.label}',
              style: AppTypography.mono(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  static const double _dash = 6;
  static const double _gap = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width;
    final x = size.width / 2;
    for (var y = 0.0; y < size.height; y += _dash + _gap) {
      canvas.drawLine(Offset(x, y), Offset(x, y + _dash), paint);
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Resumo de quem saca e o botão de começar o set. Deitado fica empilhado na
/// coluna da quadra; em pé, numa linha na base da tela.
class _TabletStartDock extends StatelessWidget {
  const _TabletStartDock({required this.state, required this.stacked});

  final _LiveTableStartServeScreenState state;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sun = MesaSun.isOn(context);
    final serving = state._serving;
    final enabled = serving != null && state.widget.enabled;
    final left = state._team(state._left).label;
    final right = state._team(state._left == 'A' ? 'B' : 'A').label;
    final String title;
    final String subtitle;
    if (serving == null) {
      title = 'Defina quem começa sacando';
      subtitle = 'Toque em "Escolher saque" em uma das duplas '
          'ou use "Sortear saque".';
    } else {
      final server = state._firstName(
        state._playerName(serving, state._slot(serving)),
      );
      title = '$server (${state._team(serving).label}) começa sacando';
      subtitle = 'Lado esquerdo: $left · Lado direito: $right';
    }
    final setNumber = state.widget.setNumber;
    final label = serving == null
        ? 'Escolha quem saca'
        : (setNumber == null ? 'Iniciar set' : 'Iniciar Set $setNumber');

    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          key: const ValueKey('start-serve-summary'),
          style: AppTypography.soraRegular(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: AppTypography.soraRegular(
            fontSize: 13,
            color: sun ? MesaSun.mute : colors.onSurfaceMuted,
          ),
        ),
      ],
    );
    final button = CustomPaint(
      // Sol: o desabilitado é tracejado, pra não parecer ativo.
      foregroundPainter: sun && !enabled ? const MesaSunDashedBorder() : null,
      child: FilledButton.icon(
        key: const ValueKey('start-serve-confirm'),
        onPressed: enabled ? () => state._confirm(serving) : null,
        icon: const Icon(Icons.play_arrow_rounded, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: AppColors.black,
          disabledBackgroundColor:
              sun ? MesaSun.surfaceStrong : colors.surfaceRaised,
          disabledForegroundColor:
              sun ? MesaSun.ink.withValues(alpha: 0.6) : colors.onSurfaceMuted,
          minimumSize: Size(stacked ? double.infinity : 0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: const StadiumBorder(),
          textStyle: AppTypography.soraRegular(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: sun ? MesaSun.white : colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: _tabletBorder(context, active: false),
        ),
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [summary, const SizedBox(height: 12), button],
            )
          : Row(
              children: [
                Expanded(child: summary),
                const SizedBox(width: 16),
                button,
              ],
            ),
    );
  }
}
