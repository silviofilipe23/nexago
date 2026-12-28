import 'package:flutter/material.dart';

import '../../../../../core/ui/app_status_views.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'hub_metrics.dart';
import 'hub_snapshot.dart';
import 'hub_ticket_flow.dart';
import 'ticket_empty.dart';
import 'ticket_skeleton.dart';

/// A lista de um grupo: bilhetes, bilhete em branco, esqueleto ou erro, com
/// o respiro do cabeçalho em cima. Continua viva fora da tela, para guardar
/// a rolagem.
class HubGroupPage extends StatefulWidget {
  const HubGroupPage({
    super.key,
    required this.data,
    required this.controller,
    required this.sideInset,
    required this.showHowItWorks,
    required this.onFindAthletes,
    required this.ticketBuilder,
  });

  final HubGroupData data;
  final ScrollController controller;

  /// Folga extra de cada lado para centrar a coluna no tablet.
  final double sideInset;
  final bool showHowItWorks;
  final VoidCallback onFindAthletes;

  /// Um bilhete, já no seu lugar ([HubTicketSlot]).
  final Widget Function(HubTicketEntry entry, int index) ticketBuilder;

  @override
  State<HubGroupPage> createState() => _HubGroupPageState();
}

class _HubGroupPageState extends State<HubGroupPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final safe = MediaQuery.paddingOf(context);
    final side = HubMetrics.side + widget.sideInset;
    return CustomScrollView(
      controller: widget.controller,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            side,
            safe.top + HubMetrics.contentTop,
            side,
            safe.bottom + HubMetrics.endGap,
          ),
          sliver: _content(),
        ),
      ],
    );
  }

  Widget _content() {
    final entries = widget.data.entries;
    return switch (widget.data.load) {
      HubLoad.loading => _column([
          for (var i = 0; i < HubMetrics.skeletons; i++)
            _spaced(const InviteTicketSkeleton()),
        ]),
      HubLoad.failed => const SliverToBoxAdapter(
          child: AppInlineErrorView(
            message: 'Não foi possível carregar os convites.',
          ),
        ),
      HubLoad.ready when entries.isEmpty => _column(_blank()),
      // O histórico cresce sem fim: monta só o que aparece. Os outros grupos
      // montam tudo, porque o "próximo" rola até um bilhete fora da tela.
      HubLoad.ready when widget.data.group == InviteHubGroup.history =>
        SliverList.builder(
          itemCount: entries.length,
          itemBuilder: (context, i) => widget.ticketBuilder(entries[i], i),
        ),
      HubLoad.ready => _column([
          for (final (i, entry) in entries.indexed)
            widget.ticketBuilder(entry, i),
        ]),
    };
  }

  List<Widget> _blank() => [
        _spaced(
          InviteEmptyTicket(
            group: widget.data.group,
            onFindAthletes: widget.onFindAthletes,
          ),
        ),
        if (widget.showHowItWorks) const InviteHowItWorks(),
      ];

  Widget _spaced(Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: HubMetrics.ticketGap),
        child: child,
      );

  Widget _column(List<Widget> children) => SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}
