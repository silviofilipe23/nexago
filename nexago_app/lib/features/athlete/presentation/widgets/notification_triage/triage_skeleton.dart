import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'triage_deck_geometry.dart';

/// O que vem aí: o título, o baralho com duas abas e as linhas de Novidades.
class TriageSkeleton extends StatelessWidget {
  const TriageSkeleton({super.key, required this.horizontalInset});

  /// Margem extra de cada lado (tablet), somada à da tela.
  final double horizontalInset;

  static const _cardRadius = BorderRadius.all(
    Radius.circular(kTriageDeckCardRadius),
  );
  static const _tabRadius = BorderRadius.vertical(
    top: Radius.circular(kTriageDeckCardRadius),
  );
  static const int _rowCount = 5;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando',
    child: ExcludeSemantics(
      // Lista sem rolagem: em tela baixa corta em vez de estourar.
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: kTriageDeckInset + horizontalInset,
        ),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: NexaSkeleton(
              width: 140,
              height: 24,
              margin: EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const NexaSkeleton(
            height: 28,
            radius: _tabRadius,
            margin: EdgeInsets.fromLTRB(16, 4, 16, 4),
          ),
          const NexaSkeleton(
            height: 28,
            radius: _tabRadius,
            margin: EdgeInsets.fromLTRB(8, 0, 8, 4),
          ),
          const NexaSkeleton(height: 246, radius: _cardRadius),
          const Align(
            alignment: Alignment.centerLeft,
            child: NexaSkeleton(
              width: 104,
              height: 18,
              margin: EdgeInsets.only(top: 30, bottom: 14),
            ),
          ),
          for (var i = 0; i < _rowCount; i++) _Row(isWide: i.isEven),
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.isWide});

  /// Larguras alternadas: linhas iguais leem como tabela vazia.
  final bool isWide;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        const NexaSkeleton(width: 40, height: 40, radius: AppRadii.mdAll),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              FractionallySizedBox(
                widthFactor: isWide ? 0.6 : 0.45,
                child: const NexaSkeleton(
                  height: 13,
                  margin: EdgeInsets.only(top: 3),
                ),
              ),
              FractionallySizedBox(
                widthFactor: isWide ? 0.95 : 0.75,
                child: const NexaSkeleton(height: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
