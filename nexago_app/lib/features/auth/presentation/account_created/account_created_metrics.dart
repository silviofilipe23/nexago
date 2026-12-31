import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import 'account_created_look.dart';

/// Como os três passos se deitam na folha recolhida.
enum StepsRowMode {
  /// Nome ao lado do ícone.
  inline,

  /// Nome embaixo do ícone: tela estreita ou letra ampliada.
  stacked,

  /// Só os ícones; o nome aparece ao abrir a folha.
  icons,
}

/// Um passo em um dos dois encaixes da folha, a partir do canto do conteúdo.
@immutable
class StepSpot {
  const StepSpot({required this.icon, required this.label});

  final Offset icon;
  final Offset label;
}

/// Todas as medidas da tela, tiradas da largura e da letra de verdade antes do
/// layout: os dois encaixes da folha saem certos já no primeiro quadro.
class AccountCreatedMetrics {
  AccountCreatedMetrics._();

  static const double maxContentWidth = 480;

  static const double iconCollapsed = 36;
  static const double iconExpanded = 44;
  static const double mailTop = 28;
  static const double mailIcon = 44;
  static const double gap = 12;
  static const double chevron = 22;
  static const double sealSize = 48;

  /// Alvo de "Entrar depois" e respiro entre ele e o botão.
  static const double laterMinHeight = 48;
  static const double laterPadding = 16;
  static const double actionsGap = 4;
  static const double primaryMinHeight = 56;
  static const double primaryRadius = 18;
  static const double primaryPadding = 16;
  static const double arrow = 20;
  static const double arrowGap = 10;

  /// Teto da folha recolhida em relação à tela: a foto e o título sempre têm
  /// lugar. O que passar disso aparece rolando.
  static const double _maxCollapsedShare = 0.62;

  /// O texto sobre a foto cresce até aqui; o título, que já nasce grande,
  /// para antes.
  static const double _maxSubtitleScale = 1.5;
  static const double _maxTitleScale = 1.2;
  static const double _minTitleSize = 26;

  /// Daqui para cima os ícones de enfeite saem e dão a largura ao texto.
  static const double _largeText = 1.4;

  late final Size size;
  late final EdgeInsets margins;
  late final double contentWidth;

  /// Largura dos textos ao lado dos ícones, com a folha aberta.
  late final double detailWidth;

  /// Letra bem ampliada pelo atleta.
  late final bool largeText;

  // Folha.
  late final double mailHeight;
  late final double noteTop;
  late final double dividerCollapsed;
  late final double dividerExpanded;
  late final double headingCollapsed;
  late final double headingExpanded;
  late final StepsRowMode rowMode;
  late final List<StepSpot> collapsedSteps;

  /// Fim de cada nome na fila: é de onde o fio sai.
  late final List<double> collapsedLabelRights;
  late final double stepNameHeight;
  late final List<StepSpot> expandedSteps;
  late final double collapsedContent;
  late final double expandedContent;
  late final double footerHeight;
  late final double bottomInset;

  /// Alto da folha recolhida e aberta, na tela.
  late final double collapsedTop;
  late final double expandedTop;

  // Foto e título.
  late final double headlineTop;
  late final double titleTop;
  late final double titleSize;
  late final double subtitleTop;
  late final double subtitleWidth;
  late final TextScaler subtitleScaler;
  late final double headlineBottom;

  /// Tela baixa: o selo sai de cima do título e vai para o canto direito.
  late final bool sealAside;

  double get travel => collapsedTop - expandedTop;

  /// Área da folha acima dos botões, com ela aberta.
  double get expandedViewport => size.height - expandedTop - footerHeight;

  /// Algum conteúdo fica por baixo dos botões em um dos encaixes.
  bool get clipsContent =>
      expandedContent > expandedViewport + 0.5 ||
      collapsedContent > size.height - collapsedTop - footerHeight + 0.5;

  Offset get sealCenter => Offset(
        sealAside
            ? size.width - margins.right - sealSize / 2
            : margins.left + sealSize / 2,
        headlineTop + sealSize / 2,
      );

  /// Recuo dos textos do e-mail até o ícone, que some com a letra ampliada.
  double get mailIndent => largeText ? 0 : mailIcon + gap;
  int get emailLines => largeText ? 2 : 1;

  /// Em duas linhas, o endereço quebra antes do "@", e não no meio da palavra.
  String breakable(String address) =>
      largeText ? address.replaceFirst('@', '\u200B@') : address;

  static AccountCreatedMetrics of(
    BuildContext context, {
    required String address,
  }) {
    final m = AccountCreatedMetrics._();
    final media = MediaQuery.of(context);
    final size = m.size = media.size;
    // `viewPadding`: com o teclado do cadastro ainda fechando, `padding` vem
    // zerado e a folha pularia.
    final safe = media.viewPadding;
    final side = math.max(
      AppSpacing.screenH,
      (size.width - maxContentWidth) / 2,
    );
    m.margins = EdgeInsets.only(
      left: math.max(side, safe.left + AppSpacing.screenH),
      right: math.max(side, safe.right + AppSpacing.screenH),
    );
    m.contentWidth = size.width - m.margins.horizontal;
    final ruler = _Ruler(context);
    final emailSize = AccountCreatedLook.email.fontSize!;
    m.largeText = ruler.scaler.scale(emailSize) > emailSize * _largeText;
    m
      .._measureSheet(ruler, address)
      .._measureFooter(ruler, safe.bottom)
      .._placeSheet(safe.top)
      .._placeHeadline(ruler, safe.top);
    return m;
  }

  void _measureSheet(_Ruler ruler, String address) {
    final mailText = contentWidth - mailIndent - gap - chevron;
    mailHeight = math.max(
      mailIcon,
      ruler
              .of(
                AccountCreatedCopy.sentTo,
                AccountCreatedLook.caption,
                mailText,
              )
              .height +
          1 +
          ruler
              .of(
                breakable(address),
                AccountCreatedLook.email,
                mailText,
                maxLines: emailLines,
              )
              .height,
    );
    final mailBottom = mailTop + mailHeight;
    detailWidth = contentWidth - mailIcon - gap;
    noteTop = mailBottom + 8;
    final note = ruler
        .of(AccountCreatedCopy.emailNote, AccountCreatedLook.caption,
            contentWidth - mailIndent)
        .height;
    dividerCollapsed = mailBottom + 14;
    dividerExpanded = noteTop + note + 15;

    final heading = ruler.of(
      AccountCreatedCopy.stepsHeading,
      AccountCreatedLook.heading,
      contentWidth,
    );
    final promise = ruler.of(
      AccountCreatedCopy.stepsPromise,
      AccountCreatedLook.promiseText,
      contentWidth,
    );
    final headingHeight = heading.width + gap + promise.width <= contentWidth
        ? math.max(heading.height, promise.height)
        : heading.height + promise.height;
    headingCollapsed = dividerCollapsed + 12;
    headingExpanded = dividerExpanded + 17;

    final labels = [
      for (final step in AccountCreatedStep.values)
        ruler.of(step.label, AccountCreatedLook.stepName, double.infinity),
    ];
    stepNameHeight = labels.fold(0, (h, l) => math.max(h, l.height));
    final rowTop = headingCollapsed + headingHeight + 12;
    collapsedContent = rowTop + _placeRow(labels, rowTop) + 20;
    collapsedLabelRights = [
      for (final (i, spot) in collapsedSteps.indexed)
        spot.label.dx + labels[i].width,
    ];

    var top = headingExpanded + headingHeight + 14;
    final spots = <StepSpot>[];
    for (final step in AccountCreatedStep.values) {
      spots.add(
        StepSpot(
          icon: Offset(0, top),
          label: Offset(iconExpanded + gap, top),
        ),
      );
      final text = stepNameHeight +
          1 +
          ruler.of(step.detail, AccountCreatedLook.caption, detailWidth).height;
      final last = step == AccountCreatedStep.values.last;
      top += last
          ? math.max(iconExpanded, text)
          : math.max(iconExpanded + 24, text + 16);
    }
    expandedSteps = spots;
    expandedContent = top + 23;
  }

  /// Deita os passos na largura toda e devolve a altura da fila.
  double _placeRow(List<Size> labels, double top) {
    const minThread = 24.0;
    final names = labels.fold(0.0, (sum, label) => sum + label.width);
    final inline = contentWidth - names - 3 * (iconCollapsed + _labelGap);
    if (inline / 2 >= minThread) {
      rowMode = StepsRowMode.inline;
      final height = math.max(iconCollapsed, stepNameHeight);
      var x = 0.0;
      collapsedSteps = [
        for (final label in labels)
          () {
            final spot = StepSpot(
              icon: Offset(x, top + (height - iconCollapsed) / 2),
              label: Offset(
                x + iconCollapsed + _labelGap,
                top + (height - label.height) / 2,
              ),
            );
            x += iconCollapsed + _labelGap + label.width + inline / 2;
            return spot;
          }(),
      ];
      return height;
    }

    final columns = [
      for (final label in labels) math.max(iconCollapsed, label.width),
    ];
    final free = contentWidth - columns.reduce((a, b) => a + b);
    rowMode = free / 2 >= 8 ? StepsRowMode.stacked : StepsRowMode.icons;
    final widths = rowMode == StepsRowMode.stacked
        ? columns
        : List.filled(labels.length, iconCollapsed);
    final room = (contentWidth - widths.reduce((a, b) => a + b)) / 2;
    var x = 0.0;
    final spots = <StepSpot>[];
    for (final (i, label) in labels.indexed) {
      final center = x + widths[i] / 2;
      spots.add(
        StepSpot(
          icon: Offset(center - iconCollapsed / 2, top),
          label: rowMode == StepsRowMode.stacked
              ? Offset(center - label.width / 2, top + iconCollapsed + 6)
              : Offset(iconExpanded + gap, top),
        ),
      );
      x += widths[i] + room;
    }
    collapsedSteps = spots;
    return rowMode == StepsRowMode.stacked
        ? iconCollapsed + 6 + stepNameHeight
        : iconCollapsed;
  }

  static const double _labelGap = 10;

  void _measureFooter(_Ruler ruler, double safeBottom) {
    final primary = ruler.of(
      AccountCreatedCopy.primary,
      AccountCreatedLook.primary,
      contentWidth - primaryPadding * 2 - (largeText ? 0 : arrow + arrowGap),
    );
    final later = ruler.of(
      AccountCreatedCopy.later,
      AccountCreatedLook.later,
      contentWidth - laterPadding * 2,
    );
    bottomInset = math.max(safeBottom, 16);
    footerHeight = math.max(primaryMinHeight, primary.height + 24) +
        actionsGap +
        math.max(laterMinHeight, later.height + 16) +
        bottomInset;
  }

  void _placeSheet(double safeTop) {
    final collapsed = math.min(
      collapsedContent + footerHeight,
      math.max(
        size.height * _maxCollapsedShare,
        footerHeight + mailTop + mailHeight,
      ),
    );
    collapsedTop = math.max(safeTop, size.height - collapsed);
    expandedTop = math.min(
      collapsedTop,
      math.max(
        safeTop + AppSpacing.xxl,
        size.height - expandedContent - footerHeight,
      ),
    );
  }

  void _placeHeadline(_Ruler ruler, double safeTop) {
    const sealGap = 8.0;
    const subtitleGap = 14.0;
    subtitleScaler = ruler.scaler.clamp(maxScaleFactor: _maxSubtitleScale);
    final subtitleSize = AccountCreatedLook.subtitle.fontSize!;
    subtitleWidth = math.min(
      contentWidth,
      190 / subtitleSize * subtitleScaler.scale(subtitleSize),
    );
    final subtitle = ruler
        .of(
          AccountCreatedCopy.subtitle,
          AccountCreatedLook.subtitle,
          subtitleWidth,
          scaler: subtitleScaler,
        )
        .height;

    headlineTop = safeTop + 15;
    final room = collapsedTop - AppSpacing.lg - headlineTop;
    final forTitle = room - subtitleGap - subtitle;
    final wanted = ruler.scaler
        .clamp(maxScaleFactor: _maxTitleScale)
        .scale(AccountCreatedLook.titleSize);
    double fitting(double height) => height / 2 / AccountCreatedLook.titleLine;

    // Com o selo em cima o título teria de encolher demais.
    sealAside = fitting(forTitle - sealSize - sealGap) < wanted * 0.8;
    titleTop = headlineTop + (sealAside ? 0 : sealSize + sealGap);
    titleSize = math.max(
      _minTitleSize,
      math.min(
        wanted,
        fitting(forTitle - (sealAside ? 0 : sealSize + sealGap)),
      ),
    );
    subtitleTop =
        titleTop + titleSize * AccountCreatedLook.titleLine * 2 + subtitleGap;
    headlineBottom = subtitleTop + subtitle;
  }
}

/// Mede como o `Text` desenha: estilo herdado, letra do sistema e negrito de
/// acessibilidade.
class _Ruler {
  _Ruler(BuildContext context)
      : scaler = MediaQuery.textScalerOf(context),
        _base = DefaultTextStyle.of(context),
        _bold = MediaQuery.boldTextOf(context),
        _locale = Localizations.maybeLocaleOf(context);

  final TextScaler scaler;
  final DefaultTextStyle _base;
  final bool _bold;
  final Locale? _locale;

  Size of(
    String text,
    TextStyle style,
    double maxWidth, {
    int? maxLines,
    TextScaler? scaler,
  }) {
    var merged = _base.style.merge(style);
    if (_bold) {
      merged = merged.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: merged),
      textDirection: TextDirection.ltr,
      textScaler: scaler ?? this.scaler,
      textHeightBehavior: _base.textHeightBehavior,
      locale: _locale,
      maxLines: maxLines,
    )..layout(maxWidth: math.max(0, maxWidth));
    final size = painter.size;
    painter.dispose();
    return size;
  }
}
