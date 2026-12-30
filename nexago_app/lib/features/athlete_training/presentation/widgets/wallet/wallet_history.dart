import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_history_card.dart';
import 'wallet_look.dart';
import 'wallet_shape.dart';
import 'wallet_stamp.dart';

/// O histórico em cartelas: a sequência, um mês de cada vez e a aula tocada.
class WalletHistoryView extends StatefulWidget {
  const WalletHistoryView({
    super.key,
    required this.history,
    required this.professor,
    required this.bottom,
    required this.onOpen,
  });

  final WalletHistory history;

  /// O professor do filtro; `null` = todos.
  final String? professor;
  final double bottom;
  final ValueChanged<TrainingSession> onOpen;

  @override
  State<WalletHistoryView> createState() => _WalletHistoryViewState();
}

class _WalletHistoryViewState extends State<WalletHistoryView> {
  /// `null` = o mês mais recente e a última aula dele.
  String? _monthKey;
  String? _selectedId;
  double _drag = 0;

  /// 1 = o mês novo entra pela direita.
  double _side = 1;

  static const double _turnDistance = 60;
  static const double _flick = 500;
  static const double _rubber = 0.25;

  List<WalletMonth> get _months => widget.history.months;
  int get _index {
    final i = _months.indexWhere((m) => m.key == _monthKey);
    return i < 0 ? _months.length - 1 : i;
  }

  void _show(int index) {
    if (index < 0 || index >= _months.length || index == _index) return;
    setState(() {
      _side = index > _index ? 1 : -1;
      _monthKey = _months[index].key;
      _selectedId = null;
    });
  }

  void _onDrag(DragUpdateDetails d) => setState(() => _drag += d.delta.dx);

  void _onDragEnd(DragEndDetails d) {
    final speed = d.velocity.pixelsPerSecond.dx;
    final step = switch (_drag) {
      < 0 when _drag < -_turnDistance || speed < -_flick => 1,
      > 0 when _drag > _turnDistance || speed > _flick => -1,
      _ => 0,
    };
    setState(() => _drag = 0);
    if (step != 0) _show(_index + step);
  }

  @override
  Widget build(BuildContext context) {
    final month = _months[_index];
    final selected =
        month.classes.where((t) => t.id == _selectedId).firstOrNull ??
        month.classes.lastOrNull;
    return ListView(
      padding: EdgeInsets.fromLTRB(0, 8, 0, widget.bottom),
      children: [
        _Streak(history: widget.history, professor: widget.professor),
        const SizedBox(height: 12),
        WalletMonthTabs(months: _months, index: _index, onSelect: _show),
        const SizedBox(height: 8),
        _pager(context, month, selected),
        if (selected != null) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: WalletLook.margin),
            child: WalletPastTicket(
              training: selected,
              onTap: () => widget.onOpen(selected),
            ),
          ),
        ],
      ],
    );
  }

  Widget _pager(
    BuildContext context,
    WalletMonth month,
    TrainingSession? selected,
  ) {
    final isEnd = _drag > 0 ? _index == 0 : _index == _months.length - 1;
    final duration = ClassTicketLook.motion(context, WalletLook.move);
    final pages = AnimatedSwitcher(
      duration: duration,
      reverseDuration: Duration.zero,
      switchInCurve: WalletLook.curve,
      transitionBuilder: (child, animation) => SlideTransition(
        position: Tween(
          begin: Offset(_side, 0),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
      child: Transform.translate(
        key: ValueKey(month.key),
        offset: Offset(isEnd ? _drag * _rubber : _drag, 0),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: WalletLook.margin),
          child: WalletMonthCard(
            month: month,
            streak: widget.history.streak,
            professor: widget.professor,
            selectedId: selected?.id,
            onSelect: (t) => setState(() => _selectedId = t.id),
          ),
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onHorizontalDragUpdate: _onDrag,
      onHorizontalDragEnd: _onDragEnd,
      onHorizontalDragCancel: () => setState(() => _drag = 0),
      // Sem animação (movimento reduzido), o AnimatedSize de duração zero se
      // altera no próprio layout e quebra.
      child: duration == Duration.zero
          ? pages
          : AnimatedSize(
              duration: duration,
              curve: WalletLook.curve,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              child: pages,
            ),
    );
  }
}

/// "3 treinos seguidos sem faltar".
class _Streak extends StatelessWidget {
  const _Streak({required this.history, required this.professor});

  final WalletHistory history;
  final String? professor;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final n = history.streak.length;
    final since = history.streakSince;
    final name = professor;
    final title = [
      n == 1 ? 'treino seguido' : 'treinos seguidos',
      name == null ? 'sem faltar' : 'com $name',
    ].join(' ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: MergeSemantics(
        child: Row(
          children: [
            Text(
              '$n',
              textScaler: TextScaler.noScaling,
              style: ClassTicketText.sora(
                72,
                weight: FontWeight.w800,
                color: colors.isDark ? WalletLook.streak : colors.brandText,
                spacing: -4.3,
                line: 72,
              ).copyWith(fontSize: 72),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: ClassTicketText.sora(
                      17,
                      color: colors.onSurface,
                      spacing: -0.34,
                      line: 22,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    since == null
                        ? 'A contagem recomeça na próxima aula'
                        : 'Desde $since',
                    style: ClassTicketText.sora(
                      13,
                      weight: FontWeight.w500,
                      color: ClassTicketLook.support(colors),
                      line: 18,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Os meses, cada um com um pontinho por aula: cheio quando ele foi.
class WalletMonthTabs extends StatelessWidget {
  const WalletMonthTabs({
    super.key,
    required this.months,
    required this.index,
    required this.onSelect,
  });

  final List<WalletMonth> months;
  final int index;
  final ValueChanged<int> onSelect;

  static const double _minWidth = 52;
  static const double _gap = 4;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = box.maxWidth - WalletLook.margin * 2;
      final n = months.length;
      // Um ou dois meses não viram abas enormes.
      final fair = (room - _gap * (n - 1)) / math.max(n, 4);
      final width = math.max(_minWidth, fair);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: width * n + _gap * (n - 1) > room,
        padding: const EdgeInsets.symmetric(horizontal: WalletLook.margin),
        child: Row(
          children: [
            for (final (i, month) in months.indexed) ...[
              if (i > 0) const SizedBox(width: _gap),
              SizedBox(width: width, child: _tab(context, i, month)),
            ],
          ],
        ),
      );
    },
  );

  Widget _tab(BuildContext context, int i, WalletMonth month) {
    final colors = context.themeColors;
    final isOn = i == index;
    final text = WalletTextScale.of(context);
    return SumulaPressable(
      inkKey: Key('training-history-month-${month.key}'),
      label:
          '${month.name}, ${month.classes.length} '
          '${month.classes.length == 1 ? 'aula' : 'aulas'}',
      selected: isOn,
      radius: 14,
      onTap: () => onSelect(i),
      child: Container(
        height: math.max(52, text.line(14, 18) + 36),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          gradient: isOn ? WalletLook.paper : null,
          color: isOn ? null : WalletLook.control(colors),
          borderRadius: BorderRadius.circular(14),
          border: colors.isDark
              ? null
              : Border.all(color: WalletLook.controlEdge(colors)),
        ),
        child: Column(
          children: [
            FittedBox(
              child: Text(
                month.short,
                style: ClassTicketText.sora(
                  14,
                  color: isOn
                      ? WalletLook.ink
                      : ClassTicketLook.support(colors),
                  line: 18,
                ),
              ),
            ),
            const SizedBox(height: 4),
            _dots(colors, month, isOn: isOn),
          ],
        ),
      ),
    );
  }

  static const double _dot = 4;
  static const int _perRow = 6;
  static const int _maxDots = 12;

  static Widget _dots(
    AppThemeColors colors,
    WalletMonth month, {
    required bool isOn,
  }) {
    final went = isOn ? WalletLook.stamp : colors.win;
    final missed = isOn
        ? const Color(0xFF7A6A58)
        : ClassTicketLook.quiet(colors);
    return SizedBox(
      width: _perRow * _dot + (_perRow - 1) * 2,
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final t in month.classes.take(_maxDots))
            Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.attended ? went : null,
                border: Border.all(color: t.attended ? went : missed),
              ),
            ),
        ],
      ),
    );
  }
}

/// A aula tocada na cartela, com o carimbo no canhoto. Abre o detalhe.
class WalletPastTicket extends StatelessWidget {
  const WalletPastTicket({
    super.key,
    required this.training,
    required this.onTap,
  });

  final TrainingSession training;
  final VoidCallback onTap;

  static const double _stubWidth = 88;
  static const double _height = 108;

  @override
  Widget build(BuildContext context) {
    final t = training;
    final paper = WalletPaperLook.of(switch (t.origin) {
      TrainingOrigin.arena => WalletPaper.arena,
      TrainingOrigin.private => WalletPaper.private,
      TrainingOrigin.center => WalletPaper.center,
    });
    final text = WalletTextScale.of(context);
    final state = walletStateLabel(t);
    final day = _day(t);
    return SumulaPressable(
      inkKey: Key('training-classes-row-${t.id}'),
      label:
          '$day, ${t.startTime}, ${trainingHeadline(t)}, $state. '
          'Abrir detalhe da aula',
      radius: WalletLook.radius,
      onTap: onTap,
      child: SizedBox(
        height: math.max(
          _height,
          text.line(20, 26) + text.line(14, 20) + text.line(12, 16) + 42,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipPath(
                clipper: const WalletCutClipper(WalletCut.right, notch: 7),
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: paper.fill),
                  child: _body(t, paper, day),
                ),
              ),
            ),
            SizedBox(width: _stubWidth, child: _stub(state)),
          ],
        ),
      ),
    );
  }

  static String _day(TrainingSession t) {
    final day = trainingWeekdayDay(t.dateKey);
    final pretty = day.isEmpty
        ? ''
        : '${day[0]}${day.substring(1).toLowerCase()}';
    return '$pretty ${walletMonthShort(t.dateKey)}';
  }

  static Widget _body(TrainingSession t, WalletPaperLook paper, String day) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 14, 0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: day,
                  children: [
                    TextSpan(
                      text: '  ${t.startTime}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(
                      text: '  às ${wallClockLabel(t.endAt)}',
                      style: ClassTicketText.sora(
                        13,
                        weight: FontWeight.w500,
                        color: paper.ink,
                      ),
                    ),
                  ],
                ),
                style: ClassTicketText.sora(
                  20,
                  color: paper.ink,
                  spacing: -0.6,
                  line: 26,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ClassTicketText.sora(14, color: paper.ink, line: 20),
            ),
            const SizedBox(height: 4),
            Text(
              [
                trainingFirstName(t.professorName),
                t.placeLabel,
              ].where((s) => s.isNotEmpty).join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ClassTicketText.sora(
                12,
                weight: FontWeight.w500,
                color: paper.support,
                line: 16,
              ),
            ),
          ],
        ),
      );

  Widget _stub(String state) => ClipPath(
    clipper: const WalletCutClipper(WalletCut.left, notch: 7),
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: WalletLook.paper),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              WalletMarkIcon(walletMarkOf(training), size: 44),
              const SizedBox(height: 6),
              Text(
                state,
                style: ClassTicketText.sora(
                  12,
                  color: WalletLook.ink,
                  line: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
