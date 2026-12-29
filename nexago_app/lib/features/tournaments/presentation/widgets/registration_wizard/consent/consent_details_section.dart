import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import 'consent_glyph.dart';
import 'consent_look.dart';
import 'consent_pressable.dart';
import 'consent_receives.dart' show consentPaymentNote;

/// Os nomes são os da tela de Configurações do atleta: mudou lá, muda aqui.
const String _rightsBody =
    'Veja e corrija seus dados em Configurações > Editar perfil. '
    'Para excluir, use Configurações > Excluir conta.';
const String _retentionBody =
    'Mantidos por 5 anos após o torneio, por exigência fiscal e esportiva';

/// "Direitos, guarda e documentos": nasce recolhida e abre no lugar.
class ConsentDetailsSection extends StatelessWidget {
  const ConsentDetailsSection({
    super.key,
    required this.expanded,
    required this.showContent,
    required this.enabled,
    required this.onToggle,
    required this.onPrivacyPolicy,
    required this.onRegulation,
  });

  final bool expanded;

  /// Ao fechar, o conteúdo fica até a rolagem voltar ao lugar.
  final bool showContent;
  final bool enabled;
  final VoidCallback onToggle;
  final VoidCallback onPrivacyPolicy;
  final VoidCallback onRegulation;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConsentPressable(
          label: 'Direitos, guarda e documentos',
          expanded: expanded,
          enabled: enabled,
          onTap: onToggle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ConsentLook.minTarget),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                ConsentLook.looseInset,
                8,
                12,
                8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Direitos, guarda e documentos',
                      style: SumulaType.sora(
                        14,
                        line: 20,
                        weight: FontWeight.w700,
                        spacing: -0.3,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: ConsentLook.motion(context, ConsentLook.swap),
                    curve: ConsentLook.curve,
                    child: ConsentIcon(
                      ConsentGlyph.chevronDown,
                      size: 20,
                      stroke: 2.2,
                      color: ConsentLook.glyph(colors),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (showContent) ...[
          const SizedBox(height: 4),
          const _Fact(
            glyph: ConsentGlyph.rights,
            title: 'Seus direitos',
            body: _rightsBody,
          ),
          const _Fact(
            glyph: ConsentGlyph.clock,
            title: 'Guarda dos dados',
            body: _retentionBody,
          ),
          const _Fact(
            glyph: ConsentGlyph.card,
            title: 'Dados de pagamento',
            body: consentPaymentNote,
          ),
          _Link(
            glyph: ConsentGlyph.document,
            title: 'Ler política de privacidade completa',
            trailing: ConsentGlyph.external,
            enabled: enabled,
            onTap: onPrivacyPolicy,
          ),
          _Link(
            glyph: ConsentGlyph.book,
            title: 'Ler regulamento do torneio',
            trailing: ConsentGlyph.chevronRight,
            enabled: enabled,
            last: true,
            onTap: onRegulation,
          ),
        ],
      ],
    );
  }
}

/// Ícone à esquerda e, a partir do texto, o fio que separa da próxima linha.
class _Row extends StatelessWidget {
  const _Row({
    required this.glyph,
    required this.child,
    this.top = false,
    this.last = false,
  });

  final ConsentGlyph glyph;
  final Widget child;

  /// Ícone na primeira linha do texto, e não no meio.
  final bool top;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.only(left: ConsentLook.looseInset),
      child: Row(
        crossAxisAlignment: top
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(top: top ? 12 : 0),
            child: ConsentIcon(
              glyph,
              size: 22,
              stroke: 1.8,
              color: ConsentLook.glyph(colors),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: last
                    ? null
                    : Border(
                        bottom: BorderSide(color: ConsentLook.line(colors)),
                      ),
              ),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.glyph, required this.title, required this.body});

  final ConsentGlyph glyph;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MergeSemantics(
      child: _Row(
        glyph: glyph,
        top: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _titleStyle(colors)),
              const SizedBox(height: 1),
              Text(
                body,
                style: SumulaType.sora(
                  12.5,
                  line: 18,
                  color: ConsentLook.quiet(colors),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({
    required this.glyph,
    required this.title,
    required this.trailing,
    required this.enabled,
    required this.onTap,
    this.last = false,
  });

  final ConsentGlyph glyph;
  final String title;
  final ConsentGlyph trailing;
  final bool enabled;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ConsentPressable(
      label: title,
      enabled: enabled,
      onTap: onTap,
      child: _Row(
        glyph: glyph,
        last: last,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 8, 12, 8),
            child: Row(
              children: [
                Expanded(child: Text(title, style: _titleStyle(colors))),
                const SizedBox(width: 12),
                ConsentIcon(
                  trailing,
                  size: 20,
                  stroke: 2.2,
                  color: ConsentLook.glyph(colors),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _titleStyle(AppThemeColors colors) => SumulaType.sora(
  14,
  line: 20,
  weight: FontWeight.w700,
  spacing: -0.3,
  color: colors.onSurface,
);
