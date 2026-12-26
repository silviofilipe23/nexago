import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/athlete_training.dart' show trainingFirstName;
import 'professor_profile_button.dart';
import 'professor_profile_style.dart';

/// Abre o "Pedir contato" e devolve a mensagem (pode ser vazia), ou `null`
/// se a pessoa fechar sem enviar.
///
/// [animation] é da página, que recua atrás da folha: os dois andam juntos,
/// inclusive quando a folha é arrastada para baixo.
Future<String?> showProfessorProfileContactSheet(
  BuildContext context, {
  required String professorName,
  required AnimationController animation,
}) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    transitionAnimationController: animation,
    backgroundColor: context.themeColors.surfaceSheet,
    barrierColor: AppColors.canvas.withValues(alpha: 0.62),
    barrierLabel: 'Fechar pedido de contato',
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ContactSheet(name: professorName),
  );
}

class _ContactSheet extends StatefulWidget {
  const _ContactSheet({required this.name});

  final String name;

  @override
  State<_ContactSheet> createState() => _ContactSheetState();
}

class _ContactSheetState extends State<_ContactSheet> {
  static const _maxLength = 300;

  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bottom = keyboard > 0
        ? keyboard + 16
        : ProfessorProfileStyle.bottomGap(
            MediaQuery.viewPaddingOf(context).bottom,
          );
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 10, 16, bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: ShapeDecoration(
                color: colors.onSurface.withValues(alpha: 0.28),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          // Tela baixa com teclado: o texto e o campo rolam, o botão fica.
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 17, 4, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Pedir contato',
                            style: ProfessorProfileStyle.text(
                              26,
                              line: 32,
                              weight: FontWeight.w800,
                              spacing: -1,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${trainingFirstName(widget.name)} recebe seu perfil e '
                          'decide se convida você para a carteira de alunos.',
                          style: ProfessorProfileStyle.text(
                            14,
                            line: 20,
                            color: ProfessorProfileStyle.support(colors),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 186, child: _field(colors)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ProfessorProfileButton(
            key: const Key('professor-contact-send'),
            label: 'Enviar meu perfil',
            onPressed: () => Navigator.pop(context, _message.text.trim()),
          ),
        ],
      ),
    );
  }

  Widget _field(AppThemeColors colors) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide.none,
    );
    return Stack(
      children: [
        Positioned.fill(
          child: TextField(
            key: const Key('professor-contact-message'),
            controller: _message,
            maxLength: _maxLength,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            textCapitalization: TextCapitalization.sentences,
            style: ProfessorProfileStyle.text(
              16,
              line: 23,
              color: colors.onSurface,
            ),
            decoration: InputDecoration(
              hintText: 'Mensagem opcional (ex.: quero melhorar o saque)',
              hintMaxLines: 3,
              hintStyle: ProfessorProfileStyle.text(
                16,
                line: 23,
                color: colors.onSurfaceMuted,
              ),
              // O contador é o do desenho, dentro do campo.
              counterText: '',
              filled: true,
              fillColor: colors.surfaceCard,
              // 12 + os 4 que a borda do Material 3 soma dos lados = 16.
              contentPadding: const EdgeInsets.fromLTRB(12, 15, 12, 34),
              border: border,
              enabledBorder: border,
              focusedBorder: border,
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 11,
          child: IgnorePointer(
            child: ValueListenableBuilder(
              valueListenable: _message,
              builder: (_, value, _) {
                final count = value.text.characters.length;
                return Text(
                  '$count/$_maxLength',
                  semanticsLabel: '$count de $_maxLength caracteres',
                  style: ProfessorProfileStyle.number(
                    12,
                    line: 16,
                    weight: FontWeight.w700,
                    color: colors.onSurfaceMuted,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
