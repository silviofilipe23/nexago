import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../athlete_plus/presentation/widgets/athlete_plus_waitlist_card.dart';

/// O convite do nexaGO+ inteiro, como é na Início: é ele que registra que
/// apareceu, abre a folha e grava o "Agora não".
class HomePileShelfPlusTile extends StatefulWidget {
  const HomePileShelfPlusTile({super.key, required this.isOpen});

  final ValueListenable<bool> isOpen;

  /// Os dois botões do cartão lado a lado.
  static const double maxWidth = 350;

  // O cartão traz a margem da seção da Início; aqui ela sai do recorte.
  static const double _side = AppSpacing.screenH;
  static const double _bottom = AppSpacing.sectionGap;

  @override
  State<HomePileShelfPlusTile> createState() => _HomePileShelfPlusTileState();
}

class _HomePileShelfPlusTileState extends State<HomePileShelfPlusTile> {
  // Montar o cartão já registra "exibido": espera a prateleira abrir.
  late bool _hasOpened = widget.isOpen.value;

  @override
  void initState() {
    super.initState();
    widget.isOpen.addListener(_onOpenChanged);
  }

  @override
  void dispose() {
    widget.isOpen.removeListener(_onOpenChanged);
    super.dispose();
  }

  void _onOpenChanged() {
    if (_hasOpened || !widget.isOpen.value) return;
    setState(() => _hasOpened = true);
  }

  @override
  Widget build(BuildContext context) =>
      _hasOpened ? _buildCard() : const SizedBox.shrink();

  Widget _buildCard() => ClipRRect(
    borderRadius: AppRadii.xlAll,
    child: LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth + 2 * HomePileShelfPlusTile._side;
        final outer = box.maxHeight + HomePileShelfPlusTile._bottom;
        return OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: width,
          maxWidth: width,
          minHeight: outer,
          maxHeight: outer,
          // Fonte grande em tela baixa: o cartão encolhe em vez de estourar.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: width,
                maxWidth: width,
                minHeight: outer,
              ),
              child: const AthletePlusWaitlistCard(),
            ),
          ),
        );
      },
    ),
  );
}
