import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_radii.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale, SumulaType, sumulaTextWidth;
import '../../../../domain/registration_consent.dart';
import '../../tournament_poster/poster_atoms.dart' show showPosterSheet;
import 'consent_glyph.dart';
import 'consent_look.dart';
import 'consent_pressable.dart';

const String consentPaymentNote =
    'Dados de pagamento ficam com a nexaGO — o organizador nunca vê '
    'seus dados de pagamento.';

/// Um dado que o organizador recebe: o rótulo e, quando o perfil tem, o valor
/// curto (faixa) e o completo (folha).
typedef _SharedItem = ({
  ConsentGlyph glyph,
  String label,
  String? value,
  String? full,
});

/// A lista real do que é compartilhado. O protótipo falava em nascimento, CPF
/// e cartão — nenhum dos três chega ao organizador; não "restaurar".
List<_SharedItem> _items(OrganizerSharedData shared, String? category) {
  final level = [?shared.level, ?category].join(' · ');
  return [
    (
      glyph: ConsentGlyph.person,
      label: 'Nome completo e apelido',
      value: shared.displayName,
      full: shared.names,
    ),
    (
      glyph: ConsentGlyph.phone,
      label: 'Telefone para avisos do torneio',
      value: shared.maskedPhone,
      full: shared.phone,
    ),
    (
      glyph: ConsentGlyph.level,
      label: 'Nível, categoria e histórico de resultados',
      value: shared.level,
      full: level.isEmpty ? null : level,
    ),
  ];
}

/// "O ORGANIZADOR RECEBE ›": os dados do próprio atleta em três colunas, sobre
/// o pé da capa. Tocar abre a lista na íntegra.
class ConsentReceivesStrip extends StatelessWidget {
  const ConsentReceivesStrip({
    super.key,
    required this.shared,
    required this.loading,
    required this.enabled,
    required this.onTap,
  });

  final OrganizerSharedData shared;

  /// Guarda o lugar dos valores enquanto o perfil não chega.
  final bool loading;
  final bool enabled;
  final VoidCallback onTap;

  static const double _columnPad = 12;
  static const List<int> _flex = [102, 126, 126];

  static TextStyle _valueStyle() => SumulaType.sora(
    14,
    line: 20,
    weight: FontWeight.w700,
    spacing: -0.4,
    color: ConsentLook.onStage,
  );

  @override
  Widget build(BuildContext context) {
    final items = _items(shared, null);
    return ConsentPressable(
      key: const Key('consent-receives'),
      label:
          'O organizador recebe: nome completo e apelido, telefone para '
          'avisos do torneio, nível, categoria e histórico de resultados. '
          'Ver detalhes',
      enabled: enabled,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(left: ConsentLook.looseInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    'O ORGANIZADOR RECEBE',
                    style: SumulaType.mono(
                      10.5,
                      line: 16,
                      spacing: 0.84,
                      color: ConsentLook.onStageBrand,
                    ).copyWith(wordSpacing: 0),
                  ),
                ),
                const SizedBox(width: 4),
                const ConsentIcon(
                  ConsentGlyph.chevronRight,
                  size: 13,
                  stroke: 2.8,
                  color: ConsentLook.onStageBrand,
                ),
              ],
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) =>
                  _fits(context, items, constraints.maxWidth)
                  ? _columns(items)
                  : _stacked(items),
            ),
          ],
        ),
      ),
    );
  }

  /// Telefone e nível não quebram linha: sem lugar para eles (tela de 320,
  /// fonte grande), as colunas viram lista.
  bool _fits(BuildContext context, List<_SharedItem> items, double width) {
    if (MediaQuery.textScalerOf(context).scale(1) > 1.15) return false;
    final total = _flex.reduce((a, b) => a + b);
    for (var i = 1; i < items.length; i++) {
      final room = width * _flex[i] / total - _columnPad;
      final needed = sumulaTextWidth(
        context,
        TextSpan(text: items[i].value ?? '', style: _valueStyle()),
      );
      if (needed > room) return false;
    }
    return true;
  }

  Widget _columns(List<_SharedItem> items) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, item) in items.indexed)
          Expanded(
            flex: _flex[i],
            child: Container(
              padding: EdgeInsets.only(left: i == 0 ? 0 : _columnPad, right: 4),
              decoration: i == 0
                  ? null
                  : const BoxDecoration(
                      border: Border(
                        left: BorderSide(color: ConsentLook.stageLine),
                      ),
                    ),
              child: _entry(item),
            ),
          ),
      ],
    ),
  );

  Widget _stacked(List<_SharedItem> items) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, item) in items.indexed)
        Container(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 8, bottom: 8),
          decoration: i == 0
              ? null
              : const BoxDecoration(
                  border: Border(top: BorderSide(color: ConsentLook.stageLine)),
                ),
          child: _entry(item),
        ),
    ],
  );

  Widget _entry(_SharedItem item) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (item.value != null) ...[
        Text(
          item.value!,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _valueStyle(),
        ),
        const SizedBox(height: 2),
      ] else if (loading)
        const _ValuePlaceholder(),
      Text(
        item.label,
        style: SumulaType.sora(
          12,
          line: 16,
          spacing: -0.2,
          color: ConsentLook.onStageSoft,
        ),
      ),
    ],
  );
}

/// Ocupa a linha do valor, para os rótulos não pularem quando ele chega.
class _ValuePlaceholder extends StatelessWidget {
  const _ValuePlaceholder();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 22,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 56,
        height: 8,
        decoration: const BoxDecoration(
          color: ConsentLook.stageLine,
          borderRadius: AppRadii.pillAll,
        ),
      ),
    ),
  );
}

/// Folha "O organizador recebe": a frase que explica o compartilhamento e cada
/// dado por extenso, na mesma moldura das folhas do detalhe do torneio.
Future<void> showConsentReceivesSheet(
  BuildContext context, {
  required String tournamentName,
  required OrganizerSharedData shared,
  required String? category,
}) => showPosterSheet<void>(
  context,
  title: 'O organizador recebe',
  builder: (_) => SumulaTextScale(
    child: _ReceivesDetails(
      tournamentName: tournamentName,
      items: _items(shared, category),
    ),
  ),
);

class _ReceivesDetails extends StatelessWidget {
  const _ReceivesDetails({required this.tournamentName, required this.items});

  final String tournamentName;
  final List<_SharedItem> items;

  static const double _discSize = 44;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Text(
          'Para te inscrever, a nexaGO compartilha alguns dados com o '
          'organizador do $tournamentName. Você decide o que é opcional.',
          style: SumulaType.sora(
            14,
            line: 21,
            color: ConsentLook.quiet(colors),
          ),
        ),
        const SizedBox(height: 12),
        for (final item in items) MergeSemantics(child: _row(colors, item)),
        const SizedBox(height: 8),
        Divider(height: 1, color: ConsentLook.line(colors)),
        const SizedBox(height: 16),
        Text(
          consentPaymentNote,
          style: SumulaType.sora(
            13,
            line: 19,
            color: ConsentLook.quiet(colors),
          ),
        ),
      ],
    );
  }

  Widget _row(AppThemeColors colors, _SharedItem item) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 68),
    child: Row(
      children: [
        Container(
          width: _discSize,
          height: _discSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.brand.withValues(alpha: colors.isDark ? 0.16 : 0.12),
          ),
          child: ConsentIcon(
            item.glyph,
            size: 22,
            color: colors.isDark ? ConsentLook.onStageBrand : colors.brandText,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: SumulaType.sora(
                    14.5,
                    line: 20,
                    weight: FontWeight.w700,
                    spacing: -0.3,
                    color: colors.onSurface,
                  ),
                ),
                if (item.full != null)
                  Text(
                    item.full!,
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
      ],
    ),
  );
}
