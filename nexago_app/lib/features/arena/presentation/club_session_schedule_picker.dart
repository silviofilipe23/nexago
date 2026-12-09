import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/ui/app_snackbar.dart';

/// Vagas máximas de uma sessão (mesmo teto do servidor).
const int kMaxClubSessionCapacity = 500;

/// Data, horário e vagas escolhidos para abrir uma sessão do clubinho.
class ClubSessionSchedule {
  const ClubSessionSchedule({
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.capacity,
  });

  final DateTime date;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final int capacity;

  String get dateKey => clubDateKey(date);
  String get startLabel => clubFormatTime(startTime);
  String get endLabel => clubFormatTime(endTime);
}

TimeOfDay? clubParseTime(String hhmm) {
  final match = RegExp(r'^(\d{2}):(\d{2})').firstMatch(hhmm.trim());
  if (match == null) return null;
  return TimeOfDay(
    hour: int.parse(match.group(1)!),
    minute: int.parse(match.group(2)!),
  );
}

String clubFormatTime(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}';

String clubDateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Fluxo "abrir sessão": data (pulada com [fixedDate]) → início → fim → vagas.
/// Valida fim depois do início (fim 00:00 = meia-noite) e início no futuro,
/// as mesmas regras do servidor. `null` = o gestor desistiu ou errou.
Future<ClubSessionSchedule?> pickClubSessionSchedule(
  BuildContext context, {
  DateTime? fixedDate,
  required TimeOfDay initialStart,
  required TimeOfDay initialEnd,
  required int initialCapacity,
}) async {
  var date = fixedDate;
  if (date == null) {
    final now = DateTime.now();
    date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !context.mounted) return null;
  }

  final start = await showTimePicker(
    context: context,
    initialTime: initialStart,
    helpText: 'INÍCIO DA SESSÃO',
  );
  if (start == null || !context.mounted) return null;
  final end = await showTimePicker(
    context: context,
    initialTime: initialEnd,
    helpText: 'FIM DA SESSÃO',
  );
  if (end == null || !context.mounted) return null;

  final startMin = start.hour * 60 + start.minute;
  final endMin = end.hour * 60 + end.minute;
  if (!(endMin == 0 && startMin > 0) && endMin <= startMin) {
    showAppSnackBar(
      context,
      'O horário de fim precisa ser depois do início.',
      isError: true,
    );
    return null;
  }
  final startAt =
      DateTime(date.year, date.month, date.day, start.hour, start.minute);
  if (!startAt.isAfter(DateTime.now())) {
    showAppSnackBar(
      context,
      'O horário de início já passou — escolha um horário futuro.',
      isError: true,
    );
    return null;
  }

  final capacity = await showClubSessionCapacityDialog(
    context,
    initial: initialCapacity,
    message: 'Vale só para esta sessão — o clubinho segue com as vagas dele.',
  );
  if (capacity == null) return null;

  return ClubSessionSchedule(
    date: date,
    startTime: start,
    endTime: end,
    capacity: capacity,
  );
}

/// Pede as vagas de uma sessão (1–500, nunca abaixo de [minimum]).
Future<int?> showClubSessionCapacityDialog(
  BuildContext context, {
  required int initial,
  int minimum = 1,
  String title = 'Vagas desta sessão',
  String? message,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _CapacityDialog(
      initial: initial,
      minimum: minimum < 1 ? 1 : minimum,
      title: title,
      message: message,
    ),
  );
}

class _CapacityDialog extends StatefulWidget {
  const _CapacityDialog({
    required this.initial,
    required this.minimum,
    required this.title,
    this.message,
  });

  final int initial;
  final int minimum;
  final String title;
  final String? message;

  @override
  State<_CapacityDialog> createState() => _CapacityDialogState();
}

class _CapacityDialogState extends State<_CapacityDialog> {
  late final TextEditingController _controller = TextEditingController(
      text: widget.initial > 0 ? '${widget.initial}' : '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _value => int.tryParse(_controller.text.trim());

  String? get _error {
    final v = _value;
    if (v == null) return null;
    if (v < widget.minimum) {
      return widget.minimum > 1
          ? 'Já há ${widget.minimum} atleta(s) na lista — mínimo ${widget.minimum}.'
          : 'Mínimo 1 vaga.';
    }
    if (v > kMaxClubSessionCapacity) return 'Máximo $kMaxClubSessionCapacity.';
    return null;
  }

  bool get _valid => _value != null && _error == null;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.message != null) ...[
            Text(widget.message!),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Vagas',
              errorText: _error,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_valid) Navigator.pop(context, _value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _valid ? () => Navigator.pop(context, _value) : null,
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}
