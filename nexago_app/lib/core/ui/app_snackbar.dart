import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'toast/app_toast.dart';
import 'toast/app_toast_controller.dart';

export 'toast/app_toast.dart' show AppToastAction, AppToastTone;

/// Aviso de feedback do app (desenho "Doca"): um cartão que sobe de trás da
/// barra de navegação, ou uma cápsula quando a mensagem é curta.
///
/// [message] é o título. [body] é a linha de apoio, [tone] o tom e [action]
/// uma ação opcional ("Tentar novamente"). Sem [tone], [isError] decide
/// entre erro e informação. Sem [duration], o tempo segue o desenho: 3 s na
/// cápsula, 5 s no cartão e 8 s quando há ação.
///
/// Onde não há `AppToastHost` montado (telas isoladas em teste), cai no
/// snackbar do Material.
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration? duration,
  AppToastTone? tone,
  String? body,
  AppToastAction? action,
}) {
  final resolvedTone =
      tone ?? (isError ? AppToastTone.error : AppToastTone.info);
  final controller = AppToastController.instance;
  if (controller.hasHost) {
    controller.show(
      title: message,
      body: body,
      tone: resolvedTone,
      action: action,
      duration: duration,
    );
    return;
  }
  _showLegacySnackBar(
    context,
    body == null ? message : '$message $body',
    isError: resolvedTone == AppToastTone.error,
    duration: duration ?? const Duration(seconds: 4),
    action: action,
  );
}

void showAppErrorSnackBar(BuildContext context, Object error) {
  final text = error.toString().replaceFirst('Exception: ', '');
  showAppSnackBar(
    context,
    text.length > 200 ? '${text.substring(0, 200)}…' : text,
    isError: true,
  );
}

void _showLegacySnackBar(
  BuildContext context,
  String message, {
  required bool isError,
  required Duration duration,
  AppToastAction? action,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: TextStyle(
          color: isError ? Colors.white : null,
          fontWeight: FontWeight.w500,
        ),
      ),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: isError
          ? const Color(0xFFB71C1C)
          : AppColors.black.withValues(alpha: 0.88),
      duration: duration,
      action: action == null
          ? null
          : SnackBarAction(
              label: action.label,
              onPressed: () => action.onPressed(),
            ),
    ),
  );
}
