/// Domínios oficiais do nexaGO — fonte única dos links que o app abre,
/// compartilha e aceita como Universal / App Link.
///
/// Histórico: `nexago.app` nunca foi registrado (NXDOMAIN) e `voleigo.com.br`
/// ficou com o certificado HTTPS expirado. Ambos foram aposentados; qualquer
/// link novo sai daqui, nunca escrito à mão na feature.
abstract final class AppDomains {
  AppDomains._();

  /// Portal do atleta. É o destino dos links compartilháveis porque serve as
  /// rotas `torneios/:id`, `torneios/:id/inscricao` e `ligas/:id` lendo o
  /// Firestore ao vivo — torneio recém-publicado abre na hora. Também é quem
  /// serve `/.well-known/apple-app-site-association` e `assetlinks.json`, então
  /// é o único host que o sistema operacional entrega pro app.
  static const String athletePortalHost = 'atleta.nexago.com.br';
  static const String athletePortal = 'https://$athletePortalHost';

  /// Site institucional. Export estático (conteúdo congela no build), então
  /// serve só páginas fixas: legais e download do app.
  static const String siteHost = 'nexago.com.br';
  static const String site = 'https://$siteHost';
}

/// Links compartilháveis pelo app.
///
/// Toda rota daqui precisa existir nos dois lados: no portal do atleta (que
/// atende quem não tem o app) e no GoRouter do app (que atende o Universal
/// Link). Ver `resolveAppDeepLinkPath`.
abstract final class AppShareLinks {
  AppShareLinks._();

  static String tournament(String tournamentId) =>
      '${AppDomains.athletePortal}/torneios/$tournamentId';

  /// Inscrição do torneio, o mesmo link que o painel web do organizador gera
  /// para o torneio "por link". Com o app instalado abre a inscrição nele; sem
  /// o app, o portal atende.
  static String tournamentRegistration(String tournamentId) =>
      '${tournament(tournamentId)}/inscricao';

  static String league(String leagueId) =>
      '${AppDomains.athletePortal}/ligas/$leagueId';

  /// Página de reserva da arena (`/reservar/:arenaId`). Reivindicado como
  /// App/Universal Link: quem tem o app cai no detalhe da arena; sem o app, o
  /// portal atende.
  static String arenaBooking(String arenaId) =>
      '${AppDomains.athletePortal}/reservar/${Uri.encodeComponent(arenaId)}';

  /// Sorteio nexaGO (`/sorteios/:raffleId`), público no portal. Com
  /// [refCode], vira o link pessoal de indicação (`?ref=`). Reivindicado só no
  /// Android por enquanto (o AASA do iOS ganha `/sorteios/*` quando o app com
  /// a rota estiver nas lojas); sem o app, o portal atende.
  static String raffle(String raffleId, {String? refCode}) {
    final base =
        '${AppDomains.athletePortal}/sorteios/${Uri.encodeComponent(raffleId)}';
    final ref = refCode?.trim() ?? '';
    return ref.isEmpty ? base : '$base?ref=${Uri.encodeQueryComponent(ref)}';
  }

  /// Perfil público do organizador no portal do atleta. Exceção à regra acima, de
  /// propósito: `/organizadores/**` NÃO é reivindicado como App Link (nem no
  /// AndroidManifest nem no AASA), então o link abre o portal — o app publicado
  /// não tem a tela e engoliria o link.
  static String organizerProfile(String organizerId) =>
      '${AppDomains.athletePortal}/organizadores/$organizerId';

  /// Perfil público da equipe (ou dupla) no portal do atleta — o QR do card
  /// de compartilhar. Mesma exceção do organizador: `/equipes/**` não é
  /// reivindicado como App Link, então abre o portal.
  static String teamProfile(String teamId) =>
      '${AppDomains.athletePortal}/equipes/$teamId';

  /// Post do blog no site (`/blog/:slug`, lido ao vivo do Firestore).
  /// Exceção à regra acima: o site não é App Link, então o link abre a web.
  static String blogPost(String slug) => '${AppDomains.site}/blog/$slug';

  /// Convite genérico pra conhecer/baixar o app (indicação, Sand Rank).
  static const String appDownload = AppDomains.site;
}
