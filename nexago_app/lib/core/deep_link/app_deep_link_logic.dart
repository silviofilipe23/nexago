import 'app_domains.dart';

/// Hosts HTTPS aceitos para Universal / App Links do app mobile.
///
/// Só vale host que sirva de fato `/.well-known/apple-app-site-association` e
/// `assetlinks.json` — sem esses arquivos o sistema operacional nunca entrega
/// o link pro app. Hoje isso é o portal do atleta, que também é quem serve o
/// convite de dupla por link (prefixo `/convite-dupla`), a página de reserva
/// da arena (`/reservar/:arenaId`), a página e a inscrição do torneio
/// (`/torneios/:id` e `/torneios/:id/inscricao`) e o sorteio nexaGO
/// (`/sorteios/:id`, só no Android por enquanto) — ver [resolveAppDeepLinkPath] e o
/// `AndroidManifest`; o resto do portal continua abrindo no navegador.
const kAppDeepLinkHosts = {AppDomains.athletePortalHost};

/// Resolve uma URI externa para um path interno do GoRouter.
///
/// Ex.: `https://atleta.nexago.com.br/torneios/abc/inscricao` → `/torneios/abc/inscricao`
String? resolveAppDeepLinkPath(Uri uri) {
  final segments = _deepLinkPathSegments(uri);
  if (segments == null || segments.isEmpty) return null;

  if (segments.first == 'convite' && segments.length >= 2) {
    return _withQuery('/convite/${segments[1]}', uri);
  }

  if (segments.first == 'torneios-convite' && segments.length >= 2) {
    return _withQuery('/torneios-convite/${segments[1]}', uri);
  }

  // Convite de dupla por link (parceiro ainda sem conta). A query carrega o
  // contexto (`ref`, `de`) que o cadastro/onboarding consome, então preservá-la
  // não é detalhe: é o que liga a indicação a quem convidou.
  if (segments.first == 'convite-dupla' && segments.length >= 2) {
    return _withQuery('/convite-dupla/${segments[1]}', uri);
  }

  // Sorteio nexaGO (`AppShareLinks.raffle`): a query leva o `ref` da
  // indicação, que o `joinRaffle` credita a quem mandou o link. Sem id, a
  // lista.
  if (segments.first == 'sorteios') {
    if (segments.length < 2) return '/sorteios';
    return _withQuery('/sorteios/${Uri.encodeComponent(segments[1])}', uri);
  }

  if (segments.first == 'torneios' && segments.length >= 2) {
    return _withQuery('/${segments.join('/')}', uri);
  }

  // Toque no widget "Próximo jogo" da tela inicial: `nexago://agenda`. A rota
  // antiga de Minhas reservas é quem troca o shell para a aba Agenda.
  if (segments.first == 'agenda' && uri.scheme == 'nexago') {
    return '/my-bookings';
  }

  // Toque na Live Activity da reserva: `nexago://reserva/:id` (detalhe) e
  // `nexago://reserva/:id/placar` (fim de jogo, "Lançar placar"). Singular de
  // propósito: `reservar/` é a página da arena no portal.
  if (segments.first == 'reserva' && uri.scheme == 'nexago') {
    if (segments.length < 2) return null;
    final id = Uri.encodeComponent(segments[1]);
    if (segments.length >= 3 && segments[2] == 'placar') {
      return '/reservar/placar/$id';
    }
    return '/booking/$id/details';
  }

  if (segments.first == 'reservar' && segments.length >= 2) {
    return _arenaBookingPath(segments, uri);
  }

  // Retrospectiva anual: `nexago://retrospectiva/2026` (só pelo esquema do
  // app; o portal ainda não tem essa página). Sem ano válido, não resolve.
  if (segments.first == 'retrospectiva' && uri.scheme == 'nexago') {
    final year = segments.length >= 2 ? int.tryParse(segments[1]) : null;
    return year == null ? null : '/athlete/retrospectiva/$year';
  }

  // Loja: só pelo esquema do app (`nexago://loja`). O `/loja` HTTPS é do
  // portal e segue abrindo no navegador. Produto: `produto/:id` ou `p/:id`
  // (o caminho curto do link do portal); `pedidos` e `pedidos/:id` (Meus
  // pedidos). Subcaminho desconhecido cai na vitrine em vez da tela de erro
  // do router.
  if (segments.first == 'loja' && uri.scheme == 'nexago') {
    if (segments.length >= 3 &&
        (segments[1] == 'produto' || segments[1] == 'p')) {
      return '/loja/produto/${Uri.encodeComponent(segments[2])}';
    }
    if (segments.length >= 2 && segments[1] == 'carrinho') {
      return '/loja/carrinho';
    }
    if (segments.length >= 2 && segments[1] == 'pedidos') {
      return segments.length >= 3
          ? '/loja/pedidos/${Uri.encodeComponent(segments[2])}'
          : '/loja/pedidos';
    }
    return _withQuery('/loja', uri);
  }

  return null;
}

/// Página de reserva da arena no portal (`/reservar/:arenaId/**`, ver
/// `AppShareLinks.arenaBooking`) → detalhe da arena no app.
///
/// As etapas do fluxo do portal (`agendar`, `pagamento`) dependem de estado
/// que o link não carrega (horário escolhido, Pix), então recomeçam pela
/// arena. A sessão de Clubinho tem tela própria no app (`/clubinho/:id`).
String _arenaBookingPath(List<String> segments, Uri uri) {
  if (segments.length >= 4 && segments[2] == 'clubinho') {
    return '/clubinho/${Uri.encodeComponent(segments[3])}';
  }
  return _withQuery('/arena/${Uri.encodeComponent(segments[1])}', uri);
}

List<String>? _deepLinkPathSegments(Uri uri) {
  if (uri.scheme == 'nexago') {
    if (uri.host == 'mercadopago') return null;
    if (uri.host == 'torneios') {
      return ['torneios', ...uri.pathSegments.where((s) => s.isNotEmpty)];
    }
    if (uri.host == 'reservar') {
      return ['reservar', ...uri.pathSegments.where((s) => s.isNotEmpty)];
    }
    if (uri.host == 'convite-dupla') {
      return ['convite-dupla', ...uri.pathSegments.where((s) => s.isNotEmpty)];
    }
    if (uri.host == 'sorteios') {
      return ['sorteios', ...uri.pathSegments.where((s) => s.isNotEmpty)];
    }
    if (uri.host == 'loja') {
      return ['loja', ...uri.pathSegments.where((s) => s.isNotEmpty)];
    }
    if (uri.host == 'agenda') return const ['agenda'];
    if (uri.host == 'retrospectiva') {
      return ['retrospectiva', ...uri.pathSegments.where((s) => s.isNotEmpty)];
    }
    if (uri.host == 'reserva') {
      return ['reserva', ...uri.pathSegments.where((s) => s.isNotEmpty)];
    }
    return uri.pathSegments.where((s) => s.isNotEmpty).toList();
  }

  if (uri.scheme == 'https' || uri.scheme == 'http') {
    final host = uri.host.toLowerCase();
    if (!kAppDeepLinkHosts.contains(host)) return null;
    return uri.pathSegments.where((s) => s.isNotEmpty).toList();
  }

  return null;
}

String _withQuery(String path, Uri uri) {
  if (uri.query.isEmpty) return path;
  return '$path?${uri.query}';
}

/// O retorno OAuth do Mercado Pago é o único lugar que ainda conhece
/// `voleigo.com.br`: quem escolhe o destino é a Cloud Function
/// `mercadoPagoOAuthReturnBase`, não o app. Trocar aqui sem trocar lá (e sem
/// reconfigurar as URLs no painel do Mercado Pago) derruba a conexão de conta
/// do gestor de arena — por isso fica como está até a CF migrar.
bool isMercadoPagoOAuthDeepLink(Uri uri) {
  if (uri.scheme == 'nexago' && uri.host == 'mercadopago') return true;
  if (uri.scheme == 'https' || uri.scheme == 'http') {
    final segments = uri.pathSegments;
    return (uri.host == 'voleigo.com.br' || uri.host == 'www.voleigo.com.br') &&
        segments.length >= 2 &&
        segments[0] == 'arena' &&
        segments[1] == 'mercadopago';
  }
  return false;
}

// ── Deep link entregue ao go_router pelo próprio Flutter ──────────────────

/// O deep linking nativo do Flutter (ligado por padrão desde o 3.27) repassa a
/// URL inteira ao go_router. No iOS ele é o ÚNICO caminho que entrega o link:
/// o app roda com UIScene e o `app_links` 6.x só escuta o AppDelegate. Crua,
/// `nexago://loja/produto/x` vira host `loja` + path `/produto/x`, não casa com
/// rota nenhuma e cai no "Page Not Found".
///
/// Link externo do app (esquema `nexago` ou host de [kAppDeepLinkHosts]) →
/// o caminho interno de [resolveAppDeepLinkPath], ou [fallback] quando o link
/// não tem destino conhecido. `null` = não é link externo (rota interna comum)
/// ou é o retorno OAuth do Mercado Pago, que segue o tratamento próprio.
String? externalDeepLinkLocation(Uri uri, {required String fallback}) {
  final appScheme = uri.scheme == 'nexago';
  final appHost = (uri.scheme == 'https' || uri.scheme == 'http') &&
      kAppDeepLinkHosts.contains(uri.host.toLowerCase());
  if (!appScheme && !appHost) return null;
  if (isMercadoPagoOAuthDeepLink(uri)) return null;
  return resolveAppDeepLinkPath(uri) ?? fallback;
}

/// Para onde vai um deep link já traduzido, conforme a sessão.
enum DeepLinkLanding {
  /// Sessão pronta (ou rota pública): abre o destino.
  direct,

  /// Sessão ainda assentando: guarda o destino e espera no loading — é o
  /// pós-login (`resolvePostLoginDestination`) que o consome. Abrir direto
  /// perderia o destino no desvio para `/auth/loading`.
  afterLoading,

  /// Sem sessão: guarda o destino e vai ao login (igual a
  /// `navigateFromDeepLink`).
  afterLogin,
}

DeepLinkLanding deepLinkLanding({
  required String path,
  required bool authLoading,
  required bool signedIn,
  required bool bootstrapPending,
}) {
  if (path.startsWith('/convite/')) return DeepLinkLanding.direct;
  if (authLoading) return DeepLinkLanding.afterLoading;
  if (!signedIn) return DeepLinkLanding.afterLogin;
  return bootstrapPending
      ? DeepLinkLanding.afterLoading
      : DeepLinkLanding.direct;
}
