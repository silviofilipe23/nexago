import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'account_created_entrance.dart';
import 'account_created_icons.dart';
import 'account_created_look.dart';
import 'account_created_metrics.dart';
import 'account_created_steps.dart';

/// O que a folha mostra acima dos botões: para onde foi a confirmação e os
/// passos que vêm agora. As posições vão de um encaixe ao outro com
/// [openness].
class AccountCreatedSheetContent extends StatelessWidget {
  const AccountCreatedSheetContent({
    super.key,
    required this.metrics,
    required this.entrance,
    required this.address,
    required this.openness,
    required this.expanded,
    required this.onToggle,
  });

  final AccountCreatedMetrics metrics;
  final AccountCreatedEntrance entrance;

  /// Para onde foi a confirmação.
  final String address;
  final double openness;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    double between(double from, double to) => lerpDouble(from, to, openness)!;
    // As explicações só aparecem com o lugar delas quase aberto.
    final detail = (openness * 2.2 - 1.2).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onToggle,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: AccountCreatedMetrics.mailTop + m.mailHeight,
            child: Semantics(
              key: const Key('account-created-grab'),
              container: true,
              button: true,
              expanded: expanded,
              label: expanded
                  ? AccountCreatedCopy.collapse
                  : AccountCreatedCopy.expand,
              onTap: onToggle,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: m.margins.left,
            right: m.margins.right,
            top: AccountCreatedMetrics.mailTop,
            height: m.mailHeight,
            child: _MailRow(metrics: m, address: address, openness: openness),
          ),
          Positioned(
            left: m.margins.left + m.mailIndent,
            right: m.margins.right,
            top: m.noteTop,
            // Sem semântica enquanto invisível.
            child: Opacity(
              opacity: detail,
              child: Text(
                AccountCreatedCopy.emailNote,
                style: AccountCreatedLook.caption,
              ),
            ),
          ),
          Positioned(
            left: m.margins.left,
            right: m.margins.right,
            top: between(m.dividerCollapsed, m.dividerExpanded),
            height: 1,
            child: ColoredBox(color: AccountCreatedLook.warm(0.13)),
          ),
          Positioned(
            left: m.margins.left,
            right: m.margins.right,
            top: between(m.headingCollapsed, m.headingExpanded),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AccountCreatedMetrics.gap,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    AccountCreatedCopy.stepsHeading,
                    style: AccountCreatedLook.heading,
                  ),
                ),
                Text(
                  AccountCreatedCopy.stepsPromise,
                  style: AccountCreatedLook.promiseText,
                ),
              ],
            ),
          ),
          Positioned(
            left: m.margins.left,
            right: m.margins.right,
            top: 0,
            bottom: 0,
            child: AccountCreatedSteps(
              metrics: m,
              entrance: entrance,
              openness: openness,
              detailOpacity: detail,
            ),
          ),
        ],
      ),
    );
  }
}

class _MailRow extends StatelessWidget {
  const _MailRow({
    required this.metrics,
    required this.address,
    required this.openness,
  });

  final AccountCreatedMetrics metrics;
  final String address;
  final double openness;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (!metrics.largeText) ...const [
          _MailTile(),
          SizedBox(width: AccountCreatedMetrics.gap),
        ],
        Expanded(
          child: Semantics(
            label: '${AccountCreatedCopy.sentTo} $address',
            excludeSemantics: true,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AccountCreatedCopy.sentTo,
                  style: AccountCreatedLook.caption,
                ),
                const SizedBox(height: 1),
                Text(
                  metrics.breakable(address),
                  maxLines: metrics.emailLines,
                  overflow: TextOverflow.ellipsis,
                  style: AccountCreatedLook.email,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AccountCreatedMetrics.gap),
        Transform.rotate(
          angle: openness * math.pi,
          child: const AccountCreatedIcon(
            AccountCreatedGlyph.chevronUp,
            size: AccountCreatedMetrics.chevron,
            stroke: 2.3,
            color: AccountCreatedLook.onGlassMuted,
          ),
        ),
      ],
    );
  }
}

class _MailTile extends StatelessWidget {
  const _MailTile();

  @override
  Widget build(BuildContext context) => Container(
        width: AccountCreatedMetrics.mailIcon,
        height: AccountCreatedMetrics.mailIcon,
        alignment: Alignment.center,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AccountCreatedLook.warm(0.10), AccountCreatedLook.warm(0)],
            stops: const [0, 0.12],
          ),
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: AccountCreatedLook.warm(0.11),
        ),
        child: const AccountCreatedIcon(
          AccountCreatedGlyph.mail,
          size: 22,
          stroke: 1.9,
          color: AccountCreatedLook.onPhoto,
        ),
      );
}
