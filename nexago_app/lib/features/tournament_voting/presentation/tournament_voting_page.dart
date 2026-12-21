import 'package:flutter/material.dart';

/// Votação do destaque de uma categoria (A2–A5 e o resultado R1).
///
/// Esqueleto da rota `destaque/:categoryId`: a Task 3 troca o corpo pelas
/// telas por estado (`votingScreenState`).
class TournamentVotingPage extends StatelessWidget {
  const TournamentVotingPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
  });

  final String tournamentId;
  final String categoryId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Votação do destaque')),
      body: const SizedBox.shrink(),
    );
  }
}
