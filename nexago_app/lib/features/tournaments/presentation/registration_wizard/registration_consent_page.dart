import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show FocusSemanticEvent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/layout/nexa_content_width.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../../core/ui/app_status_views.dart';
import '../../../../core/ui/nexa_async_view.dart';
import '../../../../core/ui/toast/app_toast_dock.dart';
import '../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale;
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../auth/auth_legal_urls.dart';
import '../../domain/registration_consent.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_poster_header.dart' show tournamentDaysTitle;
import '../widgets/registration_wizard/consent/consent_accept_tile.dart';
import '../widgets/registration_wizard/consent/consent_details_section.dart';
import '../widgets/registration_wizard/consent/consent_dock.dart';
import '../widgets/registration_wizard/consent/consent_header.dart';
import '../widgets/registration_wizard/consent/consent_look.dart';
import '../widgets/registration_wizard/consent/consent_marketing_tile.dart';
import '../widgets/registration_wizard/consent/consent_receives.dart';
import '../widgets/registration_wizard/consent/consent_spark.dart';
import '../widgets/registration_wizard/consent/consent_stage.dart';
import '../widgets/registration_wizard/consent/consent_top_bar.dart';
import '../widgets/tournament_poster/poster_regulation_sheet.dart';

/// Quanto a gravação do opt-in pode segurar o avanço. Sem rede o Firestore
/// guarda a escrita e o Future não termina: ela sobe sozinha depois.
const Duration _marketingSaveLimit = Duration(seconds: 4);

/// Passo 2 do wizard: o consentimento LGPD.
///
/// Os dois aceites obrigatórios (dados + imagem) são as duas METADES do
/// mesmo termo que já existe — dar os dois manda o mesmo
/// `lgpdAccepted: true` que a callable já espera, carregado na URL das
/// condições (`lgpd=1`). O interruptor de marketing é consentimento de
/// PLATAFORMA, não do evento: grava `marketingOptIn` direto no perfil do
/// atleta, fora do fluxo de inscrição — falhar ali nunca trava o avanço,
/// porque o aceite que IMPORTA pra inscrição é o do termo.
class RegistrationConsentPage extends ConsumerStatefulWidget {
  const RegistrationConsentPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
  });

  final String tournamentId;
  final String categoryId;

  @override
  ConsumerState<RegistrationConsentPage> createState() =>
      _RegistrationConsentPageState();
}

class _RegistrationConsentPageState
    extends ConsumerState<RegistrationConsentPage> {
  // Os dois obrigatórios começam SEM aceite. Consentimento pré-marcado é o
  // exemplo clássico de consentimento inválido sob a LGPD (art. 8) — o aceite
  // tem de ser ato afirmativo do titular.
  final Set<ConsentTerm> _given = {};

  /// O que o atleta escolheu no interruptor; `null` = não tocou, vale o salvo.
  bool? _marketingChosen;

  /// Fica ligado até a tela de condições cobrir esta: um segundo toque no meio
  /// da transição empilharia duas.
  bool _saving = false;

  /// A doca chamou: o que falta fica aceso por um instante.
  bool _calling = false;
  Timer? _callTimer;

  bool _detailsOpen = false;
  bool _detailsMounted = false;

  final _scroll = ScrollController();
  final _tileKeys = {for (final term in ConsentTerm.values) term: GlobalKey()};
  final _markKeys = {for (final term in ConsentTerm.values) term: GlobalKey()};
  final _dockKey = GlobalKey();
  final _detailsKey = GlobalKey();
  final _sparkKey = GlobalKey<ConsentSparkState>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == false) _saving = false;
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  MarketingOptInChoice _marketing(bool? saved) =>
      MarketingOptInChoice(saved: saved, chosen: _marketingChosen);

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse(AuthLegalUrls.privacyUrl);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showAppSnackBar(context, 'Não foi possível abrir o link.', isError: true);
    }
  }

  void _openTournamentRegulation(TournamentDetail tournament) {
    final text = tournament.regulationsText?.trim() ?? '';
    if (text.isEmpty) {
      showAppSnackBar(
        context,
        'O organizador ainda não publicou o regulamento deste torneio.',
        isError: true,
      );
      return;
    }
    showPosterRegulationSheet(context, text: text);
  }

  void _exit() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.goNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': widget.tournamentId},
    );
  }

  void _setConsent(ConsentTerm term, bool given) {
    setState(() {
      given ? _given.add(term) : _given.remove(term);
      if (missingConsents(_given).isEmpty) _stopCalling();
    });
    if (!given) {
      HapticFeedback.selectionClick();
      return;
    }
    missingConsents(_given).isEmpty
        ? HapticFeedback.mediumImpact()
        : HapticFeedback.lightImpact();
    _flySpark(term);
  }

  /// A luz do aceite sai da marca e vai encher a doca.
  void _flySpark(ConsentTerm term) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final mark = _boxOf(_markKeys[term]!);
    final dock = _boxOf(_dockKey);
    if (mark == null || dock == null) return;
    final reach = _given.length / ConsentTerm.values.length;
    _sparkKey.currentState?.fly(
      from: mark.localToGlobal(mark.size.center(Offset.zero)),
      to: dock.localToGlobal(
        Offset(dock.size.width * reach - 12, dock.size.height / 2),
      ),
    );
  }

  void _setMarketing(bool value) {
    HapticFeedback.selectionClick();
    setState(() => _marketingChosen = value);
  }

  /// Tocar na doca com aceite faltando: leva até ele e o acende.
  void _showMissing() {
    final missing = missingConsents(_given);
    if (missing.isEmpty) return;
    HapticFeedback.lightImpact();
    _callTimer?.cancel();
    _callTimer = Timer(
      ConsentLook.call,
      () => mounted ? setState(_stopCalling) : null,
    );
    setState(() => _calling = true);

    final tile = _boxOf(_tileKeys[missing.first]!);
    final dock = _boxOf(_dockKey);
    if (tile == null || dock == null || !_scroll.hasClients) return;
    // Onde o cartão está com a tela no alto: se ali ele cabe acima da doca,
    // volta para o alto; senão para logo abaixo da barra.
    final top = tile.localToGlobal(Offset.zero).dy + _scroll.offset;
    final dockTop = dock.localToGlobal(Offset.zero).dy;
    final fitsAtTop = top + tile.size.height <= dockTop;
    _scrollTo(fitsAtTop ? 0 : top - ConsentTopBar.extentOf(context) - 8);
    tile.sendSemanticsEvent(const FocusSemanticEvent());
  }

  void _stopCalling() {
    _callTimer?.cancel();
    _calling = false;
  }

  Future<void> _toggleDetails() async {
    HapticFeedback.selectionClick();
    final open = !_detailsOpen;
    setState(() {
      _detailsOpen = open;
      if (open) _detailsMounted = true;
    });
    if (open) {
      await WidgetsBinding.instance.endOfFrame;
      final section = _boxOf(_detailsKey);
      if (!mounted || section == null) return;
      await _scrollTo(
        section.localToGlobal(Offset.zero).dy +
            _scroll.offset -
            ConsentTopBar.extentOf(context) -
            8,
      );
      return;
    }
    // Primeiro a rolagem volta para onde vai ser o fim da tela; só então o
    // conteúdo sai. Na ordem inversa a tela daria um pulo.
    final content =
        (_boxOf(_detailsKey)?.size.height ?? 0) - ConsentLook.minTarget;
    final end = _scroll.position.maxScrollExtent - content;
    if (_scroll.offset > end) await _scrollTo(end);
    if (mounted && !_detailsOpen) setState(() => _detailsMounted = false);
  }

  Future<void> _scrollTo(double offset) async {
    if (!_scroll.hasClients) return;
    final target = offset.clamp(0.0, _scroll.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
      return;
    }
    await _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 360),
      curve: ConsentLook.curve,
    );
  }

  static RenderBox? _boxOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  /// Grava o opt-in de marketing (best-effort, só se o atleta o mudou) e segue
  /// pras condições carregando o aceite do termo na URL — é assim que ele
  /// atravessa até a callable, no próximo passo.
  Future<void> _confirm() async {
    if (_saving || missingConsents(_given).isNotEmpty) return;
    setState(() => _saving = true);
    final optIn = _marketing(
      ref.read(athleteProfileProvider).valueOrNull?.marketingOptIn,
    ).pendingWrite;
    final uid = ref.read(authServiceProvider).currentUser?.uid ?? '';
    if (uid.isNotEmpty && optIn != null) {
      try {
        await ref
            .read(athleteProfileRepositoryProvider)
            .saveMarketingOptIn(uid: uid, optIn: optIn)
            .timeout(_marketingSaveLimit);
      } catch (_) {
        // O opt-in de marketing não pode travar a inscrição: falhou, segue.
        // O aceite que IMPORTA é o do termo, e ele viaja na callable.
      }
    }
    if (!mounted) return;
    unawaited(
      context.pushNamed(
        AppRouteNames.tournamentRegistrationTerms,
        pathParameters: {'tournamentId': widget.tournamentId},
        queryParameters: {'categoryId': widget.categoryId, 'lgpd': '1'},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tournamentAsync = ref.watch(
      tournamentDetailProvider(widget.tournamentId),
    );

    // Mesma guarda da tela 1 (`registration_category_page.dart`): SÓ
    // `hasError`, sem `&& !hasValue` — erro numa assinatura já estabelecida
    // preserva o valor anterior no mesmo `AsyncValue`
    // (`AsyncError.copyWithPrevious`), e o `.when()` do `NexaAsyncView` cai
    // no ramo de erro mesmo assim. Resolver ANTES do `NexaAsyncView` evita
    // que esse caso escape sem `Scaffold`.
    if (tournamentAsync.hasError) {
      return _wizardChrome(
        context,
        AppErrorView(
          title: 'Não foi possível carregar',
          message: 'Não foi possível carregar o torneio.',
          onRetry: () =>
              ref.invalidate(tournamentDetailProvider(widget.tournamentId)),
        ),
      );
    }

    return NexaAsyncView<TournamentDetail?>(
      value: tournamentAsync,
      onRetry: () =>
          ref.invalidate(tournamentDetailProvider(widget.tournamentId)),
      errorTitle: 'Não foi possível carregar',
      errorMessage: 'Não foi possível carregar o torneio.',
      skeleton: _wizardChrome(context, const AppLoadingView()),
      emptyWhen: (value) => value == null,
      empty: _wizardChrome(
        context,
        AppEmptyView(
          icon: Icons.privacy_tip_outlined,
          title: 'Torneio não encontrado',
          subtitle: 'Ele pode ter sido removido ou o link está desatualizado.',
          actionLabel: 'Voltar',
          onAction: _exit,
        ),
      ),
      data: (tournament) => SumulaTextScale(
        child: Builder(builder: (context) => _page(context, tournament!)),
      ),
    );
  }

  Widget _page(BuildContext context, TournamentDetail tournament) {
    final colors = context.themeColors;
    return Stack(
      children: [
        Scaffold(
          backgroundColor: colors.isDark ? JogarLook.ground : colors.canvas,
          extendBody: true,
          body: NexaReadableInset(
            builder: (context, inset) => Stack(
              children: [
                Positioned.fill(child: _content(context, tournament, inset)),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ConsentTopBar(
                    controller: _scroll,
                    inset: inset,
                    tournamentName: tournament.name,
                    enabled: !_saving,
                    onBack: _exit,
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: AppToastDockAnchor(
            child: ConsentDock(
              buttonKey: _dockKey,
              missing: missingConsents(_given),
              calling: _calling,
              saving: _saving,
              onMissing: _showMissing,
              onConfirm: _confirm,
              onCancel: _exit,
            ),
          ),
        ),
        Positioned.fill(child: ConsentSpark(key: _sparkKey)),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    TournamentDetail tournament,
    double inset,
  ) {
    final profileAsync = ref.watch(athleteProfileProvider);
    // `.value` relança o erro da leitura; aqui falhar é só não ter perfil.
    final profile = profileAsync.valueOrNull;
    final marketing = _marketing(profile?.marketingOptIn);
    final shared = OrganizerSharedData.of(
      profile,
      tournamentSport: tournament.sport,
    );
    final category = tournament.categoryOffers
        .where((offer) => offer.id == widget.categoryId)
        .firstOrNull
        ?.name
        .trim();
    final hasCategory = category != null && category.isNotEmpty;
    final gutter = EdgeInsets.symmetric(horizontal: ConsentLook.gutter + inset);

    return SingleChildScrollView(
      controller: _scroll,
      // Sem o repique do iOS: ele descolaria a capa do alto da tela.
      physics: const ClampingScrollPhysics(),
      // O corpo passa por trás da doca; a altura dela chega como padding.
      // Recolhida, a última linha tem folga própria e encosta no botão.
      padding: EdgeInsets.only(
        bottom:
            MediaQuery.paddingOf(context).bottom +
            (_detailsMounted ? 16 : -ConsentDock.fade),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConsentStageBackdrop(
            coverUrl: tournament.imageUrl,
            sport: tournament.sport,
            top: ConsentTopBar.topOf(context),
            inset: inset,
            given: _given.length,
            child: Padding(
              padding: gutter.copyWith(top: ConsentTopBar.topOf(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConsentHeader(
                    tournamentName: tournament.name,
                    details: [
                      tournamentDaysTitle(tournament),
                      if (hasCategory) category,
                    ].join(' · '),
                  ),
                  const SizedBox(height: 16),
                  ConsentReceivesStrip(
                    shared: shared,
                    loading: profileAsync.isLoading && !profileAsync.hasValue,
                    enabled: !_saving,
                    onTap: () => showConsentReceivesSheet(
                      context,
                      tournamentName: tournament.name,
                      shared: shared,
                      category: hasCategory ? category : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: gutter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                for (final term in ConsentTerm.values) ...[
                  if (term != ConsentTerm.values.first)
                    const SizedBox(height: 3),
                  KeyedSubtree(
                    key: _tileKeys[term],
                    child: ConsentAcceptTile(
                      key: Key('consent-${term.name}'),
                      term: term,
                      accepted: _given.contains(term),
                      calling: _calling,
                      enabled: !_saving,
                      onChanged: (given) => _setConsent(term, given),
                      markKey: _markKeys[term]!,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                ConsentMarketingTile(
                  key: const Key('consent-marketing'),
                  value: marketing.value,
                  enabled: !_saving,
                  onChanged: _setMarketing,
                ),
                ConsentDetailsSection(
                  key: _detailsKey,
                  expanded: _detailsOpen,
                  showContent: _detailsMounted,
                  enabled: !_saving,
                  onToggle: _toggleDetails,
                  onPrivacyPolicy: _openPrivacyPolicy,
                  onRegulation: () => _openTournamentRegulation(tournament),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Casca mínima para os estados de carregando/erro/vazio: `Scaffold` +
/// `SafeArea`, igual à tela 1 (`registration_category_page.dart`). Só usada
/// em `skeleton`/`empty`/erro — o ramo `data` já devolve o próprio `Scaffold`.
Widget _wizardChrome(BuildContext context, Widget child) {
  return Scaffold(
    backgroundColor: context.themeColors.canvas,
    body: NexaReadableInset(
      builder: (_, inset) => Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: SafeArea(child: child),
      ),
    ),
  );
}
