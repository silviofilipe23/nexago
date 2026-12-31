import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_models.dart';
import 'credential_look.dart';
import 'credential_shirt.dart';

/// A minha camisa e, na dupla, a da outra pessoa, menor.
class CredentialKits extends StatelessWidget {
  const CredentialKits({
    super.key,
    required this.credential,
    required this.rules,
    required this.space,
  });

  final RegistrationCredential credential;
  final CredentialUniformRules rules;

  /// A altura que há para as camisas e os nomes embaixo delas.
  final double space;

  static const double _roomy = 230;
  static const double _regular = 200;
  static const double _least = 140;
  static const double _caption = 48;
  static const double _heightToWidth = 0.8;

  /// Quanto a camisa da outra pessoa mede perto da minha.
  static const double _otherPart = 0.69;
  static const double _myColumn = 178;
  static const double _otherColumn = 126;

  @override
  Widget build(BuildContext context) {
    final me = credential.me;
    if (me == null) return const SizedBox.shrink();
    final isDuo = credential.kind == CredentialKind.duo;
    final other = isDuo ? credential.others.firstOrNull : null;
    final hasSeat = isDuo && other == null && credential.openSeats > 0;
    final height = (space - _caption).clamp(
      _least,
      space - _caption >= _roomy && credential.kind != CredentialKind.team
          ? _roomy
          : _regular,
    );
    final width = height * _heightToWidth;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _Kit(person: me, rules: rules, width: width, column: _myColumn),
        if (other != null || hasSeat) ...[
          const SizedBox(width: 14),
          _Kit(
            person: other,
            rules: rules,
            width: width * _otherPart,
            column: _otherColumn,
            isMuted: true,
          ),
        ],
      ],
    );
  }
}

class _Kit extends StatelessWidget {
  const _Kit({
    required this.person,
    required this.rules,
    required this.width,
    required this.column,
    this.isMuted = false,
  });

  /// Nulo no lugar aberto.
  final CredentialPerson? person;
  final CredentialUniformRules rules;
  final double width;
  final double column;
  final bool isMuted;

  static const Color _support = Color(0xFF55555F);

  @override
  Widget build(BuildContext context) {
    final person = this.person;
    final isChosen = person?.hasUniform ?? false;
    final title = person?.label ?? 'Lugar aberto';
    final detail = person == null
        ? 'Quem entrar escolhe'
        : isChosen
        ? credentialSizes(person, rules)
        : 'Sem uniforme';
    return SizedBox(
      width: column,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CredentialShirt(
            width: width,
            label: _spoken(title, detail),
            hasShorts: rules.hasShorts,
            isEmpty: !isChosen,
            isMuted: isMuted,
            name: rules.hasName ? person?.uniform.jerseyName ?? '' : '',
            number: rules.hasNumber
                ? '${person?.uniform.jerseyNumber ?? ''}'
                : '',
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(child: _caption(title, detail)),
        ],
      ),
    );
  }

  Widget _caption(String title, String detail) => Column(
    spacing: 1,
    children: [
      Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: CredentialLook.sora(
          14,
          color: CredentialLook.ink,
          spacing: -0.3,
          line: 18,
        ),
      ),
      if (detail.isNotEmpty)
        Text(
          detail,
          textAlign: TextAlign.center,
          style: CredentialLook.sora(
            12.5,
            weight: FontWeight.w600,
            color: _support,
            line: 17,
          ),
        ),
    ],
  );

  String _spoken(String title, String detail) {
    final person = this.person;
    if (person == null) return '$title. $detail';
    if (!person.hasUniform) return 'Uniforme de $title ainda não escolhido';
    final uniform = person.uniform;
    final name = uniform.jerseyName?.trim() ?? '';
    return [
      'Uniforme de $title',
      if (detail.isNotEmpty) detail,
      if (rules.hasNumber && uniform.jerseyNumber != null)
        'número ${uniform.jerseyNumber}',
      if (rules.hasName && name.isNotEmpty) 'nome $name',
    ].join(', ');
  }
}
