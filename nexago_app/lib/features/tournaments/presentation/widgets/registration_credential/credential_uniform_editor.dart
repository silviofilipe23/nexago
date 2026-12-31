import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_models.dart';
import '../../../domain/tournament_uniform_selection.dart';
import 'credential_atoms.dart';
import 'credential_back_controls.dart';
import 'credential_icon.dart';
import 'credential_look.dart';
import 'credential_shirt.dart';
import 'credential_size_picker.dart';

/// Os números que a camisa aceita, os mesmos da inscrição.
const int _minNumber = 1;
const int _maxNumber = 99;

/// Quanto cabe na camisa sem encolher demais.
const int _maxName = 18;

/// O uniforme de quem está com o aparelho: só o que a categoria pede.
class CredentialUniformEditor extends StatefulWidget {
  const CredentialUniformEditor({
    super.key,
    required this.person,
    required this.rules,
    required this.isBusy,
    required this.onSave,
  });

  final CredentialPerson person;
  final CredentialUniformRules rules;
  final bool isBusy;
  final ValueChanged<TournamentUniformSelection> onSave;

  @override
  State<CredentialUniformEditor> createState() =>
      _CredentialUniformEditorState();
}

class _CredentialUniformEditorState extends State<CredentialUniformEditor> {
  late final TextEditingController _number;
  late final TextEditingController _name;
  String? _shirt;
  String? _shorts;
  String? _error;

  CredentialUniformRules get _rules => widget.rules;

  @override
  void initState() {
    super.initState();
    final current = widget.person.uniform;
    _number = TextEditingController(text: '${current.jerseyNumber ?? ''}')
      ..addListener(_edited);
    _name = TextEditingController(
      text: current.jerseyName?.trim().toUpperCase() ?? '',
    )..addListener(_edited);
    _shirt = _known(current.sizeTop, _rules.shirtSizes);
    _shorts = _known(current.sizeShorts, _rules.shortsSizes);
  }

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Um tamanho que a categoria não oferece mais precisa ser escolhido de novo.
  static String? _known(String? size, List<String> options) {
    final value = size?.trim();
    return options.contains(value) ? value : null;
  }

  void _edited() => setState(() => _error = null);

  void _pick(VoidCallback change) => setState(() {
    change();
    _error = null;
  });

  /// Depois do último volta ao primeiro. Vazio começa numa das pontas.
  void _step(int by) {
    final current = int.tryParse(_number.text) ?? 0;
    final next = current + by;
    final value = next > _maxNumber
        ? _minNumber
        : next < _minNumber
        ? _maxNumber
        : next;
    _number.text = '$value';
  }

  TournamentUniformSelection get _draft => TournamentUniformSelection(
    sizeTop: _shirt,
    sizeShorts: _rules.hasShorts ? _shorts : null,
    jerseyNumber: _rules.hasNumber ? int.tryParse(_number.text) : null,
    jerseyName: _rules.hasName ? _name.text.trim() : null,
  );

  /// As mesmas exigências de `validateUniformSelection`, sobre as regras da
  /// credencial.
  String? _problem(TournamentUniformSelection draft) {
    if (draft.sizeTop == null) return 'Escolha o tamanho da camisa';
    if (_rules.hasShorts && draft.sizeShorts == null) {
      return 'Escolha o tamanho do short';
    }
    final number = draft.jerseyNumber ?? 0;
    if (_rules.hasNumber && (number < _minNumber || number > _maxNumber)) {
      return 'Escolha um número de 1 a 99';
    }
    if (_rules.hasName && (draft.jerseyName ?? '').isEmpty) {
      return 'Escreva o nome para a camisa';
    }
    return null;
  }

  void _save() {
    FocusManager.instance.primaryFocus?.unfocus();
    final draft = _draft;
    final problem = _problem(draft);
    setState(() => _error = problem);
    if (problem == null) widget.onSave(draft);
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: widget.isBusy,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: Center(child: _preview())),
        const SizedBox(height: 14),
        CredentialSizePicker(
          title: 'Camisa',
          options: _rules.shirtSizes,
          value: _shirt,
          onPick: (size) => _pick(() => _shirt = size),
        ),
        if (_rules.hasShorts) ...[
          const SizedBox(height: 14),
          CredentialSizePicker(
            title: 'Short',
            options: _rules.shortsSizes,
            value: _shorts,
            onPick: (size) => _pick(() => _shorts = size),
          ),
        ],
        if (_error case final error?) _ErrorText(error),
        SizedBox(height: _error == null ? 18 : 10),
        CredentialWideButton(
          label: widget.isBusy ? 'Salvando' : 'Salvar uniforme',
          isBusy: widget.isBusy,
          onTap: _save,
        ),
      ],
    ),
  );

  Widget _preview() {
    final shirt = CredentialShirt(
      width: 160,
      label: 'Prévia do seu uniforme',
      hasShorts: _rules.hasShorts,
      isEmpty: _draft.isEmpty,
      name: _rules.hasName ? _name.text : '',
      number: _rules.hasNumber ? _number.text : '',
    );
    if (!_rules.hasNumber && !_rules.hasName) return shirt;
    return Row(
      children: [
        SizedBox(width: 164, child: Center(child: shirt)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_rules.hasNumber) ..._numberField(),
              if (_rules.hasNumber && _rules.hasName)
                const SizedBox(height: 14),
              if (_rules.hasName) ..._nameField(),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _numberField() => [
    const CredentialFieldLabel('Número'),
    const SizedBox(height: 5),
    CredentialField(
      controller: _number,
      label: 'Número da camisa, de 1 a 99',
      isEnabled: !widget.isBusy,
      isWord: true,
      keyboard: TextInputType.number,
      action: _rules.hasName ? TextInputAction.next : TextInputAction.done,
      formatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter('$_maxNumber'.length),
      ],
      align: TextAlign.center,
      padding: const EdgeInsets.symmetric(vertical: 12),
      style: CredentialLook.sora(
        22,
        weight: FontWeight.w800,
        color: CredentialLook.ink,
        spacing: -0.6,
        line: 26,
        hasFigures: true,
      ),
      before: _StepButton(
        label: 'Diminuir o número',
        glyph: CredentialGlyph.minus,
        onTap: () => _step(-1),
      ),
      after: _StepButton(
        label: 'Aumentar o número',
        glyph: CredentialGlyph.plus,
        onTap: () => _step(1),
      ),
    ),
  ];

  List<Widget> _nameField() => [
    const CredentialFieldLabel('Nome na camisa'),
    const SizedBox(height: 5),
    CredentialField(
      controller: _name,
      label: 'Nome na camisa',
      hint: 'Seu nome',
      isEnabled: !widget.isBusy,
      isWord: true,
      capitalization: TextCapitalization.characters,
      action: TextInputAction.done,
      formatters: [
        TextInputFormatter.withFunction(
          (_, value) => value.copyWith(text: value.text.toUpperCase()),
        ),
        FilteringTextInputFormatter.singleLineFormatter,
        LengthLimitingTextInputFormatter(_maxName),
      ],
      style: CredentialLook.sora(16, color: CredentialLook.ink, line: 20),
    ),
  ];
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.label,
    required this.glyph,
    required this.onTap,
  });

  final String label;
  final CredentialGlyph glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CredentialPressable(
    label: label,
    onTap: onTap,
    child: SizedBox(
      width: CredentialLook.minTarget,
      height: 50,
      child: Center(
        child: CredentialIcon(
          glyph,
          size: 20,
          color: CredentialLook.ink,
          stroke: 2.6,
        ),
      ),
    ),
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: CredentialLook.sora(
          13.5,
          color: CredentialLook.danger,
          line: 18,
        ),
      ),
    ),
  );
}
