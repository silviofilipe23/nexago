import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Abre [routeName] com o filtro da tela de destino já aplicado.
///
/// As telas de descoberta guardam o filtro num provider `autoDispose`, que só
/// existe com a tela aberta, e o `redirect` do app é assíncrono: sem segurar o
/// provider daqui até a tela montar, o filtro sumiria no caminho. Solto assim
/// que ela monta, para a próxima visita abrir sem filtro.
///
/// [prepare] roda uma vez, no primeiro valor em que [isReady] vale.
void openHubMosaicPreparedRoute<T>(
  BuildContext context, {
  required String routeName,
  required ProviderListenable<T> provider,
  required void Function(ProviderContainer container) prepare,
  bool Function(T value)? isReady,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  final delegate = GoRouter.of(context).routerDelegate;
  late final ProviderSubscription<T> hold;
  var prepared = false;
  var covered = false;
  var released = false;

  void release() {
    if (released) return;
    released = true;
    hold.close();
  }

  void prepareOnce() {
    if (prepared || released) return;
    prepared = true;
    prepare(container);
    if (covered) release();
  }

  bool ready(T value) => isReady?.call(value) ?? true;

  hold = container.listen<T>(provider, (_, next) {
    // Fora da notificação em curso, mas ainda antes do próximo quadro.
    if (!prepared && ready(next)) scheduleMicrotask(prepareOnce);
  });
  if (ready(hold.read())) prepareOnce();

  Future<void> releaseWhenMounted() async {
    // Um quadro para a rota entrar e outro para a tela já estar ouvindo.
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    covered = true;
    if (prepared) release();
  }

  void onRouteChanged() {
    delegate.removeListener(onRouteChanged);
    unawaited(releaseWhenMounted());
  }

  delegate.addListener(onRouteChanged);
  unawaited(context.pushNamed(routeName).whenComplete(release));
}
