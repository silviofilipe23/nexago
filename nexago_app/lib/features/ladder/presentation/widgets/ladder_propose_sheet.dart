import 'package:flutter/material.dart';

import '../../../../core/time/nexago_event_timezone.dart';
import '../../domain/ladder_calendar.dart';
import '../../domain/ladder_labels.dart';
import 'ladder_sheet_frame.dart';

typedef LadderProposalInput = ({DateTime startsAt, String place});

const int _maxPlaceLength = 120;

/// "Propor data": dia e hora (no horário de Brasília) dentro da rodada e o
/// local. Devolve `null` se fechada sem enviar.
Future<LadderProposalInput?> showLadderProposeSheet(
  BuildContext context, {
  required LadderRoundWindow? window,
  required DateTime now,
}) =>
    showLadderSheet<LadderProposalInput>(
      context,
      (_) => _ProposeSheet(window: window, now: now),
    );

class _ProposeSheet extends StatefulWidget {
  const _ProposeSheet({required this.window, required this.now});

  final LadderRoundWindow? window;
  final DateTime now;

  @override
  State<_ProposeSheet> createState() => _ProposeSheetState();
}

class _ProposeSheetState extends State<_ProposeSheet> {
  final _place = TextEditingController();
  DateTime? _startsAt;
  String? _error;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final window = widget.window;
    final from = toNexagoEventLocal(
      window != null && window.startsAt.isAfter(widget.now)
          ? window.startsAt
          : widget.now,
    );
    final last = window == null
        ? from.add(const Duration(days: 21))
        : toNexagoEventLocal(
            window.endsAt.subtract(const Duration(minutes: 1)),
          );
    if (last.isBefore(from)) return;
    final current = _startsAt == null ? null : toNexagoEventLocal(_startsAt!);
    final first = DateTime(from.year, from.month, from.day);
    final date = await showDatePicker(
      context: context,
      initialDate: current ?? first,
      firstDate: first,
      lastDate: DateTime(last.year, last.month, last.day),
      helpText: 'Dia do jogo',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: current == null
          ? const TimeOfDay(hour: 19, minute: 0)
          : TimeOfDay.fromDateTime(current),
      helpText: 'Horário (de Brasília)',
    );
    if (time == null || !mounted) return;
    setState(() {
      _error = null;
      _startsAt = nexagoEventDateTime(
        year: date.year,
        month: date.month,
        day: date.day,
        hour: time.hour,
        minute: time.minute,
      );
    });
  }

  void _submit() {
    final startsAt = _startsAt;
    final window = widget.window;
    final error = startsAt == null
        ? 'Escolha o dia e a hora do jogo.'
        : !startsAt.isAfter(widget.now)
            ? 'Escolha uma data no futuro.'
            : window != null && !startsAt.isBefore(window.endsAt)
                ? 'A data precisa estar dentro da rodada.'
                : null;
    if (error != null || startsAt == null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop<LadderProposalInput>(
      context,
      (startsAt: startsAt, place: _place.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final startsAt = _startsAt;
    final window = widget.window;
    return LadderSheetFrame(
      title: 'Propor data',
      subtitle: window == null
          ? 'O grupo recebe a proposta e responde no app.'
          : 'Até ${ladderDeadlineDayLabel(window.endsAt)}. O grupo recebe a '
              'proposta e responde no app.',
      children: [
        ListTile(
          key: const Key('ladder-propose-when'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_rounded),
          title: Text(
            startsAt == null
                ? 'Escolher dia e hora'
                : ladderDateTimeLabel(startsAt),
          ),
          trailing: const Icon(Icons.edit_outlined, size: 18),
          onTap: _pick,
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('ladder-propose-place'),
          controller: _place,
          maxLength: _maxPlaceLength,
          decoration: const InputDecoration(
            labelText: 'Local (opcional)',
            hintText: 'Ex.: Arena Leste, quadra 2',
          ),
        ),
        if (_error != null) ...[
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        FilledButton(
          key: const Key('ladder-propose-submit'),
          onPressed: _submit,
          child: const Text('Enviar proposta'),
        ),
      ],
    );
  }
}
