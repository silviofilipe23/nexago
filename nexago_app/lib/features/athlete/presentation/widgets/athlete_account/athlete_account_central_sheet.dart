import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/active_role_providers.dart';
import '../../../../../core/auth/app_mobile_role.dart';
import '../../../../../core/sports/sport_catalog.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arena_contract/application/arena_contract_providers.dart';
import '../../../../athlete_billing/application/athlete_billing_providers.dart';
import '../../../../athlete_billing/domain/athlete_billing.dart';
import '../../../domain/athlete_display_name.dart';
import '../../../domain/athlete_profile_providers.dart';
import '../../../domain/athlete_quest/athlete_quest_logic.dart';
import '../../../domain/gamification_providers.dart';
import '../../../domain/sand_rank/sand_rank_providers.dart';
import '../../sand_rank/widgets/sand_rank_avatar_frame.dart';
import '../athlete_home/athlete_home_hero.dart' show athleteHomeHeroAssetFor;
import '../athlete_profile_avatar.dart';
import 'athlete_account_pass_card.dart';
import 'athlete_account_roles.dart';
import 'athlete_account_tiles.dart';

/// O que o atleta escolheu na Central da conta.
enum AthleteAccountAction {
  profile,
  billing,
  contract,
  settings,
  invite,
  editProfile,
  appearance,
  help,
  signOut,
  switchRole,
}

/// Escolha devolvida pela Central; [role] só vem com
/// [AthleteAccountAction.switchRole].
typedef AthleteAccountChoice = ({
  AthleteAccountAction action,
  AppMobileRole? role,
});

/// Quem é o atleta, do jeito que a Central mostra (cartão e topo compacto).
class AthleteAccountIdentityView {
  const AthleteAccountIdentityView({
    required this.identity,
    required this.initials,
    this.avatarUrl,
    this.sandRankEnabled = false,
    this.sandRankFrameId,
  });

  final AccountIdentity identity;
  final String initials;
  final String? avatarUrl;
  final bool sandRankEnabled;
  final String? sandRankFrameId;
}

/// Junta perfil, XP e moldura do Sand Rank num valor só — um ponto único para
/// a Central observar (e para os testes trocarem).
final athleteAccountIdentityProvider =
    Provider.autoDispose<AthleteAccountIdentityView>((ref) {
  final profile = ref.watch(athleteProfileProvider).valueOrNull;
  final summary = ref.watch(gamificationSummaryProvider).valueOrNull;
  final sandRankEnabled =
      ref.watch(sandRankEnabledProvider).valueOrNull ?? false;
  final frameId = sandRankEnabled
      ? ref.watch(sandRankCosmeticsProvider).valueOrNull?.frameId
      : null;

  final level = summary == null ? 1 : gamificationDisplayLevel(summary);
  final sportRaw = profile?.primarySportFirestoreId ?? profile?.sport;
  final sport = SportCatalog.labelOf(sportRaw);

  return AthleteAccountIdentityView(
    identity: AccountIdentity(
      name: profile == null ? 'Atleta' : athleteDisplayName(profile),
      tagline: sport == null ? 'Nível $level' : '$sport · Nível $level',
      level: level,
      xp: summary?.xpInCurrentLevel ?? 0,
      xpGoal: 100,
      artAsset: athleteHomeHeroAssetFor(profile?.gender, sport: sportRaw),
    ),
    initials: profile == null ? '?' : athleteInitials(profile),
    avatarUrl: profile?.avatarUrl,
    sandRankEnabled: sandRankEnabled,
    sandRankFrameId: frameId,
  );
});

/// Central da conta: a folha que abre do avatar na Início do atleta.
///
/// Quase tela cheia, com o cartão do atleta no topo, a grade de blocos
/// (Cobranças cresce e muda de tom quando há pendência), os papéis do usuário
/// e a lista do rodapé. Só devolve a escolha ([AthleteAccountChoice]); quem
/// navega é quem abriu.
class AthleteAccountCentralSheet extends ConsumerStatefulWidget {
  const AthleteAccountCentralSheet({super.key});

  @override
  ConsumerState<AthleteAccountCentralSheet> createState() =>
      _AthleteAccountCentralSheetState();
}

class _AthleteAccountCentralSheetState
    extends ConsumerState<AthleteAccountCentralSheet> {
  static const double _barHeight = 56;

  /// Rolagem a partir da qual o nome do cartão já saiu de vista.
  static const double _compactAfter = 112;

  final _scroll = ScrollController();
  bool _compact = false;
  bool _atEnd = true;
  AppMobileRole? _selectedRole;
  bool _switching = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final compact = position.pixels > _compactAfter;
    final atEnd = position.pixels >= position.maxScrollExtent - 24;
    if (compact != _compact || atEnd != _atEnd) {
      setState(() {
        _compact = compact;
        _atEnd = atEnd;
      });
    }
  }

  void _choose(AthleteAccountAction action) {
    if (_switching) return;
    Navigator.of(context)
        .pop<AthleteAccountChoice>((action: action, role: null));
  }

  void _pickRole(AppMobileRole role, AppMobileRole active) {
    if (_switching) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedRole = role == active ? null : role);
    // O botão de confirmar entra por cima do fim da lista: reavalia o véu.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
  }

  void _confirmRole() {
    final role = _selectedRole;
    if (role == null || _switching) return;
    HapticFeedback.mediumImpact();
    // O botão fica em "Entrando como…" enquanto a folha desce; a troca em si
    // é de quem abriu, que continua vivo depois que a folha fecha.
    setState(() => _switching = true);
    Navigator.of(context).pop<AthleteAccountChoice>(
      (action: AthleteAccountAction.switchRole, role: role),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final view = ref.watch(athleteAccountIdentityProvider);
    final billing = ref.watch(athleteChargesSummaryProvider);
    final billingState = AccountBillingState.of(billing);
    final hasContract = ref.watch(hasArenaContractProvider).valueOrNull == true;
    final arenaName = hasContract
        ? ref
            .watch(athleteArenaContractsProvider)
            .valueOrNull
            ?.firstOrNull
            ?.arenaName
            .trim()
        : null;
    final roles =
        ref.watch(availableMobileRolesProvider).valueOrNull ?? const [];
    final activeRole =
        ref.watch(activeMobileRoleProvider) ?? AppMobileRole.athlete;
    final showRoles = roles.length > 1;
    final selectedRole = showRoles ? _selectedRole : null;

    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final dockVisible = selectedRole != null;
    // Respiro do pé: o indicador de início do iPhone já conta como margem.
    final foot = math.max(bottomInset, 16.0);
    final listBottom = (dockVisible ? 88.0 : 18.0) + foot;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Deixa uma fresta da Início em cima: é folha, não tela nova.
        final height = math.max(320.0, constraints.maxHeight - 16);
        return SizedBox(
          height: height,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: ColoredBox(
              color: colors.surfaceSheet,
              child: Stack(
                children: [
                  Positioned.fill(
                    // Poucos blocos, todos montados de uma vez: sem lista
                    // preguiçosa o leitor de tela enxerga o rodapé inteiro.
                    child: SingleChildScrollView(
                      key: const Key('athlete-account-scroll'),
                      controller: _scroll,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        _barHeight,
                        16,
                        listBottom,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AccountPassCard(
                            key: const Key('athlete-account-profile'),
                            identity: view.identity,
                            avatar: _AccountAvatar(view: view, slot: 72),
                            onTap: () => _choose(AthleteAccountAction.profile),
                          ),
                          const SizedBox(height: 12),
                          _BlocksGrid(
                            billing: billing,
                            state: billingState,
                            hasContract: hasContract,
                            arenaName: arenaName,
                            onChoose: _choose,
                          ),
                          const SizedBox(height: 12),
                          AccountWideRow(
                            key: const Key('athlete-account-invite'),
                            icon: Icons.person_add_alt_1_outlined,
                            iconColor: colors.invite,
                            title: 'Convidar amigos',
                            trailing: AccountPill(
                              label: '+50 XP',
                              background: colors.invite.withValues(alpha: 0.16),
                              foreground: colors.invite,
                            ),
                            onTap: () => _choose(AthleteAccountAction.invite),
                          ),
                          if (showRoles) ...[
                            const SizedBox(height: 20),
                            AccountRolesSection(
                              roles: roles,
                              active: activeRole,
                              selected: selectedRole,
                              enabled: !_switching,
                              onPick: (role) => _pickRole(role, activeRole),
                            ),
                          ],
                          const SizedBox(height: 20),
                          AccountListGroup(
                            items: [
                              AccountListItem(
                                key: const Key('athlete-account-edit-profile'),
                                icon: Icons.edit_outlined,
                                label: 'Editar perfil',
                                onTap: () =>
                                    _choose(AthleteAccountAction.editProfile),
                              ),
                              AccountListItem(
                                key: const Key('athlete-account-appearance'),
                                icon: Icons.dark_mode_outlined,
                                label: 'Aparência',
                                onTap: () =>
                                    _choose(AthleteAccountAction.appearance),
                              ),
                              AccountListItem(
                                key: const Key('athlete-account-help'),
                                icon: Icons.help_outline_rounded,
                                label: 'Ajuda e suporte',
                                onTap: () => _choose(AthleteAccountAction.help),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          AccountSignOutRow(
                            key: const Key('athlete-account-sign-out'),
                            onTap: () => _choose(AthleteAccountAction.signOut),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Véu do pé: avisa que tem mais embaixo.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 44 + bottomInset,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _atEnd || dockVisible ? 0 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                colors.surfaceSheet.withValues(alpha: 0),
                                colors.surfaceSheet,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _RoleConfirmDock(
                      visible: dockVisible,
                      loading: _switching,
                      roleLabel: selectedRole == null
                          ? ''
                          : accountRoleLabel(selectedRole),
                      bottomInset: bottomInset,
                      onConfirm: _confirmRole,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: _barHeight,
                    child: _TopBar(
                      view: view,
                      compact: _compact,
                      onClose: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Avatar do atleta num espaço de [slot] — com a moldura do Sand Rank o
/// avatar encolhe para o anel caber no mesmo espaço.
class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.view, required this.slot});

  final AthleteAccountIdentityView view;
  final double slot;

  @override
  Widget build(BuildContext context) {
    final frameId = view.sandRankFrameId?.trim() ?? '';
    final framed = view.sandRankEnabled && frameId.isNotEmpty;
    final ring = (slot * 0.05).clamp(2.5, 6.0);
    final size = framed ? (slot - 2 * ring - 1).floorToDouble() : slot;
    final avatar = AthleteProfileAvatar(
      size: size,
      initials: view.initials,
      imageUrl: view.avatarUrl,
    );
    return ExcludeSemantics(
      child: framed
          ? SandRankAvatarFrame(frameId: frameId, size: size, child: avatar)
          : avatar,
    );
  }
}

/// Grade de blocos. Com pendência, Cobranças ocupa a coluna alta da esquerda
/// e os outros empilham à direita; sem pendência, tudo fica calmo e baixo.
class _BlocksGrid extends StatelessWidget {
  const _BlocksGrid({
    required this.billing,
    required this.state,
    required this.hasContract,
    required this.arenaName,
    required this.onChoose,
  });

  final AthleteChargesSummary? billing;
  final AccountBillingState state;
  final bool hasContract;
  final String? arenaName;
  final ValueChanged<AthleteAccountAction> onChoose;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final arenaLabel = (arenaName == null || arenaName!.isEmpty)
        ? null
        : AccountMonoLabel(arenaName!);

    final settings = AccountTile(
      key: const Key('athlete-account-settings'),
      icon: Icons.settings_outlined,
      title: 'Configurações',
      subtitle: 'Conta, notificações e privacidade',
      onTap: () => onChoose(AthleteAccountAction.settings),
    );

    if (state.isProminent && billing != null) {
      return IntrinsicHeight(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 224),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 188,
                child: AccountBillingBlock(
                  key: const Key('athlete-account-billing'),
                  summary: billing!,
                  onTap: () => onChoose(AthleteAccountAction.billing),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 158,
                child: hasContract
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: AccountTile(
                              key: const Key('athlete-account-contract'),
                              icon: Icons.card_membership_outlined,
                              title: 'Meu contrato',
                              subtitle: 'Plano, parcelas e banco de horas',
                              trailing: arenaLabel,
                              onTap: () =>
                                  onChoose(AthleteAccountAction.contract),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(child: settings),
                        ],
                      )
                    : settings,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        IntrinsicHeight(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 128),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: AccountTile(
                    key: const Key('athlete-account-billing'),
                    icon: Icons.receipt_long_outlined,
                    title: 'Cobranças',
                    subtitle: 'Aulas, horário fixo, reservas e torneios',
                    // Carregando não afirma nada: o selo só entra com certeza.
                    trailing: state == AccountBillingState.clear
                        ? AccountPill(
                            label: 'Em dia',
                            icon: Icons.check_rounded,
                            background: colors.win.withValues(alpha: 0.16),
                            foreground: colors.win,
                          )
                        : null,
                    onTap: () => onChoose(AthleteAccountAction.billing),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: settings),
              ],
            ),
          ),
        ),
        if (hasContract) ...[
          const SizedBox(height: 12),
          AccountWideRow(
            key: const Key('athlete-account-contract'),
            icon: Icons.card_membership_outlined,
            iconColor: colors.brandText,
            title: 'Meu contrato',
            subtitle: 'Plano, parcelas e banco de horas',
            titleTrailing: arenaLabel,
            onTap: () => onChoose(AthleteAccountAction.contract),
          ),
        ],
      ],
    );
  }
}

/// Topo fixo da folha: puxador, "Sua conta" e fechar. Rolou, vira a
/// identidade compacta com a linha de XP na borda de baixo.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.view,
    required this.compact,
    required this.onClose,
  });

  final AthleteAccountIdentityView view;
  final bool compact;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final identity = view.identity;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          color: colors.surfaceSheet.withValues(alpha: compact ? 0.86 : 0.6),
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  margin: const EdgeInsets.only(top: 6),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.onSurface.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 6, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...previous, ?current],
                        ),
                        child: compact
                            ? _CompactIdentity(
                                key: const ValueKey('compact'),
                                view: view,
                              )
                            : Semantics(
                                key: const ValueKey('title'),
                                header: true,
                                child: Text(
                                  'Sua conta',
                                  style: AppTypography.soraRegular(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.36,
                                    color: colors.onSurface,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Fechar',
                      excludeSemantics: true,
                      child: GestureDetector(
                        key: const Key('athlete-account-close'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onClose,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: colors.onSurface.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 2,
                child: AnimatedOpacity(
                  opacity: compact ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: LinearProgressIndicator(
                    value: identity.progress,
                    minHeight: 2,
                    backgroundColor: colors.onSurface.withValues(alpha: 0.1),
                    valueColor: const AlwaysStoppedAnimation(AppColors.brand),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactIdentity extends StatelessWidget {
  const _CompactIdentity({super.key, required this.view});

  final AthleteAccountIdentityView view;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final identity = view.identity;
    return Row(
      children: [
        SizedBox(
          width: 36,
          height: 36,
          child: Center(child: _AccountAvatar(view: view, slot: 36)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                identity.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  height: 18 / 15,
                  color: colors.onSurface,
                ),
              ),
              Text(
                'Nível ${identity.level} · ${identity.xp}/${identity.xpGoal} XP',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  height: 16 / 12,
                  color: AccountCentralStyle.softer(colors),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Botão "Entrar como …" ancorado no pé da folha; só existe com um papel
/// selecionado e a lista some atrás dele num véu.
class _RoleConfirmDock extends StatelessWidget {
  const _RoleConfirmDock({
    required this.visible,
    required this.loading,
    required this.roleLabel,
    required this.bottomInset,
    required this.onConfirm,
  });

  final bool visible;
  final bool loading;
  final String roleLabel;
  final double bottomInset;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final still = MediaQuery.disableAnimationsOf(context);
    final background = loading
        ? Color.alphaBlend(
            AppColors.brand.withValues(alpha: 0.18),
            AccountCentralStyle.tile(colors),
          )
        : AppColors.brand;
    final ink = loading ? colors.onSurface : AppColors.canvas;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1),
        duration: Duration(milliseconds: still ? 0 : 320),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: Duration(milliseconds: still ? 0 : 200),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              48,
              16,
              math.max(bottomInset, 16),
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.surfaceSheet.withValues(alpha: 0),
                  colors.surfaceSheet,
                ],
                stops: const [0, 0.38],
              ),
            ),
            child: Semantics(
              button: true,
              enabled: !loading,
              label: loading
                  ? 'Entrando como $roleLabel'
                  : 'Entrar como $roleLabel',
              excludeSemantics: true,
              child: GestureDetector(
                key: const Key('athlete-account-switch-role'),
                behavior: HitTestBehavior.opaque,
                onTap: loading ? null : onConfirm,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (loading) ...[
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.brand,
                            backgroundColor:
                                colors.onSurface.withValues(alpha: 0.24),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Text(
                          loading
                              ? 'Entrando como $roleLabel…'
                              : 'Entrar como $roleLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.32,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
