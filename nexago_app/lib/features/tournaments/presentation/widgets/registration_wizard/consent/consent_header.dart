import 'package:flutter/material.dart';

import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import 'consent_look.dart';
import 'consent_top_bar.dart';

/// Sobre a capa: o torneio ao lado do voltar e o título da tela.
class ConsentHeader extends StatelessWidget {
  const ConsentHeader({
    super.key,
    required this.tournamentName,
    required this.details,
  });

  final String tournamentName;

  /// "16 e 17 jan · Dupla Feminina".
  final String details;

  /// Nome que não cabe numa linha fica menor.
  static const int _longName = 40;
  static const double _titleWidth = 264;

  /// O título já é enorme: cresce com a fonte do sistema só até aqui.
  static const double _maxTitleScale = 1.4;

  @override
  Widget build(BuildContext context) {
    final long = tournamentName.length > _longName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Container(
            constraints: const BoxConstraints(
              minHeight: ConsentTopBar.rowHeight,
            ),
            padding: const EdgeInsets.only(
              left: ConsentTopBar.rowHeight + 12,
              right: ConsentLook.looseInset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tournamentName,
                  style: SumulaType.sora(
                    long ? 14 : 17,
                    line: long ? 18 : 22,
                    weight: FontWeight.w700,
                    spacing: -0.3,
                    color: ConsentLook.onStage,
                  ),
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    details,
                    style: SumulaType.sora(
                      12,
                      line: 16,
                      color: ConsentLook.onStageMeta,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SizedBox(height: long ? 8 : 16),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTitleScale,
          child: Builder(
            builder: (context) => Container(
              padding: const EdgeInsets.only(left: ConsentLook.looseInset),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.textScalerOf(context).scale(_titleWidth),
              ),
              child: Semantics(
                header: true,
                child: Text(
                  'Como usamos seus dados',
                  style: SumulaType.sora(
                    35,
                    line: 38,
                    weight: FontWeight.w800,
                    spacing: -1.4,
                    color: ConsentLook.onStage,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
