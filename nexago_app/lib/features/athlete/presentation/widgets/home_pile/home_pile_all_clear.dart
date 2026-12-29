import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/home_pile/home_pile_upcoming.dart';

/// "Tudo em dia": a pilha acabou. Mostra o próximo compromisso e as linhas do
/// que o atleta já viu. O alto fica à vista mesmo com a prateleira aberta por
/// cima do resto.
class HomePileAllClear extends StatefulWidget {
  const HomePileAllClear({
    super.key,
    required this.headline,
    required this.rows,
    required this.onRowTap,
  });

  final String headline;
  final List<HomePileUpcomingRow> rows;
  final ValueChanged<HomePileUpcomingRow> onRowTap;

  @override
  State<HomePileAllClear> createState() => _HomePileAllClearState();
}

class _HomePileAllClearState extends State<HomePileAllClear>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entry.value = 1;
    } else if (_entry.value == 0) {
      _entry.forward();
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = _AllClearSize.of(box.maxHeight, rows: widget.rows.length);
      return SingleChildScrollView(
        // Só rola se o texto do aparelho for grande demais para a tela.
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.only(top: size.top),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title(context, size),
            SizedBox(height: size.gap),
            for (final (index, row) in widget.rows.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _entering(
                  start: 0.25 + 0.12 * math.min(index, 3),
                  child: _UpcomingRow(
                    row: row,
                    height: size.row,
                    onTap: () => widget.onRowTap(row),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _title(BuildContext context, _AllClearSize size) {
    final colors = context.themeColors;
    return Semantics(
      container: true,
      header: true,
      liveRegion: true,
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.xs),
          ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _entry,
              builder: (_, _) => CustomPaint(
                size: Size.square(size.mark),
                painter: _CheckMark(progress: _entry.value),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Tudo em dia',
                    maxLines: 1,
                    style: AppTypography.soraRegular(
                      fontSize: size.title,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.6,
                      height: 1.15,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.3,
                    height: 1.3,
                    color: Color.lerp(
                      colors.onSurfaceMuted,
                      colors.onSurface,
                      0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _entering({required double start, required Widget child}) {
    final progress = _entry.drive(
      CurveTween(curve: Interval(start, 1, curve: Curves.easeOutCubic)),
    );
    return FadeTransition(
      opacity: progress,
      child: SlideTransition(
        position: progress.drive(
          Tween(begin: const Offset(0, 0.18), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }
}

/// As medidas mudam com a altura: o respiro some primeiro, depois as linhas
/// encolhem.
class _AllClearSize {
  const _AllClearSize({
    required this.top,
    required this.mark,
    required this.title,
    required this.gap,
    required this.row,
  });

  factory _AllClearSize.of(double height, {required int rows}) {
    final roomy = height >= _roomyHeight;
    final (top, mark, title) = roomy ? (26.0, 76.0, 36.0) : (8.0, 56.0, 28.0);
    final left = height - top - mark - rows * AppSpacing.sm;
    final row = rows == 0
        ? _tallRow
        : ((left - AppSpacing.lg) / rows).clamp(_shortRow, _tallRow);
    return _AllClearSize(
      top: top,
      mark: mark,
      title: title,
      row: row,
      gap: (left - rows * row).clamp(AppSpacing.md, 80.0),
    );
  }

  static const _roomyHeight = 360.0;
  static const _tallRow = 84.0;
  static const _shortRow = 58.0;

  final double top;
  final double mark;
  final double title;
  final double gap;
  final double row;
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({
    required this.row,
    required this.height,
    required this.onTap,
  });

  final HomePileUpcomingRow row;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      label: '${row.title}, ${row.timeLabel}, ${row.subtitle}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.isDark ? colors.surfaceRaised : colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: colors.onSurface.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg + 2,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        row.timeLabel,
                        maxLines: 1,
                        style: AppTypography.soraRegular(
                          fontSize: 33,
                          letterSpacing: -1.9,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: _texts(colors)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(AppThemeColors colors) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        row.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 17.5,
          letterSpacing: -0.45,
          height: 1.3,
          color: colors.onSurface,
        ),
      ),
      if (row.subtitle.isNotEmpty)
        Text(
          row.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.2,
            height: 1.35,
            color: colors.onSurfaceMuted,
          ),
        ),
    ],
  );
}

/// O disco brota e o visto se desenha dentro dele.
class _CheckMark extends CustomPainter {
  const _CheckMark({required this.progress});

  final double progress;

  static const _ink = Color(0xFF04140C);

  @override
  void paint(Canvas canvas, Size size) {
    final disc = Curves.easeOutBack.transform(
      const Interval(0, 0.6).transform(progress),
    );
    final stroke = const Interval(
      0.3,
      0.9,
      curve: Curves.easeInOutCubic,
    ).transform(progress);
    final center = size.center(Offset.zero);
    canvas.drawCircle(
      center,
      size.width / 2 * disc,
      Paint()..color = AppColors.win,
    );
    if (stroke == 0) return;

    final unit = size.width / 76;
    final path = Path()
      ..moveTo(23 * unit, 39.5 * unit)
      ..lineTo(33.5 * unit, 50 * unit)
      ..lineTo(54 * unit, 28 * unit);
    final metric = path.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * stroke),
      Paint()
        ..color = _ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5 * unit
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckMark oldDelegate) =>
      oldDelegate.progress != progress;
}
