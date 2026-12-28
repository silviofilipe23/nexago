import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_trial_sheet.dart';
import '../imersiva/class_look.dart';
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import 'trial_day_cell.dart';
import 'trial_sheet_look.dart';

/// Régua da janela: uma semana por página, de arrasto ou pelas setas, com o
/// nome da semana e a legenda em cima.
class TrialWeekRail extends StatefulWidget {
  const TrialWeekRail({
    super.key,
    required this.weeks,
    required this.day,
    required this.tone,
    required this.locked,
    required this.onPick,
  });

  final List<TrialWeek> weeks;

  /// Dia aberto.
  final String? day;
  final ClassOriginTone tone;

  /// Salvando: nada na régua responde.
  final bool locked;
  final ValueChanged<String> onPick;

  static const double _gap = 6;

  /// Altura com a fonte do sistema, para a folha saber o que sobra.
  static double heightOf(BuildContext context) {
    final scaler = TrialSheetLook.fixedScaler(context);
    return _headHeight(scaler) + _gap + TrialDayCell.heightOf(scaler);
  }

  static double _headHeight(TextScaler scaler) =>
      math.max(PalcoLook.minTarget, scaler.scale(1) * _Head.textHeight);

  @override
  State<TrialWeekRail> createState() => _TrialWeekRailState();
}

class _TrialWeekRailState extends State<TrialWeekRail> {
  late int _page = trialWeekIndexOf(widget.weeks, widget.day);
  late final PageController _pages = PageController(initialPage: _page);

  @override
  void didUpdateWidget(TrialWeekRail old) {
    super.didUpdateWidget(old);
    if (old.day == widget.day && old.weeks.length == widget.weeks.length) {
      return;
    }
    // Depois de uma falha a sugestão pode estar noutra semana.
    final page = trialWeekIndexOf(widget.weeks, widget.day);
    if (page != _page) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(page));
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (!mounted || !_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: PalcoLook.slide,
        curve: TrialSheetLook.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final weeks = widget.weeks;
    if (weeks.isEmpty) return const SizedBox.shrink();
    final page = math.min(_page, weeks.length - 1);
    final scaler = TrialSheetLook.fixedScaler(context);
    return AbsorbPointer(
      absorbing: widget.locked,
      child: AnimatedOpacity(
        opacity: widget.locked ? TrialSheetLook.lockedOpacity : 1,
        duration: PalcoLook.motion(context, PalcoLook.fade),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: TrialWeekRail._headHeight(scaler),
                child: _Head(
                  week: weeks[page],
                  tone: widget.tone,
                  onBack: page == 0 ? null : () => _goTo(page - 1),
                  onNext:
                      page == weeks.length - 1 ? null : () => _goTo(page + 1),
                ),
              ),
              const SizedBox(height: TrialWeekRail._gap),
              SizedBox(
                height: TrialDayCell.heightOf(scaler),
                child: ClipRect(
                  clipper: const _SidesOnly(),
                  child: PageView.builder(
                    controller: _pages,
                    clipBehavior: Clip.none,
                    itemCount: weeks.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => _Week(
                      week: weeks[i],
                      day: widget.day,
                      tone: widget.tone,
                      onPick: widget.onPick,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Corta a semana vizinha nos lados e deixa a sombra do dia aberto descer.
class _SidesOnly extends CustomClipper<Rect> {
  const _SidesOnly();

  static const double _shadow = 24;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -_shadow, size.width, size.height + _shadow);

  @override
  bool shouldReclip(_SidesOnly oldClipper) => false;
}

/// "Esta semana", a legenda e as setas.
class _Head extends StatelessWidget {
  const _Head({
    required this.week,
    required this.tone,
    required this.onBack,
    required this.onNext,
  });

  final TrialWeek week;
  final ClassOriginTone tone;
  final VoidCallback? onBack;
  final VoidCallback? onNext;

  static const double textHeight = 38;

  /// O círculo da seta acompanha a borda dos cartões; o alvo passa dela.
  static const double _right = TrialSheetLook.gutter - 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.only(
        left: TrialSheetLook.textInset,
        right: _right,
      ),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      week.title,
                      style: SumulaType.sora(
                        14.5,
                        line: 20,
                        weight: FontWeight.w700,
                        spacing: -0.35,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  _legend(colors),
                ],
              ),
            ),
          ),
          _Arrow(
            key: const Key('class-trial-week-back'),
            glyph: PalcoGlyph.back,
            label: 'Semana anterior',
            onTap: onBack,
          ),
          _Arrow(
            key: const Key('class-trial-week-next'),
            glyph: PalcoGlyph.chevron,
            label: 'Próxima semana',
            onTap: onNext,
          ),
        ],
      ),
    );
  }

  Widget _legend(AppThemeColors colors) {
    final style = SumulaType.sora(
      12,
      line: 18,
      spacing: -0.1,
      color: PalcoLook.quiet(colors),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (week.hasAthleteLevel) ...[
          TrialLevelDot(tone.base),
          const SizedBox(width: 6),
          Text('Seu nível', style: style),
          const SizedBox(width: 14),
        ],
        const TrialNoClassMark(),
        const SizedBox(width: 6),
        Text('Sem aula com vaga', style: style),
      ],
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  final PalcoGlyph glyph;
  final String label;

  /// `null` na ponta da janela.
  final VoidCallback? onTap;

  static const double _size = 36;
  static const double _offOpacity = 0.35;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final face = SizedBox.square(
      dimension: PalcoLook.minTarget,
      child: Center(
        child: CustomPaint(
          foregroundPainter:
              PalcoLook.edge(colors, radius: _size / 2, top: 0.14, bottom: 0),
          child: Container(
            width: _size,
            height: _size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: TrialSheetLook.control(colors),
              shape: BoxShape.circle,
            ),
            child: PalcoIcon(
              glyph,
              size: 16,
              stroke: 2.6,
              color: colors.onSurface,
            ),
          ),
        ),
      ),
    );
    final tap = onTap;
    return tap == null
        ? Semantics(
            container: true,
            button: true,
            enabled: false,
            label: label,
            child: Opacity(opacity: _offOpacity, child: face),
          )
        : SumulaPressable(label: label, onTap: tap, child: face);
  }
}

/// Os dias de uma semana. Com aula, a cápsula divide o que sobra dos estreitos.
class _Week extends StatelessWidget {
  const _Week({
    required this.week,
    required this.day,
    required this.tone,
    required this.onPick,
  });

  final TrialWeek week;
  final String? day;
  final ClassOriginTone tone;
  final ValueChanged<String> onPick;

  static const double _gap = 2 * TrialDayCell.reach;
  static const double _noteInset = 10;

  /// Na semana cortada a cápsula não estica além disto.
  static const double _maxOnShortWeek = 108;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TrialSheetLook.gutter - TrialDayCell.reach,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final (open, closed) = _widths(constraints.maxWidth - _gap);
            return Row(
              children: [
                for (final d in week.days)
                  TrialDayCell(
                    key: Key('class-trial-day-${d.date}'),
                    day: d,
                    width: d.hasClass ? open : closed,
                    selected: d.date == day,
                    tone: tone,
                    onTap: () => onPick(d.date),
                  ),
                if (week.endsWindowAlone) Expanded(child: _note(context)),
              ],
            );
          },
        ),
      );

  /// Largura do dia com aula e a do sem aula.
  (double, double) _widths(double available) {
    final count = week.days.length;
    final open = week.days.where((d) => d.hasClass).length;
    final whole = count == DateTime.daysPerWeek;
    final room = available - _gap * (count - 1);
    if (open == 0) {
      final even = (available - _gap * (DateTime.daysPerWeek - 1)) /
          DateTime.daysPerWeek;
      return (even, even);
    }
    final each = (room - (count - open) * TrialDayCell.closedWidth) / open;
    return (
      whole ? each : math.min(each, _maxOnShortWeek),
      TrialDayCell.closedWidth,
    );
  }

  Widget _note(BuildContext context) => Padding(
        padding: const EdgeInsets.only(
          left: _noteInset - TrialDayCell.reach,
          right: TrialDayCell.reach,
        ),
        child: Text(
          'Os horários abrem com até $kTrialWindowDays dias de antecedência.',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: SumulaType.sora(
            12.5,
            line: 18,
            spacing: -0.1,
            color: PalcoLook.quiet(context.themeColors),
          ),
        ),
      );
}
