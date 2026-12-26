import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_court_label.dart';
import '../../../domain/focus/focus_views_logic.dart';
import 'focus_pass.dart';

/// O passe vermelho: a mesa chamou a partida do atleta para a quadra.
///
/// Diz uma coisa só, o número da quadra, no maior corpo do app: é lido de longe
/// e andando.
class FocusCalledPass extends StatelessWidget {
  const FocusCalledPass({
    super.key,
    required this.view,
    required this.kicker,
    required this.opponentLabel,
    required this.calledAt,
    required this.walkAwayLabel,
    required this.minHeight,
    this.partnerName,
  });

  final NextMatchView? view;

  /// "JOGO 14 · GRUPO B".
  final String kicker;
  final String? opponentLabel;
  final String? calledAt;

  /// Contagem até o W.O., quando a mesa a informa.
  final String? walkAwayLabel;
  final double minHeight;
  final String? partnerName;

  static TextStyle _sora(double size, {double? spacing, double height = 1.1}) =>
      AppTypography.soraRegular(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: spacing,
        height: height,
        color: AppColors.canvas,
      );

  /// Sem o espaço de ascendente e descendente, que dígito não usa: a caixa do
  /// texto fica do tamanho do que se vê.
  static TextStyle _digits(double size) => _sora(
    size,
    height: 0.76,
  ).copyWith(leadingDistribution: TextLeadingDistribution.even);

  @override
  Widget build(BuildContext context) {
    final court = focusCourtShortLabelOf(view?.courtLabel);

    return FocusHalo(
      period: const Duration(milliseconds: 1600),
      ringGap: 12,
      child: Semantics(
        // A chamada tem que ser falada na hora em que chega, onde quer que o
        // foco do leitor de tela esteja. O rótulo mora no mesmo nó do
        // `liveRegion`: num filho, a região anunciaria vazio.
        container: true,
        explicitChildNodes: true,
        liveRegion: true,
        label: view?.courtLabel == null
            ? 'Você foi chamado. Vá até a mesa agora.'
            : 'Você foi chamado. ${view!.courtLabel} liberada. Vai agora.',
        child: FocusPass(
          minHeight: minHeight,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.live, AppColors.brand],
            stops: [0.4, 1],
          ),
          dashColor: AppColors.canvas.withValues(alpha: 0.6),
          stubPadding: const EdgeInsets.all(20),
          bodyPadding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
          stub: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  FocusPassLabel(kicker, color: AppColors.canvas),
                  if (calledAt case final at?)
                    FocusPassLabel('CHAMADO ÀS $at', color: AppColors.canvas),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              // Manchete e quadra já são o rótulo do passe.
              ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'VOCÊ FOI\nCHAMADO',
                    textScaler: TextScaler.noScaling,
                    style: _sora(40, spacing: -1.4, height: 1.05),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(child: ExcludeSemantics(child: _court(context, court))),
            ],
          ),
          body: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 100),
            child: walkAwayLabel == null
                ? _opponentOnly()
                : _walkOver(walkAwayLabel!),
          ),
        ),
      ),
    );
  }

  static double _widthOf(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }

  Widget _court(BuildContext context, String? court) {
    final goStyle = DefaultTextStyle.of(context).style.merge(
      AppTypography.soraRegular(
        fontSize: 14,
        height: 20 / 14,
        color: AppColors.canvas,
      ),
    );
    final go = Text(
      court == null ? 'Vá até a mesa agora.' : 'Liberada. Vai agora.',
      style: goStyle,
    );
    final titleStyle = _sora(32, spacing: -1);
    final title = Text(
      'QUADRA',
      maxLines: 1,
      softWrap: false,
      textScaler: TextScaler.noScaling,
      style: titleStyle,
    );

    if (court != null && court.length == 1) {
      // A coluna da palavra tem largura fixa, a de "QUADRA", e o resto do passe
      // é do número: a legenda cresce com a fonte do sistema e não pode
      // tomar o lugar dele. Quando nem "Liberada." cabe na coluna, ela desce
      // para baixo dos dois.
      final wordWidth = _widthOf(
        'QUADRA',
        DefaultTextStyle.of(context).style.merge(titleStyle),
        TextScaler.noScaling,
      );
      final goBeside =
          _widthOf('Liberada.', goStyle, MediaQuery.textScalerOf(context)) <=
          wordWidth;
      final row = Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: wordWidth,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                if (goBeside) ...[const SizedBox(height: AppSpacing.xs), go],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomRight,
              child: Text(
                court,
                textScaler: TextScaler.noScaling,
                style: _digits(250),
              ),
            ),
          ),
        ],
      );
      if (goBeside) return row;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: row),
          const SizedBox(height: AppSpacing.md),
          go,
        ],
      );
    }
    // Dois dígitos, quadra com nome ("Central") ou ainda sem quadra: ao lado de
    // "QUADRA" ficaria miúdo, então ocupa a largura toda embaixo dela.
    final twoDigits = court != null && court.length == 2;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (court != null) title,
        if (twoDigits) const SizedBox(height: AppSpacing.sm),
        FocusBigNumber(
          court ?? 'SUA QUADRA',
          height: twoDigits ? 152 : 88,
          style: twoDigits ? _digits(200) : _sora(88, spacing: -3, height: 1),
        ),
        if (twoDigits) const SizedBox(height: AppSpacing.sm),
        go,
      ],
    );
  }

  Widget _walkOver(String label) => Row(
    children: [
      Expanded(
        flex: 2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('W.O. em', style: _sora(20)),
            const SizedBox(height: 2),
            if (_versus case final line?)
              Text(
                line,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: _small,
              ),
          ],
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        flex: 5,
        child: FocusBigNumber(
          label,
          height: 100,
          alignment: Alignment.centerRight,
          style: AppTypography.mono(
            fontSize: 72,
            fontWeight: FontWeight.w800,
            letterSpacing: -5,
            color: AppColors.canvas,
          ),
        ),
      ),
    ],
  );

  Widget _opponentOnly() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Sua partida é contra', style: _small),
      const SizedBox(height: AppSpacing.xs),
      Text(
        opponentLabel ?? 'A definir',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: _sora(24, spacing: -0.5, height: 1.15),
      ),
      if (partnerName case final partner?) ...[
        const SizedBox(height: AppSpacing.xs),
        Text('Você joga com $partner', style: _small),
      ],
    ],
  );

  String? get _versus {
    final rival = opponentLabel;
    if (rival == null) return null;
    final partner = partnerName;
    return partner == null ? 'vs $rival' : 'com $partner vs $rival';
  }

  static final TextStyle _small = AppTypography.soraRegular(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: AppColors.canvas,
  );
}
