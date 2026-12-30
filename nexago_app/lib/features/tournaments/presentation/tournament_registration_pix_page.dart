import 'package:flutter/material.dart';

import '../domain/tournament_registration_pix_args.dart';
import 'registration_wallet/registration_wallet_page.dart';

/// A rota `/inscricao/pix`, de quem volta para uma inscrição por link ou por
/// restauração. Abre a mesma carteira da rota de pagamento, no valor que a
/// rota trouxe.
class TournamentRegistrationPixPage extends StatelessWidget {
  const TournamentRegistrationPixPage({
    super.key,
    required this.args,
    this.categoryId,
  });

  final TournamentRegistrationPixArgs args;
  final String? categoryId;

  @override
  Widget build(BuildContext context) => RegistrationWalletPage(
    key: ValueKey(args.registrationId),
    args: args,
    categoryId: categoryId,
  );
}
