import 'package:flutter/material.dart';

import '../registration_spot/registration_spot_view.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import 'partner_seat_foot.dart';
import 'partner_seat_list.dart';
import 'partner_seat_scaffold.dart';

/// Equipe ainda sem inscrição: ela precisa de nome antes de ter elenco.
class PartnerTeamNameView extends StatelessWidget {
  const PartnerTeamNameView({
    super.key,
    required this.tournament,
    required this.formatLabel,
    required this.controller,
    required this.isBusy,
    required this.onCreate,
    required this.onBack,
  });

  final SpotTournament tournament;

  /// "Quarteto".
  final String formatLabel;
  final TextEditingController controller;
  final bool isBusy;
  final VoidCallback onCreate;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => PartnerSeatScaffold(
    tournament: tournament,
    step: 'Elenco',
    onBack: isBusy ? null : onBack,
    body: (context, _) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          PartnerSeatNoteCard(
            title:
                'Categoria de ${formatLabel.toLowerCase()}: crie a equipe com '
                'um nome e convide os atletas depois.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: SpotLook.margin),
            child: TextField(
              controller: controller,
              enabled: !isBusy,
              textCapitalization: TextCapitalization.words,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: 'Nome da equipe',
                hintText: 'Ex.: $formatLabel Calango',
                counterText: '',
              ),
            ),
          ),
        ],
      ),
    ),
    footer: PartnerSeatAction(
      label: 'Criar equipe',
      glyph: SpotGlyph.forward,
      isBusy: isBusy,
      onTap: isBusy ? null : onCreate,
    ),
  );
}
