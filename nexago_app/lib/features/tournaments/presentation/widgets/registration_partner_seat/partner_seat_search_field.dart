import 'package:flutter/material.dart';

import '../../../data/partner_search_service.dart';
import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_look.dart';

/// A busca no rodapé, perto do polegar.
class PartnerSeatSearchField extends StatelessWidget {
  const PartnerSeatSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isLoading,
    required this.isLocked,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isLoading;
  final bool isLocked;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  static const String hint = 'Buscar atleta por nome';
  static const double _height = 52;
  static const double _seal = 40;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, focusNode]),
    builder: (context, _) {
      final palette = SpotPalette.of(context);
      final missing = partnerSearchMissingLetters(
        controller.text,
        minimum: kPartnerSearchMinQueryLength,
      );
      final hasFocus = focusNode.hasFocus;
      return Container(
        constraints: const BoxConstraints(minHeight: _height),
        padding: const EdgeInsets.only(left: 6),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: hasFocus ? palette.badge : palette.glassEdge,
            width: hasFocus ? 2 : 1,
          ),
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: SpotPalette.down(
            palette.isDark
                ? const [Color(0xFF343338), Color(0xFF252429)]
                : palette.glass,
          ),
          boxShadow: [
            BoxShadow(
              color: palette.caseShadow,
              offset: const Offset(0, 10),
              blurRadius: 24,
            ),
          ],
        ),
        child: Row(
          children: [
            _sealIcon(),
            const SizedBox(width: 10),
            Expanded(child: _input(palette)),
            if (missing != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    missing,
                    style: SpotText.sora(
                      12.5,
                      weight: FontWeight.w600,
                      color: palette.support,
                      spacing: -0.2,
                      line: 18,
                    ),
                  ),
                ),
              ),
            if (isLoading)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: SpotSpinner(
                  size: 18,
                  stroke: 2.4,
                  color: PartnerSeatLook.ring(palette),
                  sweep: 0.62,
                ),
              ),
            controller.text.isEmpty
                ? const SizedBox(width: 18)
                : _clear(palette),
          ],
        ),
      );
    },
  );

  Widget _sealIcon() => ExcludeSemantics(
    child: GestureDetector(
      onTap: isLocked ? null : focusNode.requestFocus,
      child: Container(
        width: _seal,
        height: _seal,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: PartnerSeatLook.action,
        ),
        child: const SpotIcon(
          SpotGlyph.search,
          size: 21,
          color: SpotLook.ink,
          stroke: 2.7,
        ),
      ),
    ),
  );

  Widget _input(SpotPalette palette) {
    TextStyle style(Color color) => SpotText.sora(
      16,
      weight: FontWeight.w600,
      color: color,
      spacing: -0.3,
      line: 22,
    );
    return TextField(
      key: const Key('partner-seat-search'),
      controller: controller,
      focusNode: focusNode,
      enabled: !isLocked,
      onChanged: onChanged,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.search,
      cursorColor: palette.badge,
      style: style(palette.text),
      decoration: InputDecoration(
        isDense: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        hintText: hint,
        hintMaxLines: 1,
        hintStyle: style(
          palette.isDark ? const Color(0xFFC9C9D0) : palette.support,
        ),
      ),
    );
  }

  Widget _clear(SpotPalette palette) => SpotPressable(
    key: const Key('partner-seat-clear-search'),
    label: 'Limpar a busca',
    onTap: isLocked ? null : onClear,
    child: SizedBox(
      width: 48,
      height: _height,
      child: Center(
        child: Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.text.withValues(alpha: 0.18),
          ),
          child: SpotIcon(
            SpotGlyph.close,
            size: 12,
            color: palette.text,
            stroke: 3.6,
          ),
        ),
      ),
    ),
  );
}
