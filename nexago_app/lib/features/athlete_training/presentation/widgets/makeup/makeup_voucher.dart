import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/makeup_stack.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';

/// O vale do crédito, por baixo da pilha: quanto falta para vencer e onde as
/// datas da turma caem nesse prazo. Com mais de um crédito, uma aba para cada.
class MakeupVoucher extends StatelessWidget {
  const MakeupVoucher({
    super.key,
    required this.credits,
    required this.credit,
    required this.track,
    required this.onCredit,
  });

  final List<ClassMakeupCredit> credits;
  final ClassMakeupCredit credit;
  final MakeupTrack track;
  final ValueChanged<String> onCredit;

  bool get _hasTabs => credits.length > 1;

  @override
  Widget build(BuildContext context) {
    final metrics = MakeupTextMetrics.of(context);
    final tail = metrics.voucher(hasTabs: _hasTabs) + MakeupLook.voucherTuck;
    return SizedBox(
      height: tail,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_hasTabs)
            _Tabs(credits: credits, credit: credit, onCredit: onCredit),
          Expanded(child: _face(metrics)),
        ],
      ),
    );
  }

  Widget _face(MakeupTextMetrics metrics) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: _hasTabs
          ? null
          : const BorderRadius.vertical(
              top: Radius.circular(MakeupLook.radius),
            ),
      gradient: MakeupLook.down(
        _hasTabs
            ? [MakeupLook.voucherTab, MakeupLook.voucher.last]
            : MakeupLook.voucher,
      ),
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        MakeupLook.inset,
        _hasTabs ? 8 : 10,
        MakeupLook.inset,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_hasTabs) ...[
            _title(isLarge: metrics.isLarge),
            const SizedBox(height: 5),
          ],
          _Rail(
            track: track,
            height: metrics.line(12, 22),
            end: _hasTabs
                ? classDayMonthLabel(credit.expiresOn)
                : track.daysLabel,
          ),
        ],
      ),
    ),
  );

  Widget _title({required bool isLarge}) {
    final title = _fit(
      Text(
        '1 crédito de reposição',
        style: ClassTicketText.sora(
          15,
          color: MakeupLook.ink,
          spacing: -0.15,
          line: 20,
        ),
      ),
    );
    final until = _fit(
      Text(
        'vale até ${classDayMonthLabel(credit.expiresOn)}',
        style: ClassTicketText.sora(
          13,
          weight: FontWeight.w600,
          color: MakeupLook.ink,
          line: 20,
        ),
      ),
    );
    if (isLarge) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, until],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: title),
        const SizedBox(width: 8),
        until,
      ],
    );
  }

  static Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.credits,
    required this.credit,
    required this.onCredit,
  });

  final List<ClassMakeupCredit> credits;
  final ClassMakeupCredit credit;
  final ValueChanged<String> onCredit;

  static const double _gap = 6;

  /// Mais que isto, as abas rolam de lado.
  static const int _sideBySide = 2;
  static const double _scrollShare = 0.42;

  @override
  Widget build(BuildContext context) {
    final height = MakeupTextMetrics.of(context).tab;
    if (credits.length <= _sideBySide) {
      return SizedBox(
        height: height,
        child: Row(
          spacing: _gap,
          children: [
            for (final c in credits) Expanded(child: _tab(context, c)),
          ],
        ),
      );
    }
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) => ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.zero,
          itemCount: credits.length,
          separatorBuilder: (_, _) => const SizedBox(width: _gap),
          itemBuilder: (context, i) => SizedBox(
            width: box.maxWidth * _scrollShare,
            child: _tab(context, credits[i]),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, ClassMakeupCredit c) {
    final colors = context.themeColors;
    final isOn = c.creditId == credit.creditId;
    final ink = isOn ? MakeupLook.ink : MakeupLook.onIdleTab(colors);
    final until = classDayMonthLabel(c.expiresOn);
    final source = 'Da aula de ${classDayMonthLabel(c.sourceDate)}';
    return SumulaPressable(
      key: Key('training-makeup-credit-${c.creditId}'),
      label: 'Crédito até $until. $source',
      selected: isOn,
      radius: MakeupLook.inset,
      onTap: () => onCredit(c.creditId),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(MakeupLook.inset),
          ),
          color: isOn ? MakeupLook.voucherTab : MakeupLook.idleTab(colors),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Até $until',
                style: ClassTicketText.sora(14, color: ink, line: 18),
              ),
              Text(
                source,
                style: ClassTicketText.sora(
                  12,
                  weight: FontWeight.w500,
                  color: ink,
                  line: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A linha de hoje até vencer. Só para os olhos: o prazo está escrito.
class _Rail extends StatelessWidget {
  const _Rail({required this.track, required this.height, required this.end});

  final MakeupTrack track;
  final double height;
  final String end;

  static const double _dot = 6;
  static const double _pinWidth = 64;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      child: Row(
        children: [
          _text('hoje', FontWeight.w600),
          const SizedBox(width: 10),
          Expanded(child: LayoutBuilder(builder: _line)),
          const SizedBox(width: 10),
          _text(end, FontWeight.w700),
        ],
      ),
    ),
  );

  Widget _line(BuildContext context, BoxConstraints box) {
    final pinWidth = _pinWidth * height / 22;
    double x(double at) => pinWidth / 2 + (box.maxWidth - pinWidth) * at;
    final pin = track.pin;
    return Stack(
      fit: StackFit.expand,
      children: [
        const Center(
          child: SizedBox(
            height: 2,
            width: double.infinity,
            child: ColoredBox(color: MakeupLook.voucherRail),
          ),
        ),
        for (final dot in track.dots)
          Positioned(
            left: x(dot.at) - _dot / 2,
            top: (height - _dot) / 2,
            width: _dot,
            height: _dot,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dot.isFull ? null : MakeupLook.ink,
                border: Border.all(width: 1.5, color: MakeupLook.ink),
              ),
            ),
          ),
        if (pin != null)
          AnimatedPositioned(
            duration: ClassTicketLook.motion(context, MakeupLook.turn),
            curve: ClassTicketLook.curve,
            left: x(pin.at) - pinWidth / 2,
            top: 0,
            width: pinWidth,
            height: height,
            child: _pin(pin.label),
          ),
      ],
    );
  }

  static Widget _pin(String label) => Container(
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: const ShapeDecoration(
      shape: StadiumBorder(),
      color: MakeupLook.ink,
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        style: ClassTicketText.sora(12, color: MakeupLook.onPin),
      ),
    ),
  );

  Widget _text(String text, FontWeight weight) => Text(
    text,
    style: ClassTicketText.sora(12, weight: weight, color: MakeupLook.ink),
  );
}
