import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/layout/nexa_content_width.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/ui/nexa_skeleton.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../professor_mode/domain/professor_availability.dart';
import '../../domain/inbox_sections.dart';
import '../../domain/messages.dart';
import 'roda_composer.dart';
import 'roda_reschedule_card.dart';
import 'roda_style.dart';

/// Conversa do atleta: cabeçalho com avatar grande que encolhe ao subir para
/// o histórico ou ao digitar, a faixa da particular, as bolhas e o
/// compositor flutuante. Só apresentação: envio, leitura e remarcação vêm de
/// `ConversationPage`.
class RodaConversation extends StatefulWidget {
  const RodaConversation({
    super.key,
    required this.conversation,
    required this.missing,
    required this.viewerUid,
    required this.now,
    required this.messages,
    required this.failed,
    required this.sending,
    required this.controller,
    required this.lessons,
    required this.onRetry,
    required this.onSend,
    required this.onReschedule,
    this.onBack,
  });

  final Conversation? conversation;

  /// A resposta chegou e não há conversa para esta pessoa.
  final bool missing;
  final String viewerUid;
  final DateTime now;

  /// `null` enquanto não chegam (ou quando [failed]).
  final List<ChatMessage>? messages;
  final bool failed;

  /// Mandadas que o servidor ainda não devolveu.
  final List<({String key, String text})> sending;
  final TextEditingController controller;

  /// Particulares com este professor que dão para remarcar.
  final List<PrivateLesson> lessons;
  final VoidCallback onRetry;
  final VoidCallback onSend;
  final VoidCallback onReschedule;

  /// `null` no painel ao lado da lista (tablet).
  final VoidCallback? onBack;

  @override
  State<RodaConversation> createState() => _RodaConversationState();
}

class _RodaConversationState extends State<RodaConversation>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _focus = FocusNode();

  /// 0 = cabeçalho grande, 1 = compacto por estar digitando.
  late final _typing = AnimationController(vsync: this);
  double _bottomHeight = RodaMetrics.dock;

  static const double _stripHeight = 64;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    _typing.dispose();
    super.dispose();
  }

  void _onFocus() {
    _typing.animateTo(
      _focus.hasFocus ? 1 : 0,
      duration: RodaMotion.of(context, 380),
      curve: RodaMotion.ease,
    );
    if (_focus.hasFocus) _toNow();
  }

  void _toNow() {
    if (!_scroll.hasClients || _scroll.offset <= 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 380),
        curve: RodaMotion.ease,
      );
    }
  }

  void _send() {
    widget.onSend();
    _toNow();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final c = widget.conversation;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: LayoutBuilder(
        builder: (context, box) {
          final media = MediaQuery.of(context);
          final inset = NexaContentWidth.insetFor(box.maxWidth);
          final top = media.padding.top + RodaMetrics.topGap;
          final strip = c == null || (keyboard && box.maxHeight < 380)
              ? null
              : lessonStrip(widget.lessons);
          final head = _HeadSizes.of(context);
          // Tela baixa (deitado, teclado): sem o cabeçalho grande.
          final low = box.maxHeight < 480;
          double stripTop(double e) => top + head.at(e) + 12;
          double topEnd(double e) =>
              strip == null ? top + head.at(e) : stripTop(e) + _stripHeight;
          final largest = low ? 1.0 : 0.0;
          return AnimatedBuilder(
            animation: Listenable.merge([_scroll, _typing]),
            builder: (context, _) {
              final up = _scroll.hasClients ? _scroll.offset : 0.0;
              final e = low
                  ? 1.0
                  : math.max(
                      ((up - 6) / 90).clamp(0.0, 1.0),
                      _typing.value,
                    );
              final bottom = RodaMetrics.dockBottom(
                context,
                keyboard: keyboard,
                focus: _typing.value,
              );
              return Stack(
                children: [
                  Positioned.fill(
                    child: _body(
                      context,
                      EdgeInsets.fromLTRB(
                        14 + inset,
                        topEnd(largest) + 14,
                        14 + inset,
                        bottom + _bottomHeight + 12,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: RodaFade(height: topEnd(e) + 16, fromTop: true),
                  ),
                  if (c != null) _identity(context, c, e, top, head, inset),
                  if (widget.onBack != null)
                    Positioned(
                      left: 16 + inset,
                      top: top,
                      child: RodaRoundButton(
                        icon: Icons.arrow_back_rounded,
                        label: 'Voltar',
                        onTap: widget.onBack!,
                      ),
                    ),
                  if (strip != null)
                    Positioned(
                      left: 12 + inset,
                      right: 12 + inset,
                      top: stripTop(e),
                      child: _LessonStrip(
                        key: const Key('chat-actions'),
                        lesson: strip.lesson,
                        state: strip.state,
                        onReschedule: widget.onReschedule,
                      ),
                    ),
                  if (c != null) ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: RodaFade(
                        height: bottom + _bottomHeight * 0.6,
                        fromTop: false,
                      ),
                    ),
                    Positioned(
                      left: 14 + inset,
                      right: 14 + inset,
                      bottom: bottom,
                      child: RodaMeasure(
                        onHeight: (h) => setState(() => _bottomHeight = h),
                        child: c.closed
                            ? _ClosedNotice(arena: c.isArena)
                            : RodaComposer(
                                controller: widget.controller,
                                focusNode: _focus,
                                hint: c.isArena
                                    ? 'Mensagem para a gestão'
                                    : 'Mensagem',
                                onSend: _send,
                              ),
                      ),
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// Avatar, nome e papel, entre o tamanho grande ([e] = 0) e o compacto.
  Widget _identity(
    BuildContext context,
    Conversation c,
    double e,
    double top,
    _HeadSizes head,
    double inset,
  ) {
    final colors = context.themeColors;
    double mix(double a, double b) => a + (b - a) * e;
    final left = inset + (widget.onBack == null ? 20 : 76);
    final avatar = mix(88, 44);
    final name = conversationNameParts(c, widget.viewerUid).name;
    return Positioned(
      left: left,
      right: 16 + inset,
      top: top,
      height: head.at(e),
      child: Row(
        children: [
          ExcludeSemantics(
            child: RodaAvatar.of(
              context,
              c,
              widget.viewerUid,
              key: Key('conversation-avatar-${c.id}'),
              size: avatar,
            ),
          ),
          SizedBox(width: mix(16, 12)),
          Expanded(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: _HeadSizes.maxTextScale,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      final big = _bigNameFits(context, name, box.maxWidth);
                      return Semantics(
                        header: true,
                        child: Text(
                          name,
                          maxLines: big || e > 0.4 ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: rodaSora(
                            mix(big ? 25 : 20, 17.5),
                            mix(big ? 32 : 24, 22),
                            FontWeight.w800,
                            colors.onSurface,
                            spacing: mix(big ? -1 : -0.6, -0.6),
                          ),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: mix(1, 1)),
                  Text(
                    conversationSubtitle(c, widget.viewerUid),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: rodaSora(
                        13, 18, FontWeight.w600, colors.onSurfaceMuted,
                        spacing: -0.1),
                  ),
                  SizedBox(height: mix(4, 2)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// O nome cabe em uma linha no tamanho grande?
  bool _bigNameFits(BuildContext context, String name, double width) {
    final painter = TextPainter(
      text: TextSpan(
        text: name,
        style: rodaSora(25, 32, FontWeight.w800, Colors.white, spacing: -1),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= width;
    painter.dispose();
    return fits;
  }

  Widget _body(BuildContext context, EdgeInsets padding) {
    final c = widget.conversation;
    if (c == null) {
      return Padding(
        padding: padding,
        child: widget.missing
            ? const Center(
                child: SingleChildScrollView(
                  child: RodaMessage(
                    key: Key('conversation-missing'),
                    title: 'Conversa indisponível',
                    body: 'Esta conversa não está disponível para você.',
                  ),
                ),
              )
            : const _MessagesSkeleton(),
      );
    }
    final messages = widget.messages;
    if (messages == null && widget.sending.isEmpty) {
      return Padding(
        padding: padding,
        child: widget.failed
            ? Center(
                child: SingleChildScrollView(
                  child: RodaMessage(
                    key: const Key('conversation-error'),
                    title: 'Não foi possível carregar as mensagens',
                    actionKey: const Key('conversation-retry'),
                    actionLabel: 'Tentar de novo',
                    onAction: widget.onRetry,
                  ),
                ),
              )
            : const _MessagesSkeleton(),
      );
    }
    final rows = _rows(context, c, messages ?? const []);
    if (rows.isEmpty) {
      return Padding(
        padding: padding,
        child: const Center(
          child: SingleChildScrollView(
            child: RodaMessage(
              key: Key('conversation-empty'),
              title: 'Nenhuma mensagem ainda',
              body: 'Diga oi!',
            ),
          ),
        ),
      );
    }
    return ListView(
      key: const Key('conversation-messages'),
      controller: _scroll,
      reverse: true,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: padding,
      children: rows.reversed.toList(),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    Conversation c,
    List<ChatMessage> messages,
  ) {
    final uid = widget.viewerUid, now = widget.now;
    // Cada item sabe de quem é e quando; a sequência define os cantos, o nome
    // de quem mandou e onde a hora aparece.
    final items = [
      for (final m in messages)
        (
          sender: m.senderUid,
          day: messageDayKey(m.createdAt, now),
          time: messageTimeLabel(m.createdAt),
          message: m,
          pending: null as ({String key, String text})?,
        ),
      for (final p in widget.sending)
        (
          sender: uid,
          day: messageDayKey(null, now),
          time: 'enviando…',
          message: null as ChatMessage?,
          pending: p,
        ),
    ];
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final before = i == 0 ? null : items[i - 1];
      final after = i + 1 == items.length ? null : items[i + 1];
      final newDay = before?.day != it.day;
      final joinsUp = !newDay && before?.sender == it.sender;
      final joinsDown = after?.day == it.day && after?.sender == it.sender;
      final mine = it.sender == uid;
      final m = it.message;
      if (newDay) {
        rows.add(Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 30),
          child: Center(
            child: Text(
              messageDaySentence(m?.createdAt ?? now, now),
              style: rodaSora(12.5, 18, FontWeight.w700,
                  context.themeColors.onSurfaceMuted,
                  spacing: 0),
            ),
          ),
        ));
      }
      final auto = m?.auto ?? false;
      final meta = [
        if (auto) 'resposta automática',
        if (it.time.isNotEmpty && (!joinsDown || after?.time != it.time))
          it.time,
      ].join(' · ');
      final sender = c.showsSenderNames && !mine && m != null
          ? (m.senderName.isEmpty ? c.nameOf(m.senderUid) : m.senderName)
          : null;
      final card = m?.card;
      rows.add(Padding(
        key: Key(m != null
            ? 'message-${m.id}'
            : 'message-pending-${it.pending!.key}'),
        padding: EdgeInsets.only(top: joinsUp ? 8 : 12),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (sender != null && !joinsUp)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                child: Text(
                  sender,
                  style: rodaSora(
                      12.5, 17, FontWeight.w700, context.themeColors.brandText,
                      spacing: 0),
                ),
              ),
            if (card is RescheduleCard)
              RodaRescheduleCard(
                key: Key('reschedule-card-${m!.id}'),
                messageId: m.id,
                card: card,
                viewerUid: uid,
                professorUid: c.professorUid,
              )
            else
              _Bubble(
                text: m?.text ?? it.pending!.text,
                mine: mine,
                joinsUp: joinsUp,
                joinsDown: joinsDown,
                entering: m == null,
              ),
            if (meta.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 5, 10, 0),
                child: Text(
                  meta,
                  style: rodaMono(12, 16, FontWeight.w600,
                      context.themeColors.onSurfaceMuted,
                      spacing: 0),
                ),
              ),
          ],
        ),
      ));
    }
    return rows;
  }
}

/// Altura do cabeçalho nos dois tamanhos, com a escala de fonte.
class _HeadSizes {
  const _HeadSizes(this.large, this.compact);

  factory _HeadSizes.of(BuildContext context) {
    final s = MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: maxTextScale)
            .scale(20) /
        20;
    return _HeadSizes(math.max(88, 70 * s), math.max(46, 43 * s));
  }

  static const double maxTextScale = 1.4;

  final double large;
  final double compact;

  double at(double e) => large + (compact - large) * e;
}

/// Bolha: as minhas em laranja à direita. Os cantos se fecham entre bolhas
/// seguidas da mesma pessoa.
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.mine,
    required this.joinsUp,
    required this.joinsDown,
    required this.entering,
  });

  final String text;
  final bool mine;
  final bool joinsUp;
  final bool joinsDown;

  /// Acabei de mandar: sobe do compositor.
  final bool entering;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    const round = Radius.circular(23), tight = Radius.circular(9);
    final up = joinsUp ? tight : round, down = joinsDown ? tight : round;
    final bubble = LayoutBuilder(
      builder: (context, box) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        heightFactor: 1,
        child: Container(
          constraints: BoxConstraints(
            // 292 no celular; no painel largo do tablet a linha cresce.
            maxWidth: math.max(
              math.min(292, box.maxWidth * 0.88),
              math.min(440, box.maxWidth * 0.6),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
          decoration: BoxDecoration(
            color: mine ? AppColors.brand : colors.rodaBubble,
            borderRadius: BorderRadius.only(
              topLeft: mine ? round : up,
              bottomLeft: mine ? round : down,
              topRight: mine ? up : round,
              bottomRight: mine ? down : round,
            ),
          ),
          child: Text(
            text,
            style: rodaSora(
              15.5,
              22,
              mine ? FontWeight.w600 : FontWeight.w400,
              mine ? ProfessorLinksStyle.onBrand : colors.onSurface,
            ),
          ),
        ),
      ),
    );
    if (!entering) return bubble;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: RodaMotion.of(context, 460),
      curve: RodaMotion.spring,
      child: bubble,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 44 * (1 - t)),
          child: Transform.scale(
            scale: 0.9 + 0.1 * t,
            alignment: Alignment.bottomRight,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A particular com este professor, presa sob o cabeçalho.
class _LessonStrip extends StatelessWidget {
  const _LessonStrip({
    super.key,
    required this.lesson,
    required this.state,
    required this.onReschedule,
  });

  final PrivateLesson lesson;
  final LessonStripState state;
  final VoidCallback onReschedule;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // Estreito ou com letra grande, o rótulo curto cabe sem reticências.
    final tight = MediaQuery.sizeOf(context).width /
            (MediaQuery.textScalerOf(context).scale(14) / 14) <
        340;
    final (label, tone) = switch (state) {
      LessonStripState.upcoming => (
          tight ? 'Particular' : 'Próxima particular',
          colors.isDark ? colors.onSurfaceMuted : colors.rodaSoft,
        ),
      LessonStripState.unconfirmed => (
          tight ? 'A confirmar' : 'Particular a confirmar',
          colors.pending,
        ),
      LessonStripState.changeRequested => (
          tight ? 'Mudança pedida' : 'Particular · mudança pedida',
          colors.pending,
        ),
      LessonStripState.rescheduled => (
          tight ? 'Remarcada' : 'Particular remarcada',
          colors.win,
        ),
    };
    final when = lessonDateTimeLabel(lesson.startAt);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.35,
      child: Container(
        height: _RodaConversationState._stripHeight,
        padding: const EdgeInsets.fromLTRB(18, 0, 9, 0),
        decoration: BoxDecoration(
          color: colors.rodaControl,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: RodaMotion.of(context, 420),
                switchInCurve: RodaMotion.ease,
                switchOutCurve: const Threshold(1),
                transitionBuilder: (child, t) => FadeTransition(
                  opacity: t,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.3),
                      end: Offset.zero,
                    ).animate(t),
                    child: child,
                  ),
                ),
                child: Semantics(
                  key: ValueKey('$label $when'),
                  liveRegion: true,
                  label: '$label: $when',
                  excludeSemantics: true,
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: rodaSora(12.5, 17, FontWeight.w700, tone,
                              spacing: -0.1),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            when,
                            maxLines: 1,
                            style: rodaMono(
                                16, 22, FontWeight.w800, colors.onSurface,
                                spacing: -0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            RodaPillButton(
              key: const Key('chat-action-reschedule'),
              label: 'Remarcar',
              semanticLabel: 'Remarcar particular',
              padding: MediaQuery.sizeOf(context).width < 360 ? 12 : 17,
              onTap: onReschedule,
            ),
          ],
        ),
      ),
    );
  }
}

class _ClosedNotice extends StatelessWidget {
  const _ClosedNotice({required this.arena});

  final bool arena;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      key: const Key('conversation-closed'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
      decoration: BoxDecoration(
        color: colors.rodaControl,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Text(
        arena
            ? 'Canal encerrado: o vínculo com a arena acabou. O histórico '
                'fica aqui, mas não dá para mandar mensagens.'
            : 'Conversa encerrada: o histórico fica aqui, mas não dá para '
                'mandar mensagens.',
        textAlign: TextAlign.center,
        style:
            rodaSora(13.5, 19, FontWeight.w600, colors.rodaSoft, spacing: 0),
      ),
    );
  }
}

/// Bolhas enquanto a conversa não chega.
class _MessagesSkeleton extends StatelessWidget {
  const _MessagesSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Carregando a conversa',
        excludeSemantics: true,
        child: ListView(
          reverse: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final (mine, width, height) in const [
              (false, 220.0, 66.0),
              (true, 180.0, 44.0),
              (false, 260.0, 66.0),
            ])
              Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: NexaSkeleton(
                  width: width,
                  height: height,
                  margin: const EdgeInsets.only(top: 12),
                  radius: BorderRadius.circular(23),
                ),
              ),
          ],
        ),
      );
}
