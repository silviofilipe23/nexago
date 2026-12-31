import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/registration_credential/credential_back.dart';
import 'credential_back_controls.dart';
import 'credential_look.dart';

/// Sair da inscrição: um pedido ao organizador, ou na hora se nada foi pago.
class CredentialCancelForm extends StatefulWidget {
  const CredentialCancelForm({
    super.key,
    required this.copy,
    required this.isBusy,
    required this.onSend,
    required this.onKeep,
  });

  final CredentialCancelCopy copy;
  final bool isBusy;

  /// Recebe o motivo; vazio quando a saída é direta.
  final ValueChanged<String> onSend;
  final VoidCallback onKeep;

  @override
  State<CredentialCancelForm> createState() => _CredentialCancelFormState();
}

class _CredentialCancelFormState extends State<CredentialCancelForm> {
  static const int _maxReason = 500;

  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _send(String reason) {
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onSend(reason);
  }

  @override
  Widget build(BuildContext context) =>
      widget.copy.isRequest ? _request() : _direct();

  Widget _request() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 14),
      if (widget.copy.hasRefund) ...[
        const _RefundNotice(),
        const SizedBox(height: 16),
      ],
      const CredentialFieldLabel('Motivo', px: 13.5),
      const SizedBox(height: 6),
      _reasonField(),
      const SizedBox(height: 12),
      _sendButton(),
      const SizedBox(height: 14),
      Text(
        widget.copy.message,
        style: CredentialLook.sora(
          13,
          weight: FontWeight.w500,
          color: CredentialLook.inkSupport,
          spacing: -0.15,
          line: 19,
        ),
      ),
    ],
  );

  Widget _reasonField() => CredentialField(
    controller: _reason,
    label: 'Motivo do cancelamento',
    hint: 'Conte o que aconteceu',
    height: 104,
    radius: 18,
    isMultiline: true,
    isEnabled: !widget.isBusy,
    capitalization: TextCapitalization.sentences,
    action: TextInputAction.done,
    formatters: [LengthLimitingTextInputFormatter(_maxReason)],
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    style: CredentialLook.sora(
      15,
      weight: FontWeight.w500,
      color: CredentialLook.ink,
      spacing: 0,
      line: 21,
    ),
  );

  Widget _sendButton() => ValueListenableBuilder(
    valueListenable: _reason,
    builder: (context, value, _) {
      final reason = value.text.trim();
      return CredentialWideButton(
        kind: CredentialWideKind.danger,
        isBusy: widget.isBusy,
        label: widget.isBusy
            ? 'Enviando'
            : reason.isEmpty
            ? 'Escreva o motivo para enviar'
            : widget.copy.button,
        onTap: reason.isEmpty ? null : () => _send(reason),
      );
    },
  );

  Widget _direct() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 22),
      Text(
        widget.copy.message,
        style: CredentialLook.sora(
          27,
          weight: FontWeight.w800,
          color: CredentialLook.ink,
          spacing: -1.1,
          line: 33,
        ),
      ),
      const SizedBox(height: 22),
      const Spacer(),
      CredentialWideButton(
        kind: CredentialWideKind.danger,
        isBusy: widget.isBusy,
        label: widget.isBusy ? 'Saindo' : widget.copy.button,
        onTap: () => _send(''),
      ),
      const SizedBox(height: 8),
      CredentialWideButton(
        kind: CredentialWideKind.outline,
        label: 'Manter',
        onTap: widget.isBusy ? null : widget.onKeep,
      ),
    ],
  );
}

class _RefundNotice extends StatelessWidget {
  const _RefundNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: CredentialLook.warningFill,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x2E7A5200)),
    ),
    child: Text(
      kCredentialRefundNotice,
      style: CredentialLook.sora(
        14.5,
        color: CredentialLook.ink,
        spacing: -0.3,
        line: 21,
      ),
    ),
  );
}
