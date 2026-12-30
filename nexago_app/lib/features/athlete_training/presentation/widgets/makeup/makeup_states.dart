import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/dashed_rrect_painter.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/makeup_stack.dart';
import '../not_going/not_going_look.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';
import 'makeup_scroll.dart';
import 'makeup_voucher.dart';

/// Um cartão da pilha sem turma: enquanto carrega, vazio ou com falha.
class MakeupBlankCard extends StatelessWidget {
  const MakeupBlankCard({super.key, required this.title, this.detail});

  final String title;
  final String? detail;

  static const double _minHeight = 360;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final text = detail;
    return CustomPaint(
      foregroundPainter: NotGoingLook.edge(colors, radius: MakeupLook.radius),
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(MakeupLook.radius),
          gradient: MakeupLook.down(MakeupLook.plain(colors)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Headline(title),
                if (text != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    text,
                    style: ClassTicketText.sora(
                      17,
                      weight: FontWeight.w600,
                      color: NotGoingLook.support(colors),
                      line: 24,
                    ),
                  ),
                ],
                const SizedBox(height: 28),
              ],
            ),
            const _BlankDates(),
          ],
        ),
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ClassTicketText.sora(
      28,
      color: context.themeColors.onSurface,
      spacing: -0.98,
      line: 37,
    ),
  );
}

/// As datas que não existem.
class _BlankDates extends StatelessWidget {
  const _BlankDates();

  static const int _count = 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      spacing: 6,
      children: [
        for (var i = 0; i < _count; i++)
          Expanded(
            child: CustomPaint(
              painter: DashedRRectPainter(
                color: MakeupLook.dashed(colors, 0.22),
                radius: MakeupLook.dateRadius,
                strokeWidth: 1.5,
              ),
              child: SizedBox(
                height: 88,
                child: Center(
                  child: SizedBox(
                    width: 16,
                    height: 3,
                    child: ColoredBox(color: MakeupLook.dashed(colors, 0.3)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A pilha a caminho.
class MakeupLoadingPile extends StatelessWidget {
  const MakeupLoadingPile({super.key});

  static const List<double> _heights = [346, 70, 70];

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      label: 'Carregando as turmas',
      child: Column(
        children: [
          for (final (i, height) in _heights.indexed)
            Container(
              height: height,
              alignment: Alignment.center,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(MakeupLook.radius),
                gradient: MakeupLook.down(MakeupLook.plain(colors)),
              ),
              child: i == 0
                  ? const CircularProgressIndicator(color: AppColors.brand)
                  : null,
            ),
        ],
      ),
    );
  }
}

/// Sem crédito: mostra como se ganha um.
class MakeupNoCredit extends StatelessWidget {
  const MakeupNoCredit({super.key});

  static const double _note = 212;
  static const double _tail = 112;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      key: const Key('training-makeup-no-credit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: _how(context, colors)),
        const SizedBox(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Headline('Você não tem crédito de reposição.'),
              const SizedBox(height: 12),
              Text(
                'Avisando que não vai com antecedência, a aula perdida vira '
                'um crédito.',
                style: ClassTicketText.sora(
                  16,
                  weight: FontWeight.w500,
                  color: NotGoingLook.support(colors),
                  line: 24,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// "Avisou antes" → "+1 crédito". É um desenho: não cresce com a fonte.
  Widget _how(BuildContext context, AppThemeColors colors) =>
      MediaQuery.withNoTextScaling(
        child: SizedBox(
          height: _note + _tail,
          child: Stack(
            children: [
              Positioned.fill(top: _note - 48, child: _earned(colors)),
              Positioned(left: 0, right: 0, top: 0, child: _notice(colors)),
            ],
          ),
        ),
      );

  Widget _earned(AppThemeColors colors) {
    final tone = ClassTicketLook.credit(colors);
    return CustomPaint(
      foregroundPainter: DashedRRectPainter(
        color: tone,
        radius: MakeupLook.radius,
        strokeWidth: 2,
      ),
      child: Container(
        alignment: Alignment.bottomLeft,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(MakeupLook.radius),
          color: AppColors.invite.withValues(alpha: 0.1),
        ),
        child: Row(
          children: [
            Text('+1', style: MakeupLook.hour(64, tone).copyWith(height: 1)),
            const SizedBox(width: 24),
            Flexible(
              child: Text('crédito de\nreposição', style: _plain(18, 24, tone)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _notice(AppThemeColors colors) {
    final paper = MakeupPalette.of(MakeupLight.day);
    return Container(
      height: _note,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MakeupLook.radius),
        gradient: MakeupLook.down(paper.fill),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            offset: Offset(0, 10),
            blurRadius: 24,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const ShapeDecoration(
              shape: StadiumBorder(),
              color: MakeupLook.ink,
            ),
            child: Text('Não vou', style: _plain(14, 20, MakeupLook.onPin)),
          ),
          Text(
            'Avisou\nantes',
            style: MakeupLook.hour(44, paper.ink).copyWith(height: 48 / 44),
          ),
        ],
      ),
    );
  }

  static TextStyle _plain(double px, double line, Color color) =>
      ClassTicketText.sora(px, color: color, line: line).copyWith(fontSize: px);
}

/// Sem turmas para mostrar, porque não há ou porque não carregaram: o vale
/// fica, para trocar de crédito; a pilha não.
class MakeupEmptyView extends StatelessWidget {
  const MakeupEmptyView({
    super.key,
    required this.credits,
    required this.credit,
    required this.today,
    required this.onCredit,
    required this.title,
    this.detail,
  });

  final List<ClassMakeupCredit> credits;
  final ClassMakeupCredit credit;
  final String today;
  final ValueChanged<String> onCredit;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) => MakeupScroll(
    padding: const EdgeInsets.symmetric(horizontal: MakeupLook.margin),
    child: Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: MakeupVoucher(
            credits: credits,
            credit: credit,
            track: buildMakeupTrack(
              credit,
              makeupClass: null,
              picked: null,
              today: today,
            ),
            onCredit: onCredit,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            top: MakeupTextMetrics.of(
              context,
            ).voucher(hasTabs: credits.length > 1),
          ),
          child: MakeupBlankCard(title: title, detail: detail),
        ),
      ],
    ),
  );
}
