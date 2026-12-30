import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/domain/sport_art_catalog.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_atoms.dart';
import 'wallet_glyph.dart';
import 'wallet_look.dart';

/// O corpo do ingresso da frente, acima do picote: o estado, quando é, o que é
/// e com quem. Tocar abre a aula.
class WalletFace extends StatelessWidget {
  const WalletFace({
    super.key,
    required this.ticket,
    required this.hour,
    required this.now,
    required this.todayKey,
    required this.isLarge,
    required this.onTap,
  });

  final WalletTicket ticket;
  final double hour;
  final DateTime now;
  final String todayKey;
  final bool isLarge;
  final VoidCallback onTap;

  static const double _inset = ClassTicketLook.textInset;

  @override
  Widget build(BuildContext context) {
    final paper = WalletPaperLook.of(ticket.paper);
    return SumulaPressable(
      inkKey: Key('training-classes-row-${ticket.id}'),
      label: '${walletSpoken(ticket, todayKey)}. Abrir detalhe da aula',
      radius: WalletLook.radius,
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _WalletArt(ticket: ticket, paper: paper),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Band(ticket: ticket),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(_inset, 12, _inset, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _When(
                        ticket: ticket,
                        paper: paper,
                        hour: hour,
                        now: now,
                        todayKey: todayKey,
                      ),
                      if (ticket.training.locationChanged)
                        const _LocationNotice(inset: _inset),
                      _What(ticket: ticket, paper: paper, isLarge: isLarge),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A foto do esporte na aula da arena; nos papéis claros, o disco.
class _WalletArt extends StatelessWidget {
  const _WalletArt({required this.ticket, required this.paper});

  final WalletTicket ticket;
  final WalletPaperLook paper;

  static const double _away = 0.35;

  @override
  Widget build(BuildContext context) {
    final orb = paper.orb;
    if (orb != null) {
      return Stack(
        children: [
          Positioned(
            right: -44,
            top: 56,
            child: Container(
              width: 196,
              height: 196,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: orb),
            ),
          ),
        ],
      );
    }
    final asset = ticket.paper == WalletPaper.arena
        ? SportArtCatalog.assetFor(ticket.training.classEntry?.sport)
        : null;
    if (asset == null) return const SizedBox.shrink();
    return Stack(
      children: [
        Positioned(
          right: -30,
          top: 26,
          width: 372,
          height: 248,
          child: Opacity(
            opacity: ticket.phase == WalletPhase.notGoing ? _away : 1,
            child: _fade(
              const [0.08, 0.60],
              isAcross: true,
              child: _fade(
                const [0.94, 0.58],
                isAcross: false,
                child: Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Some em [stops].first e está inteira em [stops].last.
  static Widget _fade(
    List<double> stops, {
    required bool isAcross,
    required Widget child,
  }) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: LinearGradient(
      begin: isAcross ? Alignment.centerLeft : Alignment.topCenter,
      end: isAcross ? Alignment.centerRight : Alignment.bottomCenter,
      colors: isAcross
          ? const [Colors.transparent, Colors.black]
          : const [Colors.black, Colors.transparent],
      stops: isAcross ? stops : stops.reversed.toList(),
    ).createShader,
    child: child,
  );
}

class _Band extends StatelessWidget {
  const _Band({required this.ticket});

  final WalletTicket ticket;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = WalletLook.bandOf(ticket.phase);
    final t = ticket.training;
    return Container(
      constraints: const BoxConstraints(minHeight: WalletLook.band),
      padding: const EdgeInsets.fromLTRB(16, 4, 20, 4),
      decoration: BoxDecoration(
        color: fill,
        border: ticket.phase == WalletPhase.waiting
            ? Border(bottom: BorderSide(color: ink.withValues(alpha: 0.3)))
            : null,
      ),
      child: Row(
        children: [
          WalletIcon(
            walletPhaseGlyph(ticket.phase),
            size: 16,
            color: ink,
            stroke: 3,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                ticket.band.toUpperCase(),
                style: ClassTicketText.mono(12, color: ink, line: 16),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (t.isMakeup)
            const WalletTag.makeup()
          else
            Text(
              trainingTypeLabel(t).toUpperCase(),
              style: ClassTicketText.mono(11, color: ink, line: 16),
            ),
        ],
      ),
    );
  }
}

class _When extends StatelessWidget {
  const _When({
    required this.ticket,
    required this.paper,
    required this.hour,
    required this.now,
    required this.todayKey,
  });

  final WalletTicket ticket;
  final WalletPaperLook paper;
  final double hour;
  final DateTime now;
  final String todayKey;

  @override
  Widget build(BuildContext context) {
    final t = ticket.training;
    final relative = trainingRelativeDay(t.dateKey, todayKey);
    final isNear = relative == 'Hoje' || relative == 'Amanhã';
    final date = classDayMonthLabel(t.dateKey);
    final countdown = walletCountdown(t, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _oneLine(
          Text.rich(
            TextSpan(
              text: isNear ? relative : trainingWeekdayName(t.dateKey),
              children: [
                const WidgetSpan(child: SizedBox(width: 10)),
                TextSpan(
                  text:
                      (isNear
                              ? '${trainingWeekdayDay(t.dateKey).split(' ').first} $date'
                              : date)
                          .toUpperCase(),
                  style: ClassTicketText.mono(12, color: paper.support),
                ),
              ],
            ),
            style: ClassTicketText.sora(
              22,
              color: paper.ink,
              spacing: -0.44,
              line: 26,
            ),
          ),
        ),
        SizedBox(
          height: hour,
          // O primeiro algarismo tem folga própria: puxa para a margem.
          child: Transform.translate(
            offset: Offset(-hour * 0.03, 0),
            child: _oneLine(
              Text(
                t.startTime,
                textScaler: TextScaler.noScaling,
                style:
                    ClassTicketText.sora(
                      hour,
                      weight: FontWeight.w800,
                      color: paper.ink,
                      spacing: -hour * 0.06,
                      line: hour,
                    ).copyWith(
                      fontSize: hour,
                      decoration: ticket.phase == WalletPhase.notGoing
                          ? TextDecoration.lineThrough
                          : null,
                      decorationColor: paper.ink,
                    ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        _oneLine(
          Text.rich(
            TextSpan(
              text: 'às ${wallClockLabel(t.endAt)}',
              children: [
                if (countdown != null)
                  TextSpan(
                    text: ' · $countdown',
                    style: TextStyle(color: paper.support),
                  ),
              ],
            ),
            style: ClassTicketText.sora(
              15,
              weight: FontWeight.w600,
              color: paper.ink,
              line: 20,
            ),
          ),
        ),
      ],
    );
  }

  static Widget _oneLine(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );
}

/// A fita amarela atravessada, de borda a borda.
class _LocationNotice extends StatelessWidget {
  const _LocationNotice({required this.inset});

  final double inset;

  static const double _bleed = 4;
  static const double _tilt = -0.021;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SizedBox(
      height: WalletTextScale.of(context).line(13, 18) + 8,
      child: OverflowBox(
        maxWidth: box.maxWidth + (inset + _bleed) * 2,
        minWidth: box.maxWidth + (inset + _bleed) * 2,
        child: Transform.rotate(
          angle: _tilt,
          child: Container(
            color: WalletLook.warn,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  const WalletIcon(
                    WalletGlyph.pin,
                    size: 16,
                    color: WalletLook.ink,
                    stroke: 2.4,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Local diferente nesta aula',
                    style: ClassTicketText.sora(
                      13,
                      color: WalletLook.ink,
                      line: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _What extends StatelessWidget {
  const _What({
    required this.ticket,
    required this.paper,
    required this.isLarge,
  });

  final WalletTicket ticket;
  final WalletPaperLook paper;
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final t = ticket.training;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t.title,
          maxLines: isLarge ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: ClassTicketText.sora(
            20,
            color: paper.ink,
            spacing: -0.4,
            line: 26,
          ),
        ),
        const SizedBox(height: 8),
        _people(t),
      ],
    );
  }

  Widget _people(TrainingSession t) {
    final teacher = t.professorName.trim();
    final place = t.arenaName.trim().isEmpty
        ? null
        : _pair(t.arenaName, t.courtName);
    final person = teacher.isEmpty
        ? null
        : Row(
            children: [
              WalletAvatar(name: teacher, fill: paper.disc, ink: paper.onDisc),
              const SizedBox(width: 10),
              Expanded(
                child: _pair(
                  teacher,
                  t.isCenter && t.centerName.isNotEmpty
                      ? t.centerName
                      : 'Professor',
                ),
              ),
            ],
          );
    if (person == null || place == null) {
      return person ?? place ?? const SizedBox(height: WalletLook.avatar);
    }
    if (isLarge) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [person, const SizedBox(height: 8), place],
      );
    }
    return Row(
      children: [
        Expanded(flex: 12, child: person),
        Container(
          width: 1,
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          color: paper.divider,
        ),
        Expanded(flex: 10, child: place),
      ],
    );
  }

  Widget _pair(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ClassTicketText.sora(14, color: paper.ink, line: 18),
      ),
      if (subtitle.trim().isNotEmpty)
        Text(
          subtitle,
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
  );
}

/// A borda de um ingresso de trás: dia, hora e estado. Tocar traz à frente.
class WalletEdge extends StatelessWidget {
  const WalletEdge({
    super.key,
    required this.ticket,
    required this.todayKey,
    required this.height,
    required this.onTap,
  });

  final WalletTicket ticket;
  final String todayKey;
  final double height;
  final VoidCallback onTap;

  /// A partir daqui cabe o nome da aula embaixo.
  static const double _roomy = 60;

  @override
  Widget build(BuildContext context) {
    final t = ticket.training;
    final paper = WalletPaperLook.of(ticket.paper);
    final text = WalletTextScale.of(context);
    final isRoomy = height >= math.max(_roomy, text.line(18, 26) + 30);
    final px = isRoomy ? 20.0 : 17.0;
    return SumulaPressable(
      inkKey: Key('training-classes-edge-${ticket.id}'),
      label: 'Trazer à frente: ${walletSpoken(ticket, todayKey)}',
      radius: WalletLook.radius,
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 17),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: WalletDayHour(
                      ticket: ticket,
                      todayKey: todayKey,
                      size: px,
                      line: 26,
                      withMonth: false,
                      after: isRoomy
                          ? null
                          : trainingFirstName(t.professorName),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (t.isMakeup)
                  const WalletTag.makeup()
                else
                  WalletTag.of(ticket, isRoomy: isRoomy),
              ],
            ),
            if (isRoomy)
              Text(
                walletLine(t),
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
      ),
    );
  }
}

/// "Seg 4 19:00", com a hora riscada quando ele não vai.
class WalletDayHour extends StatelessWidget {
  const WalletDayHour({
    super.key,
    required this.ticket,
    required this.todayKey,
    required this.size,
    required this.line,
    required this.withMonth,
    this.after,
  });

  final WalletTicket ticket;
  final String todayKey;
  final double size;
  final double line;
  final bool withMonth;

  /// O professor, pequeno, depois da hora.
  final String? after;

  @override
  Widget build(BuildContext context) {
    final paper = WalletPaperLook.of(ticket.paper);
    final t = ticket.training;
    final name = after;
    return Text.rich(
      TextSpan(
        text: walletDay(t.dateKey, todayKey, withMonth: withMonth),
        children: [
          const WidgetSpan(child: SizedBox(width: 8)),
          TextSpan(
            text: t.startTime,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              decoration: ticket.phase == WalletPhase.notGoing
                  ? TextDecoration.lineThrough
                  : null,
              decorationColor: paper.ink,
              decorationThickness: 1.6,
            ),
          ),
          if (name != null && name.isNotEmpty) ...[
            const WidgetSpan(child: SizedBox(width: 6)),
            TextSpan(
              text: name,
              style: ClassTicketText.sora(
                13,
                weight: FontWeight.w500,
                color: paper.support,
              ),
            ),
          ],
        ],
      ),
      maxLines: 1,
      style: ClassTicketText.sora(
        size,
        color: paper.ink,
        spacing: -size * 0.035,
        line: line,
      ),
    );
  }
}
