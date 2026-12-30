import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_atoms.dart';
import 'wallet_face.dart';
import 'wallet_glyph.dart';
import 'wallet_look.dart';
import 'wallet_shape.dart';
import 'wallet_stamp.dart';
import 'wallet_stub.dart';

/// A carteira aberta: todas as próximas, por semana, com o canhoto de cada uma
/// no polegar.
class WalletList extends StatelessWidget {
  const WalletList({
    super.key,
    required this.weeks,
    required this.todayKey,
    required this.bottom,
    required this.actions,
    required this.onFront,
    required this.onGoingAll,
  });

  final List<WalletWeek> weeks;
  final String todayKey;

  /// O espaço da doca, por baixo da qual a lista passa.
  final double bottom;
  final WalletActions actions;

  /// Fecha a lista com este ingresso à frente.
  final ValueChanged<WalletTicket> onFront;
  final ValueChanged<List<WalletTicket>> onGoingAll;

  static const double _gap = 3;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    key: const Key('training-classes-list'),
    slivers: [
      for (final week in weeks)
        SliverMainAxisGroup(
          slivers: [
            PinnedHeaderSliver(
              child: _WeekHeader(week: week, onGoingAll: onGoingAll),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                WalletLook.margin,
                0,
                WalletLook.margin,
                4,
              ),
              sliver: SliverList.separated(
                itemCount: week.tickets.length,
                separatorBuilder: (_, _) => const SizedBox(height: _gap),
                itemBuilder: (_, i) => WalletRow(
                  key: ValueKey(week.tickets[i].id),
                  ticket: week.tickets[i],
                  todayKey: todayKey,
                  actions: actions,
                  onFront: onFront,
                ),
              ),
            ),
          ],
        ),
      SliverPadding(padding: EdgeInsets.only(bottom: bottom)),
    ],
  );
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({required this.week, required this.onGoingAll});

  final WalletWeek week;
  final ValueChanged<List<WalletTicket>> onGoingAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final awaiting = week.awaiting;
    final range = week.range;
    return Container(
      color: colors.canvas,
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.fromLTRB(20, 4, WalletLook.margin, 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    text: week.title,
                    children: [
                      if (range != null)
                        TextSpan(
                          text: '  $range',
                          style: ClassTicketText.sora(
                            12,
                            weight: FontWeight.w500,
                            color: ClassTicketLook.support(colors),
                          ),
                        ),
                    ],
                  ),
                  style: ClassTicketText.sora(
                    17,
                    color: colors.onSurface,
                    spacing: -0.34,
                    line: 24,
                  ),
                ),
              ),
            ),
          ),
          if (awaiting.length > 1)
            _BulkGoing(
              count: awaiting.length,
              range: range ?? week.title,
              onTap: () => onGoingAll(awaiting),
            ),
        ],
      ),
    );
  }
}

/// "Vou nas 2".
class _BulkGoing extends StatelessWidget {
  const _BulkGoing({
    required this.count,
    required this.range,
    required this.onTap,
  });

  final int count;
  final String range;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SumulaPressable(
      label: 'Vou nas $count aulas a confirmar de $range',
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: ClassTicketLook.minTarget),
        alignment: Alignment.center,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: colors.win.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            'Vou nas $count',
            style: ClassTicketText.sora(
              13,
              color: ClassTicketLook.positive(colors),
              line: 18,
            ),
          ),
        ),
      ),
    );
  }
}

/// Um ingresso deitado: o corpo traz à frente e o canhoto responde.
class WalletRow extends StatelessWidget {
  const WalletRow({
    super.key,
    required this.ticket,
    required this.todayKey,
    required this.actions,
    required this.onFront,
  });

  final WalletTicket ticket;
  final String todayKey;
  final WalletActions actions;
  final ValueChanged<WalletTicket> onFront;

  static const double _height = 60;
  static const double _stubWidth = 72;
  static const double _radius = 14;
  static const double _away = 0.78;

  @override
  Widget build(BuildContext context) {
    final paper = WalletPaperLook.of(ticket.paper);
    final text = WalletTextScale.of(context);
    final height = math.max(
      _height,
      text.line(17, 24) + text.line(12, 16) + 18,
    );
    final hasStub = ticket.stub != null;
    final isDraft = ticket.paper == WalletPaper.draft;
    final body = SumulaPressable(
      inkKey: Key('training-list-row-${ticket.id}'),
      label: '${walletSpoken(ticket, todayKey)}. Trazer à frente',
      radius: _radius,
      onTap: () => onFront(ticket),
      child: _paper(
        paper,
        cut: hasStub ? WalletCut.right : null,
        child: Opacity(
          opacity: ticket.phase == WalletPhase.notGoing ? _away : 1,
          child: _content(paper),
        ),
      ),
    );
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: isDraft
                ? CustomPaint(
                    foregroundPainter: const WalletDashedEdge(
                      color: WalletPaperLook.draftEdge,
                      radius: _radius,
                    ),
                    child: body,
                  )
                : body,
          ),
          if (hasStub)
            SizedBox(
              width: _stubWidth,
              child: _RowStub(
                ticket: ticket,
                actions: actions,
                onFront: onFront,
              ),
            ),
        ],
      ),
    );
  }

  static Widget _paper(
    WalletPaperLook paper, {
    required WalletCut? cut,
    required Widget child,
  }) {
    final fill = DecoratedBox(
      decoration: BoxDecoration(gradient: paper.fill),
      child: child,
    );
    return cut == null
        ? ClipRRect(borderRadius: BorderRadius.circular(_radius), child: fill)
        : ClipPath(
            clipper: WalletCutClipper(cut, radius: _radius, notch: 6),
            child: fill,
          );
  }

  Widget _content(WalletPaperLook paper) {
    final t = ticket.training;
    final isWaiting = ticket.phase == WalletPhase.waiting;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      WalletDayHour(
                        ticket: ticket,
                        todayKey: todayKey,
                        size: 17,
                        line: 24,
                        withMonth: true,
                      ),
                      if (t.isMakeup) ...[
                        const SizedBox(width: 8),
                        const WalletTag.makeup(isDense: true),
                      ],
                    ],
                  ),
                ),
              ),
              if (t.locationChanged || isWaiting) ...[
                const SizedBox(width: 8),
                _mark(isWaiting: isWaiting),
              ],
            ],
          ),
          Text(
            walletLine(t, withPlace: t.locationChanged),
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
  }

  static Widget _mark({required bool isWaiting}) => isWaiting
      ? WalletTag(
          label: 'Aguardando',
          glyph: WalletGlyph.hourglass,
          ink: WalletPaperLook.draftInk,
          fill: WalletPaperLook.draftInk.withValues(alpha: 0.14),
          radius: 6,
          isDense: true,
        )
      : const WalletTag(
          label: 'Local diferente',
          glyph: WalletGlyph.pin,
          ink: WalletLook.ink,
          fill: WalletLook.warn,
          radius: 6,
          isDense: true,
        );
}

/// O canhoto da linha: "Vou" num toque, o carimbo, o crédito ou o check-in.
class _RowStub extends StatelessWidget {
  const _RowStub({
    required this.ticket,
    required this.actions,
    required this.onFront,
  });

  final WalletTicket ticket;
  final WalletActions actions;
  final ValueChanged<WalletTicket> onFront;

  static const double _seal = 46;
  static const double _tilt = -9 * math.pi / 180;

  @override
  Widget build(BuildContext context) {
    final (label, onTap) = _action();
    return SumulaPressable(
      inkKey: Key('training-list-stub-${ticket.id}'),
      label:
          '$label, ${walletDay(ticket.training.dateKey, '', withMonth: true)}, '
          '${ticket.training.startTime}',
      radius: WalletRow._radius,
      onTap: onTap,
      child: ClipPath(
        clipper: const WalletCutClipper(
          WalletCut.left,
          radius: WalletRow._radius,
          notch: 6,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: ticket.hasCredit
                ? WalletLook.creditPaper
                : WalletLook.paper,
          ),
          child: Center(child: _face()),
        ),
      ),
    );
  }

  (String, VoidCallback) _action() => switch (ticket.phase) {
    WalletPhase.awaiting => ('Vou', () => actions.onGoing(ticket)),
    WalletPhase.checkIn => ('Fazer check-in', () => actions.onCheckIn(ticket)),
    WalletPhase.notGoing when ticket.hasCredit => (
      '1 crédito de reposição, escolher horário',
      () => actions.onMakeup(ticket),
    ),
    WalletPhase.notGoing || WalletPhase.going => (
      '${ticket.band}. Mudar resposta',
      () {
        onFront(ticket);
        actions.onChange(ticket);
      },
    ),
    _ => (ticket.band, () => onFront(ticket)),
  };

  Widget _face() => switch (ticket.phase) {
    WalletPhase.awaiting => CustomPaint(
      painter: const WalletDashedEdge(
        color: Color(0xFF7A6A58),
        radius: _seal / 2,
        stroke: 2,
      ),
      child: SizedBox.square(
        dimension: _seal,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Vou',
              style: ClassTicketText.sora(13, color: WalletLook.ink),
            ),
          ),
        ),
      ),
    ),
    WalletPhase.going || WalletPhase.checkedIn => Transform.rotate(
      angle: _tilt,
      child: WalletStampIn(
        child: _disc(
          WalletLook.stamp,
          WalletGlyph.check,
          const Color(0xFFFCF6EC),
        ),
      ),
    ),
    WalletPhase.checkIn => _disc(
      AppColors.brand,
      WalletGlyph.enter,
      WalletLook.ink,
    ),
    WalletPhase.notGoing when ticket.hasCredit => Text(
      '+1',
      textScaler: TextScaler.noScaling,
      style: ClassTicketText.sora(
        22,
        weight: FontWeight.w800,
        color: WalletLook.ink,
        spacing: -1,
      ).copyWith(fontSize: 22),
    ),
    final phase => WalletIcon(
      walletPhaseGlyph(phase),
      size: 20,
      color: WalletLook.ink,
    ),
  };

  static Widget _disc(Color fill, WalletGlyph glyph, Color ink) => Container(
    width: _seal,
    height: _seal,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
    child: WalletIcon(glyph, size: 20, color: ink, stroke: 3),
  );
}
