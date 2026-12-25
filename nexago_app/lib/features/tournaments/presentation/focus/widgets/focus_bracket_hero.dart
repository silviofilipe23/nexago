import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../focus_palette.dart';

/// "3 vitórias do título", com um marcador por fase do mata-mata.
class FocusBracketHero extends StatelessWidget {
  const FocusBracketHero({
    super.key,
    required this.wins,
    required this.done,
    this.started = true,
  });

  /// Vitórias que faltam; nunca 0 (campeão tem passe próprio).
  final int wins;

  /// Vitórias já conquistadas no mata-mata.
  final int done;

  /// `false` enquanto o atleta não entrou na chave: nenhum marcador é o atual.
  final bool started;

  /// Acima disto os marcadores viram uma fila de bolinhas que ninguém conta. Na
  /// dupla eliminação o caminho pela repescagem passa fácil.
  static const int _maxMarkers = 5;

  @override
  Widget build(BuildContext context) {
    final fits = done + wins <= _maxMarkers;
    final title = wins == 1 ? 'vitória\ndo título' : 'vitórias\ndo título';

    return Semantics(
      header: true,
      label: [
        wins == 1 ? '1 vitória do título' : '$wins vitórias do título',
        if (done > 0) done == 1 ? '1 já conquistada' : '$done já conquistadas',
      ].join(', '),
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A caixa do dígito em mono tem folga lateral: sem isto o número
              // não alinha com a borda do passe.
              Transform.translate(
                offset: const Offset(-6, 0),
                child: Text(
                  '$wins',
                  textScaler: TextScaler.noScaling,
                  style: AppTypography.mono(
                    fontSize: 96,
                    fontWeight: FontWeight.w800,
                    height: 88 / 96,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Encolhe antes de estourar em tela estreita com fonte grande.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.2),
                    style: AppTypography.soraRegular(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      height: 30 / 26,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: AppSpacing.xs,
            children: [
              // Sem caber uma a uma, as conquistadas viram um marcador com a
              // conta: o que se ouve continua desenhado.
              if (fits)
                for (var i = 0; i < done; i++)
                  _Marker(number: i + 1, state: _MarkerState.done)
              else if (done > 0)
                _DoneCount(done),
              if (wins <= _maxMarkers)
                for (var i = 0; i < wins; i++)
                  _Marker(
                    number: done + i + 1,
                    state: i == 0 && started
                        ? _MarkerState.current
                        : _MarkerState.ahead,
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "3 ✓": as vitórias já conquistadas num marcador só.
class _DoneCount extends StatelessWidget {
  const _DoneCount(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    height: _Marker._size,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    decoration: const BoxDecoration(
      color: AppColors.win,
      borderRadius: AppRadii.pillAll,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          textScaler: TextScaler.noScaling,
          style: AppTypography.mono(fontSize: 12, color: AppColors.canvas),
        ),
        const SizedBox(width: 2),
        const Icon(Icons.check_rounded, size: 16, color: AppColors.canvas),
      ],
    ),
  );
}

enum _MarkerState { done, current, ahead }

class _Marker extends StatelessWidget {
  const _Marker({required this.number, required this.state});

  static const double _size = 28;

  final int number;
  final _MarkerState state;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _size,
      child: CustomPaint(
        painter: _MarkerPainter(state),
        child: Center(
          child: state == _MarkerState.done
              ? const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: AppColors.canvas,
                )
              : Text(
                  '$number',
                  textScaler: TextScaler.noScaling,
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: state == _MarkerState.current
                        ? AppColors.onSurface
                        : AppColors.onSurfaceMuted,
                  ),
                ),
        ),
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  const _MarkerPainter(this.state);

  final _MarkerState state;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    if (state == _MarkerState.done) {
      canvas.drawCircle(center, size.width / 2, Paint()..color = AppColors.win);
      return;
    }
    final rect = Rect.fromCircle(center: center, radius: size.width / 2 - 1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (state == _MarkerState.current) {
      canvas.drawOval(rect, paint..color = AppColors.onSurface);
      return;
    }
    const dashes = 14;
    const turn = 2 * 3.141592653589793 / dashes;
    paint.color = FocusPalette.dash;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * turn, turn * 0.6, false, paint);
    }
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.state != state;
}
