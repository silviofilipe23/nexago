import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

/// Link "Avise-me se abrir vaga às 19:00" sob a grade da agenda, ligado ao
/// horário lotado que o atleta tocou. Com o aviso ligado, vira "Aviso
/// ativado" (tocar de novo desliga).
class ArenaDetailAgendaTimeAlertLink extends StatelessWidget {
  const ArenaDetailAgendaTimeAlertLink({
    super.key,
    required this.startTime,
    required this.active,
    required this.onTap,
    this.loading = false,
  });

  static const double minHeight = 28;
  static const double fontSize = 12.5;
  static const double iconSize = 16;

  final String startTime;
  final bool active;
  final bool loading;
  final VoidCallback onTap;

  static String labelFor(String startTime, {required bool active}) =>
      active ? 'Aviso ativado' : 'Avise-me se abrir vaga às $startTime';

  @override
  Widget build(BuildContext context) {
    final color = context.themeColors.brandText;
    final label = labelFor(startTime, active: active);
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        toggled: active,
        label: active ? 'Aviso ativado para $startTime' : label,
        excludeSemantics: true,
        child: InkWell(
          onTap: loading ? null : onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (loading)
                    SizedBox(
                      width: iconSize,
                      height: iconSize,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  else
                    Icon(
                      active
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      size: iconSize,
                      color: color,
                    ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
