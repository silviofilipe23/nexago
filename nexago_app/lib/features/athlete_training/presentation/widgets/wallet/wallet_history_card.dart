import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_look.dart';
import 'wallet_stamp.dart';

/// A cartela de um mês: uma casa carimbada por aula. As da sequência atual
/// ficam ligadas por uma faixa laranja.
class WalletMonthCard extends StatelessWidget {
  const WalletMonthCard({
    super.key,
    required this.month,
    required this.streak,
    required this.professor,
    required this.selectedId,
    required this.onSelect,
  });

  final WalletMonth month;
  final Set<String> streak;
  final String? professor;
  final String? selectedId;
  final ValueChanged<TrainingSession> onSelect;

  static const int _minRows = 3;

  /// Quatro por linha enquanto cabe na tela; quem treina muito ganha colunas.
  static int columnsFor(int classes) => switch (classes) {
    <= 12 => 4,
    <= 20 => 5,
    _ => 6,
  };

  @override
  Widget build(BuildContext context) {
    final classes = month.classes;
    final columns = columnsFor(classes.length);
    final height = _WalletCell.heightOf(context);
    return WalletCardboard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _title(classes.length),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: height * _minRows),
            child: classes.isEmpty
                ? Center(child: _empty())
                : Column(
                    children: [
                      for (var i = 0; i < classes.length; i += columns)
                        _row(i, columns, height),
                    ],
                  ),
          ),
          if (classes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _legend(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _title(int count) => Row(
    children: [
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            month.name,
            style: ClassTicketText.sora(
              22,
              color: WalletLook.ink,
              spacing: -0.66,
              line: 28,
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        '$count ${count == 1 ? 'aula' : 'aulas'}',
        style: ClassTicketText.sora(
          13,
          weight: FontWeight.w600,
          color: WalletLook.canceled,
          line: 18,
        ),
      ),
    ],
  );

  Widget _empty() => Text(
    [
      'Nenhuma aula',
      if (professor != null) 'com $professor',
      'em ${month.name.toLowerCase()}.',
    ].join(' '),
    textAlign: TextAlign.center,
    style: ClassTicketText.sora(
      14,
      weight: FontWeight.w500,
      color: WalletLook.canceled,
      line: 20,
    ),
  );

  Widget _row(int from, int columns, double height) {
    bool isStreak(int i) =>
        i >= from &&
        i < from + columns &&
        i < month.classes.length &&
        streak.contains(month.classes[i].id);
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = from; i < from + columns; i++)
            Expanded(
              child: i < month.classes.length
                  ? _WalletCell(
                      training: month.classes[i],
                      isStreak: isStreak(i),
                      opensStreak: !isStreak(i - 1),
                      closesStreak: !isStreak(i + 1),
                      isSelected: month.classes[i].id == selectedId,
                      onTap: () => onSelect(month.classes[i]),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }

  Widget _legend() => Wrap(
    spacing: 12,
    runSpacing: 6,
    children: [
      for (final (mark, n) in month.counts)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            WalletMarkIcon(mark, size: 16),
            const SizedBox(width: 5),
            Text(
              mark.count(n),
              style: ClassTicketText.sora(
                12,
                weight: FontWeight.w600,
                color: WalletLook.ink,
                line: 16,
              ),
            ),
          ],
        ),
    ],
  );
}

/// O papel cartão, também usado vazio.
class WalletCardboard extends StatelessWidget {
  const WalletCardboard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 13, 8, 14),
    decoration: BoxDecoration(
      gradient: WalletLook.paper,
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          offset: Offset(0, 6),
          blurRadius: 14,
        ),
      ],
    ),
    child: child,
  );
}

class _WalletCell extends StatelessWidget {
  const _WalletCell({
    required this.training,
    required this.isStreak,
    required this.opensStreak,
    required this.closesStreak,
    required this.isSelected,
    required this.onTap,
  });

  final TrainingSession training;
  final bool isStreak;
  final bool opensStreak;
  final bool closesStreak;
  final bool isSelected;
  final VoidCallback onTap;

  static const double _stamp = 44;

  static double heightOf(BuildContext context) =>
      math.max(80, _stamp + WalletTextScale.of(context).line(12, 16) + 20);

  /// Cada carimbo sai um pouco torto, sempre o mesmo.
  double get _tilt {
    final day = int.tryParse(training.dateKey.split('-').last) ?? 0;
    return ((day * 7) % 23 - 11) * math.pi / 180;
  }

  @override
  Widget build(BuildContext context) {
    final mark = walletMarkOf(training);
    final day = trainingWeekdayDay(training.dateKey).toLowerCase();
    const round = Radius.circular(18);
    return SumulaPressable(
      inkKey: Key('training-history-cell-${training.id}'),
      label:
          '$day, ${trainingHeadline(training)}, ${walletStateLabel(training)}',
      selected: isSelected,
      radius: 14,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isStreak ? WalletLook.streak : null,
          borderRadius: BorderRadius.horizontal(
            left: isStreak && opensStreak ? round : Radius.zero,
            right: isStreak && closesStreak ? round : Radius.zero,
          ),
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? WalletLook.ink : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Transform.rotate(
                  angle: _tilt,
                  child: FittedBox(
                    child: WalletMarkIcon(
                      mark,
                      size: _stamp,
                      onStreak: isStreak,
                    ),
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  day,
                  style:
                      ClassTicketText.sora(
                        12,
                        color: WalletLook.ink,
                        line: 16,
                      ).copyWith(
                        decoration: mark == WalletMark.canceled
                            ? TextDecoration.lineThrough
                            : null,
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
