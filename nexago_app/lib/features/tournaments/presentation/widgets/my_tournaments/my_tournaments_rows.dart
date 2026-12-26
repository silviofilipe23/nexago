import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../../../domain/my_tournaments_agenda.dart';
import '../../../domain/my_tournaments_logic.dart';
import '../../../domain/my_tournaments_models.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_listing_status.dart';
import 'my_tournaments_style.dart';

const double _dateColumn = 45;

class MyTournamentsSectionTitle extends StatelessWidget {
  const MyTournamentsSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: myTournamentsSora(
          20,
          26,
          FontWeight.w800,
          context.themeColors.onSurface,
          spacing: -0.4,
        ),
      ),
    ),
  );
}

/// Dia grande e mês, em mono. Sem data, um calendário.
class _DateBlock extends StatelessWidget {
  const _DateBlock(this.date);

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final day = date;
    if (day == null) {
      return SizedBox(
        width: _dateColumn,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Icon(
            Icons.event_outlined,
            size: 26,
            color: colors.onSurfaceMuted,
          ),
        ),
      );
    }
    return SizedBox(
      width: _dateColumn,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${day.day}',
              style: myTournamentsMono(
                27,
                30,
                FontWeight.w800,
                colors.onSurface,
                spacing: -0.9,
              ),
            ),
            Text(
              myTournamentMonth(day),
              style: myTournamentsMono(
                13,
                17,
                FontWeight.w600,
                colors.onSurfaceMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

DateTime? _localDay(DateTime? instant) =>
    instant == null ? null : tournamentEventDateLocal(instant);

Text _line(
  String text,
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = -0.15,
}) => Text(
  text,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: myTournamentsSora(size, line, weight, color, spacing: spacing),
);

TextStyle _nameStyle(double size, Color color) =>
    myTournamentsSora(size, size * 1.4, FontWeight.w700, color, spacing: -0.35);

const _nameSizes = [15.0, 13.5, 12.0];

Widget _name(String text, Color color) => MyTournamentsName(
  text,
  sizes: _nameSizes,
  style: (size) => _nameStyle(size, color),
);

/// Uma inscrição em andamento. Desliza para a esquerda quando dá para
/// cancelar; os três pontos levam ao mesmo lugar.
class MyTournamentsRegistrationRow extends StatefulWidget {
  const MyTournamentsRegistrationRow({
    super.key,
    required this.enrollment,
    required this.openRow,
    required this.onOpen,
    required this.onMore,
    this.onAction,
    this.onCancel,
    this.busy = false,
  });

  final MyTournamentEnrollment enrollment;

  /// Inscrição com o "Cancelar" à mostra: uma linha por vez.
  final ValueNotifier<String?> openRow;
  final VoidCallback onOpen;
  final VoidCallback onMore;

  /// Botão da pendência; `null` fora de "Precisa de você".
  final VoidCallback? onAction;

  /// `null` quando a inscrição não pode ser cancelada pelo atleta.
  final VoidCallback? onCancel;

  /// Cancelamento em curso no servidor.
  final bool busy;

  @override
  State<MyTournamentsRegistrationRow> createState() =>
      _MyTournamentsRegistrationRowState();
}

class _MyTournamentsRegistrationRowState
    extends State<MyTournamentsRegistrationRow>
    with SingleTickerProviderStateMixin {
  static const double _reveal = 108;

  /// Quanto a linha está puxada, em px (0 a [_reveal], com folga elástica).
  late final AnimationController _pull = AnimationController.unbounded(
    vsync: this,
  );
  double _drag = 0;

  String get _id => widget.enrollment.registration.registrationId;
  bool get _isOpen => widget.openRow.value == _id;

  @override
  void initState() {
    super.initState();
    widget.openRow.addListener(_followOpenRow);
  }

  @override
  void didUpdateWidget(MyTournamentsRegistrationRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.openRow != widget.openRow) {
      oldWidget.openRow.removeListener(_followOpenRow);
      widget.openRow.addListener(_followOpenRow);
    }
    if (widget.onCancel == null) _pull.value = 0;
  }

  @override
  void dispose() {
    widget.openRow.removeListener(_followOpenRow);
    _pull.dispose();
    super.dispose();
  }

  void _followOpenRow() => _settle(_isOpen);

  void _settle(bool open) {
    final target = open ? _reveal : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pull.value = target;
      return;
    }
    _pull.animateTo(
      target,
      duration: const Duration(milliseconds: 440),
      curve: MyTournamentsMetrics.spring,
    );
  }

  void _onDragStart(DragStartDetails _) {
    _pull.stop();
    _drag = _pull.value;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _drag -= details.primaryDelta ?? 0;
    _pull.value = _drag < 0
        ? _drag * 0.18
        : _drag > _reveal
        ? _reveal + (_drag - _reveal) * 0.35
        : _drag;
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = -(details.primaryVelocity ?? 0);
    final open = _isOpen
        ? _drag > _reveal - 24 && velocity > -300
        : _drag > _reveal / 2 || (velocity > 400 && _drag > 16);
    if (open != _isOpen) {
      widget.openRow.value = open ? _id : null;
    } else {
      _settle(open);
    }
  }

  void _tap(VoidCallback action) {
    if (widget.openRow.value != null) {
      widget.openRow.value = null;
      return;
    }
    action();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final e = widget.enrollment;
    final canCancel = widget.onCancel != null && !widget.busy;
    final row = AnimatedOpacity(
      opacity: widget.busy ? 0.4 : 1,
      duration: myTournamentsMotion(context, 200),
      child: IgnorePointer(ignoring: widget.busy, child: _content(colors)),
    );
    if (!canCancel) return row;

    return Semantics(
      container: true,
      child: GestureDetector(
        onHorizontalDragStart: _onDragStart,
        onHorizontalDragUpdate: _onDragUpdate,
        onHorizontalDragEnd: _onDragEnd,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _pull,
            child: ColoredBox(color: colors.canvas, child: row),
            builder: (context, child) => Stack(
              children: [
                if (_pull.value > 0.5)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: _pull.value,
                    child: Semantics(
                      button: true,
                      label: 'Cancelar inscrição em ${e.displayName}',
                      excludeSemantics: true,
                      onTap: widget.onCancel,
                      child: GestureDetector(
                        key: Key('my-tournaments-swipe-cancel-$_id'),
                        onTap: () {
                          widget.openRow.value = null;
                          widget.onCancel?.call();
                        },
                        child: Container(
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.live,
                            borderRadius: BorderRadius.horizontal(
                              left: Radius.circular(24),
                            ),
                          ),
                          child: Text(
                            'Cancelar',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.clip,
                            style: myTournamentsSora(
                              14,
                              20,
                              FontWeight.w800,
                              AppColors.black,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(-_pull.value, 0),
                  child: child,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(AppThemeColors colors) {
    final e = widget.enrollment;
    final registration = e.registration;
    final need = myTournamentNeedOf(registration);
    final status = myTournamentStatusOf(e);
    final place = myTournamentPlace(e);

    final action = widget.onAction == null
        ? null
        : switch (need) {
            MyTournamentNeed.payment => (
              label: 'Pagar',
              spoken: 'Pagar inscrição em ${e.displayName}',
              primary: true,
            ),
            MyTournamentNeed.partner =>
              myTournamentIsTeam(registration)
                  ? (
                      label: 'Ver equipe',
                      spoken: 'Ver equipe em ${e.displayName}',
                      primary: false,
                    )
                  : (
                      label: 'Ver dupla',
                      spoken: 'Ver dupla em ${e.displayName}',
                      primary: false,
                    ),
            MyTournamentNeed.none => null,
          };

    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _name(e.displayName, colors.onSurface),
        if (place.isNotEmpty)
          _line(place, 13, 19, FontWeight.w400, colors.onSurfaceMuted),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.mtTone(status.tone),
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: _line(
                status.label,
                13,
                19,
                FontWeight.w600,
                colors.onSurface,
                spacing: -0.2,
              ),
            ),
          ],
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        Widget? button;
        if (action != null) {
          button = MyTournamentsPill(
            key: Key('my-tournaments-action-${registration.registrationId}'),
            label: action.label,
            semanticLabel: action.spoken,
            onTap: () => _tap(widget.onAction!),
            background: action.primary ? colors.onSurface : colors.mtSoft,
            foreground: action.primary ? colors.canvas : colors.onSurface,
            height: 48,
            fontSize: 14,
            padding: 14,
          );
        }
        // Nome e situação precisam de uns 150 px, e o nome inteiro em duas
        // linhas; sem isso, o botão desce.
        final beside = constraints.maxWidth - 20 - _dateColumn - 104 - 52;
        final stacked =
            button != null &&
            (beside < scaler.scale(150) ||
                !myTournamentsFitName(
                  e.displayName,
                  scaler,
                  maxWidth: beside,
                  sizes: const [15, 13.5],
                  style: (size) => _nameStyle(size, colors.onSurface),
                ).whole);
        return MyTournamentsPressable(
          onTap: () => _tap(widget.onOpen),
          pressedScale: 0.975,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 80),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 4, 8),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: _DateBlock(_localDay(myTournamentStart(e))),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        texts,
                        if (stacked)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: button,
                          ),
                      ],
                    ),
                  ),
                  if (button != null && !stacked)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 76),
                        child: button,
                      ),
                    ),
                  MyTournamentsRoundButton(
                    key: Key(
                      'my-tournaments-more-${registration.registrationId}',
                    ),
                    icon: Icons.more_vert_rounded,
                    label: 'Mais ações de ${e.displayName}',
                    color: colors.onSurface,
                    onTap: () => _tap(widget.onMore),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Um torneio encerrado. A medalha só aparece com pódio registrado.
class MyTournamentsHistoryRow extends StatelessWidget {
  const MyTournamentsHistoryRow({
    super.key,
    required this.enrollment,
    required this.onOpen,
    this.place,
  });

  final MyTournamentEnrollment enrollment;
  final VoidCallback onOpen;

  /// 1 a 3; `null` sem pódio.
  final int? place;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final place = this.place;
    final champion = place == 1;
    final meta = [
      myTournamentPastDateLabel(enrollment),
      myTournamentCategory(enrollment),
      if (enrollment.registration.tournamentIsCancelled) 'cancelado',
    ].where((t) => t.isNotEmpty).join(', ');
    final medalInk = champion ? colors.black : colors.onSurface;

    return MyTournamentsPressable(
      onTap: onOpen,
      pressedScale: 0.975,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 86),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: champion ? MyTournamentsTokens.gold : colors.mtSheet,
                  ),
                  child: place == null
                      ? Icon(
                          Icons.emoji_events_outlined,
                          size: 24,
                          color: colors.onSurfaceMuted,
                        )
                      : Text.rich(
                          TextSpan(
                            text: '$place',
                            style: myTournamentsMono(
                              23,
                              28,
                              FontWeight.w800,
                              medalInk,
                            ),
                            children: [
                              TextSpan(
                                text: 'º',
                                style: myTournamentsSora(
                                  20,
                                  28,
                                  FontWeight.w700,
                                  medalInk,
                                ),
                              ),
                            ],
                          ),
                          textScaler: TextScaler.noScaling,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (place != null)
                      _line(
                        myTournamentPlaceLabel(place),
                        17,
                        23,
                        FontWeight.w800,
                        colors.onSurface,
                        spacing: -0.35,
                      ),
                    _name(enrollment.displayName, colors.onSurface),
                    if (meta.isNotEmpty)
                      _line(
                        meta,
                        13,
                        19,
                        FontWeight.w400,
                        colors.onSurfaceMuted,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Torneio com inscrição aberta, sugerido a quem não tem nada marcado.
class MyTournamentsSuggestionRow extends StatelessWidget {
  const MyTournamentsSuggestionRow({
    super.key,
    required this.tournament,
    required this.onOpen,
  });

  final DiscoveryTournament tournament;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final place = [
      tournament.location.trim(),
      tournament.city.trim(),
    ].where((p) => p.isNotEmpty).join(', ');
    return MyTournamentsPressable(
      onTap: onOpen,
      pressedScale: 0.975,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 80),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 17, 8),
          child: Row(
            children: [
              ExcludeSemantics(
                child: _DateBlock(_localDay(tournament.startDate)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _name(tournament.name, colors.onSurface),
                    if (place.isNotEmpty)
                      _line(
                        place,
                        13,
                        19,
                        FontWeight.w400,
                        colors.onSurfaceMuted,
                      ),
                    _line(
                      openTournamentSpotsPriceLabel(
                        tournament,
                      ).replaceFirst('• ', '').replaceAll(' • ', ', '),
                      13,
                      19,
                      FontWeight.w600,
                      colors.onSurface,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Torneios que eu opero": discreta, no fim da lista.
class MyTournamentsStaffRow extends StatelessWidget {
  const MyTournamentsStaffRow({
    super.key,
    required this.subtitle,
    required this.onTap,
  });

  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MyTournamentsPressable(
      onTap: onTap,
      pressedScale: 0.975,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 17, 8),
          child: Row(
            children: [
              SizedBox(
                width: _dateColumn,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    Icons.assignment_outlined,
                    size: 26,
                    color: colors.squad,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _line(
                      'Torneios que eu opero',
                      14,
                      20,
                      FontWeight.w700,
                      colors.onSurface,
                      spacing: -0.25,
                    ),
                    _line(
                      subtitle,
                      13,
                      19,
                      FontWeight.w400,
                      colors.onSurfaceMuted,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Recado na lista, com ação opcional: agenda livre, busca sem resultado,
/// histórico vazio, erro.
class MyTournamentsNote extends StatelessWidget {
  const MyTournamentsNote({
    super.key,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: myTournamentsSora(
              22,
              29,
              FontWeight.w700,
              colors.onSurface,
              spacing: -0.45,
            ),
          ),
          if (body case final body?) ...[
            const SizedBox(height: 8),
            Text(
              body,
              style: myTournamentsSora(
                15,
                22,
                FontWeight.w400,
                colors.onSurfaceMuted,
              ),
            ),
          ],
          if (actionLabel case final label?) ...[
            const SizedBox(height: 18),
            MyTournamentsPill(
              label: label,
              onTap: onAction,
              background: colors.onSurface,
              foreground: colors.canvas,
              height: 52,
              fontSize: 15,
            ),
          ],
        ],
      ),
    );
  }
}

/// Linhas em pulso enquanto as inscrições não chegam.
class MyTournamentsRowsSkeleton extends StatelessWidget {
  const MyTournamentsRowsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const NexaSkeleton(width: 160, height: 20),
            for (final width in const [190.0, 150.0, 210.0])
              Padding(
                padding: const EdgeInsets.only(top: 26),
                child: Row(
                  children: [
                    const NexaSkeleton(width: 32, height: 40),
                    const SizedBox(width: 13),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NexaSkeleton(width: width, height: 14),
                          const SizedBox(height: 10),
                          const NexaSkeleton(width: 120, height: 14),
                        ],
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
