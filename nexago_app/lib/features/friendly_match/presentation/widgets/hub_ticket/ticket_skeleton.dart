import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_shape.dart';

/// Bilhete fantasma enquanto o grupo carrega: a silhueta do bilhete cheio,
/// sem texto. Parado com "reduzir movimento" ligado.
class InviteTicketSkeleton extends StatelessWidget {
  const InviteTicketSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: 'Carregando',
        child: ExcludeSemantics(
          child: TickerMode(
            enabled: !MediaQuery.disableAnimationsOf(context),
            child: const TicketFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TicketStubPaper(glow: TicketGlow.none, child: _StubBones()),
                  TicketBodyPaper(
                    padding: EdgeInsets.symmetric(
                      horizontal: TicketMetrics.side,
                      vertical: 16,
                    ),
                    child: _BodyBones(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _StubBones extends StatelessWidget {
  const _StubBones();

  @override
  Widget build(BuildContext context) => const Column(
        children: [
          SizedBox(
            height: 24,
            child: Row(children: [NexaSkeleton(width: 132, height: 12)]),
          ),
          SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              NexaSkeleton(width: 98, height: 32),
              NexaSkeleton(width: 104, height: 32),
            ],
          ),
          SizedBox(height: 13),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              NexaSkeleton(width: 116),
              NexaSkeleton(width: 78, height: 12),
            ],
          ),
        ],
      );
}

class _BodyBones extends StatelessWidget {
  const _BodyBones();

  static const double _buttonGap = 9;

  @override
  Widget build(BuildContext context) => const Column(
        children: [
          Row(
            children: [
              NexaSkeleton.circle(size: 46),
              SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NexaSkeleton(width: 96, height: 16),
                  SizedBox(height: 8),
                  NexaSkeleton(width: 148, height: 11),
                ],
              ),
            ],
          ),
          SizedBox(height: TicketMetrics.actionGap),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: NexaSkeleton(
                  height: TicketMetrics.buttonHeight,
                  radius: AppRadii.pillAll,
                ),
              ),
              SizedBox(width: _buttonGap),
              Expanded(
                flex: 7,
                child: NexaSkeleton(
                  height: TicketMetrics.buttonHeight,
                  radius: AppRadii.pillAll,
                ),
              ),
            ],
          ),
        ],
      );
}
