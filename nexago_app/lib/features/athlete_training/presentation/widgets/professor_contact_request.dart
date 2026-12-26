import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../arena/domain/aulas/arena_class_logic.dart';
import '../../domain/athlete_training.dart' show trainingFirstName;
import '../../domain/public_professor.dart';
import '../../infrastructure/class_presence_repository.dart'
    show ClassPresenceException;
import '../../infrastructure/public_professor_repository.dart';
import 'find_professor_style.dart';

/// Limite do servidor para a mensagem do pedido.
const int _maxMessageLength = 300;

/// Folha "Pedir contato": devolve a mensagem (pode ser vazia) ou `null` se
/// fechou sem enviar.
Future<String?> showProfessorContactSheet(
  BuildContext context,
  PublicProfessor professor,
) {
  final colors = context.themeColors;
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surfaceSheet,
    barrierColor: AppThemeColors.ofBrightness(Brightness.dark)
        .canvas
        .withValues(alpha: 0.66),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ProfessorContactSheet(professor: professor),
  );
}

/// Envia o pedido e avisa na tela. `true` quando o contato ficou pedido —
/// inclusive se já estava. [announce]: avisa também quando dá certo.
Future<bool> sendProfessorContactRequest(
  BuildContext context,
  WidgetRef ref, {
  required String professorUid,
  required String name,
  required String message,
  bool announce = true,
}) async {
  try {
    await ref
        .read(publicProfessorRepositoryProvider)
        .requestContact(professorUid, message: message);
    if (announce && context.mounted) {
      showAppSnackBar(
        context,
        '${trainingFirstName(name)} recebeu seu perfil. Se aceitar, '
        'você recebe o convite no app.',
      );
    }
    return true;
  } catch (e) {
    final already = e is ClassPresenceException && e.code == 'already-exists';
    if (context.mounted) {
      showAppSnackBar(
        context,
        e is ClassPresenceException
            ? e.message
            : 'Não deu certo agora. Tente de novo.',
        isError: !already,
      );
    }
    return already;
  }
}

class _ProfessorContactSheet extends StatefulWidget {
  const _ProfessorContactSheet({required this.professor});

  final PublicProfessor professor;

  @override
  State<_ProfessorContactSheet> createState() => _ProfessorContactSheetState();
}

class _ProfessorContactSheetState extends State<_ProfessorContactSheet> {
  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final firstName = trainingFirstName(widget.professor.name);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bottom =
        math.max(keyboard, MediaQuery.viewPaddingOf(context).bottom - 16) + 16;
    final fieldStyle = AppTypography.soraRegular(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: 23 / 16,
      color: colors.onSurface,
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
          const SizedBox(height: 13),
          Row(
            children: [
              ExcludeSemantics(
                child: FindProfessorDisc(
                  initials: arenaClassInitials(widget.professor.name),
                  photoUrl: widget.professor.photoUrl,
                  size: 48,
                  tone: colors.invite,
                  initialsStyle: AppTypography.soraRegular(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Pedir contato\na $firstName',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                      height: 25 / 22,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FindProfessorRoundButton(
                icon: Icons.close_rounded,
                label: 'Fechar',
                iconSize: 22,
                background: colors.deckSoft,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '$firstName recebe seu perfil e decide se convida você.',
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
              height: 19 / 13,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 163),
              child: TextField(
                key: const Key('professor-contact-message'),
                controller: _message,
                maxLength: _maxMessageLength,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                textCapitalization: TextCapitalization.sentences,
                buildCounter: _counter,
                cursorColor: colors.brandText,
                style: fieldStyle,
                decoration: InputDecoration(
                  hintText: 'Mensagem opcional (ex.: quero melhorar o saque)',
                  hintMaxLines: 3,
                  hintStyle: fieldStyle.copyWith(color: colors.onSurfaceMuted),
                  filled: true,
                  fillColor: colors.surfaceCard,
                  contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                    gapPadding: 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FindProfessorPillButton(
            key: const Key('professor-contact-send'),
            label: 'Enviar meu perfil',
            primary: true,
            height: 58,
            onPressed: () => Navigator.pop(context, _message.text.trim()),
          ),
        ],
      ),
    );
  }

  /// O contador só aparece perto do limite.
  static Widget? _counter(
    BuildContext context, {
    required int currentLength,
    required int? maxLength,
    required bool isFocused,
  }) {
    if (maxLength == null || currentLength < maxLength - 60) return null;
    return Text(
      '$currentLength/$maxLength',
      style: AppTypography.mono(
        fontSize: 11.5,
        color: context.themeColors.onSurfaceMuted,
      ),
    );
  }
}
