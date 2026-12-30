import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_atoms.dart';
import 'wallet_history_card.dart';
import 'wallet_look.dart';
import 'wallet_shape.dart';
import 'wallet_stamp.dart';

/// Sem aula marcada: um ingresso em branco. Quem já treinou vê a última aula;
/// quem está chegando, como a carteira funciona.
class WalletEmpty extends StatelessWidget {
  const WalletEmpty({
    super.key,
    required this.last,
    required this.professor,
    required this.onHistory,
    required this.onClearFilter,
  });

  /// A última aula que passou.
  final TrainingSession? last;

  /// Com filtro, quem não tem aula marcada.
  final String? professor;
  final VoidCallback onHistory;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
    final name = professor;
    final past = last;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              key: const Key('training-classes-empty'),
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (box.maxHeight > _roomy) const _GhostEdges(),
                _blank(name),
                ClipPath(
                  clipper: const WalletCutClipper(WalletCut.top),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
                    decoration: const BoxDecoration(gradient: WalletLook.paper),
                    child: name != null
                        ? WalletButton(
                            key: const Key('training-classes-clear-filter'),
                            label: 'Ver todas as aulas',
                            fill: WalletLook.ink,
                            ink: WalletLook.light,
                            height: 56,
                            onTap: onClearFilter,
                          )
                        : past == null
                        ? const _HowItWorks()
                        : _lastClass(past),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const double _roomy = 560;

  static Widget _blank(String? name) {
    final paper = WalletPaperLook.of(WalletPaper.arena);
    return ClipPath(
      clipper: const WalletCutClipper(WalletCut.bottom),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 252),
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
        decoration: BoxDecoration(gradient: paper.fill),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CustomPaint(
              painter: WalletDashedEdge(
                color: Color(0x6BFFE1BE),
                radius: 14,
                stroke: 1.2,
              ),
              child: SizedBox(width: 212, height: 64),
            ),
            const SizedBox(height: 24),
            Text(
              name == null
                  ? 'Nenhuma aula marcada.'
                  : 'Nenhuma aula marcada com $name.',
              style: ClassTicketText.sora(
                23,
                color: paper.ink,
                spacing: -0.6,
                line: 30,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'As aulas da sua turma e as particulares confirmadas aparecem '
              'aqui.',
              style: ClassTicketText.sora(
                15,
                weight: FontWeight.w500,
                color: paper.support,
                line: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lastClass(TrainingSession t) => Column(
    children: [
      Row(
        children: [
          const SizedBox(width: 8),
          Transform.rotate(
            angle: -0.16,
            child: WalletMarkIcon(walletMarkOf(t), size: 48),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Última aula',
                  style: ClassTicketText.sora(
                    13,
                    weight: FontWeight.w500,
                    color: WalletLook.canceled,
                    line: 18,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${walletDay(t.dateKey, '', withMonth: true)}'
                    ' · ${t.startTime}',
                    style: ClassTicketText.sora(
                      17,
                      color: WalletLook.ink,
                      spacing: -0.34,
                      line: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      WalletButton(
        key: const Key('training-classes-see-history'),
        label: 'Ver histórico',
        fill: WalletLook.ink,
        ink: WalletLook.light,
        height: 56,
        onTap: onHistory,
      ),
    ],
  );
}

/// As bordas de ingressos que ainda não existem.
class _GhostEdges extends StatelessWidget {
  const _GhostEdges();

  static const double _edge = 46;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _edge * 3,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 3; i > 0; i--)
          Positioned(
            left: 8.0 * i,
            right: 8.0 * i,
            top: _edge * (3 - i),
            height: _edge * i,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: _edge * i + WalletLook.radius * 2,
                maxHeight: _edge * i + WalletLook.radius * 2,
                child: CustomPaint(
                  painter: WalletDashedEdge(
                    color: context.themeColors.onSurface.withValues(
                      alpha: 0.32 - i * 0.05,
                    ),
                    stroke: 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _line(
        Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: WalletLook.stamp, width: 2),
          ),
          child: FittedBox(
            child: Text(
              'VOU',
              style: ClassTicketText.sora(
                12,
                weight: FontWeight.w800,
                color: WalletLook.stamp,
              ),
            ),
          ),
        ),
        const [(true, 'Vou'), (false, ' confirma sua presença.')],
      ),
      const SizedBox(height: 14),
      _line(
        Container(
          width: 44,
          height: 36,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: WalletLook.creditPaper,
            borderRadius: BorderRadius.circular(8),
          ),
          child: FittedBox(
            child: Text(
              '+1',
              style: ClassTicketText.sora(15, color: WalletLook.ink),
            ),
          ),
        ),
        const [
          (true, 'Não vou'),
          (false, ', avisado a tempo, vira crédito de reposição.'),
        ],
      ),
      const SizedBox(height: 14),
      _line(const WalletMarkIcon(WalletMark.present, size: 40), const [
        (false, 'Depois da aula, ela entra no '),
        (true, 'Histórico'),
        (false, '.'),
      ]),
    ],
  );

  static Widget _line(Widget icon, List<(bool, String)> parts) => Row(
    children: [
      const SizedBox(width: 4),
      SizedBox(width: 44, child: Center(child: icon)),
      const SizedBox(width: 14),
      Expanded(
        child: Text.rich(
          TextSpan(
            children: [
              for (final (isStrong, text) in parts)
                TextSpan(
                  text: text,
                  style: isStrong
                      ? const TextStyle(fontWeight: FontWeight.w700)
                      : null,
                ),
            ],
          ),
          style: ClassTicketText.sora(
            14,
            weight: FontWeight.w500,
            color: WalletLook.ink,
            line: 20,
          ),
        ),
      ),
    ],
  );
}

/// Histórico sem nenhuma aula: a cartela com as casas em branco.
class WalletHistoryEmpty extends StatelessWidget {
  const WalletHistoryEmpty({super.key, required this.bottom});

  final double bottom;

  static const int _cells = 12;
  static const int _columns = 4;

  @override
  Widget build(BuildContext context) => ListView(
    key: const Key('training-classes-empty'),
    padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
    children: [
      WalletCardboard(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nenhuma aula nos últimos meses.',
                style: ClassTicketText.sora(
                  20,
                  color: WalletLook.ink,
                  spacing: -0.4,
                  line: 26,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Cada aula que passar ganha um carimbo aqui.',
                style: ClassTicketText.sora(
                  14,
                  weight: FontWeight.w500,
                  color: WalletLook.canceled,
                  line: 20,
                ),
              ),
              const SizedBox(height: 18),
              ExcludeSemantics(
                child: GridView.count(
                  crossAxisCount: _columns,
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (var i = 0; i < _cells; i++)
                      const Center(
                        child: CustomPaint(
                          painter: WalletDashedEdge(
                            color: Color(0x807A6A58),
                            radius: 20,
                          ),
                          child: SizedBox.square(dimension: 40),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// Enquanto as aulas não chegam: a pilha em cinza.
class WalletSkeleton extends StatelessWidget {
  const WalletSkeleton({super.key});

  static const double _edge = 44;
  static const int _edges = 4;
  static const double _stub = 118;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    Color tone(double alpha) => Color.alphaBlend(
      colors.onSurface.withValues(alpha: alpha),
      colors.canvas,
    );
    return Semantics(
      label: 'Carregando suas aulas',
      child: Padding(
        key: const Key('training-classes-loading'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: LayoutBuilder(
          builder: (context, box) {
            final shown = box.maxHeight > _edge * _edges + 260 ? _edges : 0;
            return Stack(
              children: [
                for (var i = shown; i > 0; i--)
                  Positioned(
                    left: 6.0 * i,
                    right: 6.0 * i,
                    top: _edge * (shown - i),
                    bottom: 0,
                    child: Container(
                      alignment: Alignment.topLeft,
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      decoration: BoxDecoration(
                        color: tone(0.12 - i * 0.02),
                        borderRadius: BorderRadius.circular(WalletLook.radius),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _bar(tone(0.2 - i * 0.02), 132, 16),
                          _bar(tone(0.17 - i * 0.02), 76, 20),
                        ],
                      ),
                    ),
                  ),
                Positioned.fill(
                  top: _edge * shown,
                  child: _front(
                    tone,
                    math.min(_stub, (box.maxHeight - _edge * shown) * 0.4),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static Widget _front(Color Function(double) tone, double stub) => Column(
    children: [
      Expanded(
        child: ClipPath(
          clipper: const WalletCutClipper(WalletCut.bottom),
          child: ColoredBox(
            color: tone(0.12),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: WalletLook.band,
                  child: ColoredBox(color: tone(0.17)),
                ),
                Positioned(left: 20, top: 58, child: _bar(tone(0.2), 120, 18)),
                Positioned(left: 20, top: 88, child: _bar(tone(0.2), 224, 64)),
                Positioned(
                  left: 20,
                  bottom: 24,
                  child: _bar(tone(0.2), 180, 18),
                ),
              ],
            ),
          ),
        ),
      ),
      SizedBox(
        height: stub,
        child: ClipPath(
          clipper: const WalletCutClipper(WalletCut.top),
          child: Container(
            color: tone(0.15),
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Expanded(child: _bar(tone(0.22), null, 52)),
                Expanded(child: _bar(tone(0.18), null, 52)),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  static Widget _bar(Color color, double? width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(height > 30 ? 12 : 5),
    ),
  );
}
