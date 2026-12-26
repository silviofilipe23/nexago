import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../organizer/domain/tournament_staff/my_tournament_staff_providers.dart';
import '../../../domain/my_tournaments_agenda.dart';
import '../../../domain/my_tournaments_models.dart';
import 'my_tournaments_style.dart';

/// O que o atleta escolheu na folha de uma inscrição.
enum MyTournamentsSheetResult { open, cancel }

/// Folha de ações da inscrição. Com [confirmCancel] ela já abre na
/// confirmação (quem deslizou a linha e tocou em "Cancelar").
Future<MyTournamentsSheetResult?> showMyTournamentsActionsSheet(
  BuildContext context, {
  required MyTournamentEnrollment enrollment,
  bool confirmCancel = false,
}) => _showSheet(
  context,
  _ActionsSheet(enrollment: enrollment, startConfirming: confirmCancel),
);

/// Escolha entre os torneios que o atleta opera, quando há mais de um.
Future<MyTournamentStaffEntry?> showMyTournamentsStaffSheet(
  BuildContext context, {
  required List<MyTournamentStaffEntry> entries,
}) => _showSheet(context, _StaffSheet(entries: entries));

Future<T?> _showSheet<T>(BuildContext context, Widget child) {
  final colors = context.themeColors;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.mtSheet,
    barrierColor: AppColors.canvas.withValues(alpha: 0.66),
    clipBehavior: Clip.antiAlias,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (_) => MediaQuery.withClampedTextScaling(
      maxScaleFactor: MyTournamentsMetrics.maxTextScale,
      child: child,
    ),
  );
}

/// Alça, título, fechar e o conteúdo rolável.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, bottom < 20 ? 24 : bottom + 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: ShapeDecoration(
                color: colors.onSurface.withValues(alpha: 0.28),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9, right: 12),
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: myTournamentsSora(
                        24,
                        30,
                        FontWeight.w800,
                        colors.onSurface,
                        spacing: -0.55,
                      ),
                    ),
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(6, 0),
                child: MyTournamentsRoundButton(
                  icon: Icons.close_rounded,
                  label: 'Fechar',
                  color: colors.onSurface,
                  background: colors.mtSoft,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

class _ActionsSheet extends StatefulWidget {
  const _ActionsSheet({
    required this.enrollment,
    required this.startConfirming,
  });

  final MyTournamentEnrollment enrollment;
  final bool startConfirming;

  @override
  State<_ActionsSheet> createState() => _ActionsSheetState();
}

class _ActionsSheetState extends State<_ActionsSheet> {
  late bool _confirming = widget.startConfirming;

  void _close(MyTournamentsSheetResult result) =>
      Navigator.of(context).pop(result);

  @override
  Widget build(BuildContext context) {
    final e = widget.enrollment;
    final frame = _confirming
        ? _SheetFrame(
            key: const ValueKey('confirm'),
            title: 'Cancelar inscrição?',
            children: _confirmation(e),
          )
        : _SheetFrame(
            key: const ValueKey('actions'),
            title: e.displayName,
            children: _actions(e),
          );
    final motion = myTournamentsMotion(context, 420);
    // Com duração zero o AnimatedSize se invalida no próprio layout.
    if (motion == Duration.zero) return frame;
    return AnimatedSize(
      duration: motion,
      curve: MyTournamentsMetrics.ease,
      alignment: Alignment.topCenter,
      child: frame,
    );
  }

  List<Widget> _actions(MyTournamentEnrollment e) {
    final colors = context.themeColors;
    final details = [
      [
        myTournamentDateLabel(e),
        myTournamentCategory(e),
      ].where((t) => t.isNotEmpty).join(', '),
      myTournamentPlace(e),
      e.registration.teamName?.trim() ?? '',
      myTournamentStatusOf(e).label,
    ].where((t) => t.isNotEmpty).join('\n');
    return [
      const SizedBox(height: 6),
      Text(
        details,
        style: myTournamentsSora(
          15,
          23,
          FontWeight.w400,
          colors.onSurface.withValues(alpha: 0.8),
        ),
      ),
      const SizedBox(height: 14),
      _SheetAction(
        icon: Icons.emoji_events_outlined,
        label: 'Ver torneio',
        color: colors.onSurface,
        onTap: () => _close(MyTournamentsSheetResult.open),
      ),
      if (e.canCancelRegistration)
        _SheetAction(
          icon: Icons.highlight_off_rounded,
          label: 'Cancelar inscrição',
          color: colors.live,
          onTap: () => setState(() => _confirming = true),
        ),
    ];
  }

  List<Widget> _confirmation(MyTournamentEnrollment e) {
    final colors = context.themeColors;
    return [
      const SizedBox(height: 8),
      Text(
        'Sua vaga em ${e.displayName} será liberada e outro atleta poderá '
        'se inscrever nesta categoria.',
        style: myTournamentsSora(
          16,
          24,
          FontWeight.w400,
          colors.onSurface.withValues(alpha: 0.8),
        ),
      ),
      const SizedBox(height: 22),
      MyTournamentsPill(
        key: const Key('my-tournaments-confirm-cancel'),
        label: 'Cancelar inscrição',
        onTap: () => _close(MyTournamentsSheetResult.cancel),
        background: AppColors.live,
        foreground: colors.black,
      ),
      const SizedBox(height: 8),
      MyTournamentsPill(
        label: 'Voltar',
        weight: FontWeight.w700,
        onTap: () => Navigator.of(context).pop(),
        background: colors.mtSoft,
        foreground: colors.onSurface,
      ),
    ];
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MyTournamentsPressable(
      onTap: onTap,
      label: label,
      pressedScale: 0.98,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Row(
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: myTournamentsSora(
                  17,
                  24,
                  FontWeight.w700,
                  color,
                  spacing: -0.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaffSheet extends StatelessWidget {
  const _StaffSheet({required this.entries});

  final List<MyTournamentStaffEntry> entries;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return _SheetFrame(
      title: 'Torneios que eu opero',
      children: [
        const SizedBox(height: 6),
        for (final entry in entries)
          MyTournamentsPressable(
            onTap: () => Navigator.of(context).pop(entry),
            pressedScale: 0.98,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 66),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MyTournamentsName(
                          entry.tournamentName.isEmpty
                              ? 'Torneio'
                              : entry.tournamentName,
                          sizes: const [16, 14],
                          style: (size) => myTournamentsSora(
                            size,
                            size * 1.375,
                            FontWeight.w700,
                            colors.onSurface,
                            spacing: -0.25,
                          ),
                        ),
                        Text(
                          myTournamentStaffMeta(entry),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: myTournamentsSora(
                            13,
                            19,
                            FontWeight.w400,
                            colors.mtSheetMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: colors.mtSheetMuted),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// "Dom 24 jan, Mesário".
String myTournamentStaffMeta(MyTournamentStaffEntry entry) => [
  if (entry.startAt case final at?) myTournamentDayLabel(at),
  entry.role.label,
].join(', ');
