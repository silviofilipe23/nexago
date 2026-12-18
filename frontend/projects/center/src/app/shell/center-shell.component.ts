import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, input, signal, untracked } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { NavigationEnd, Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { filter } from 'rxjs';
import { RailItemComponent, RailTipComponent, RailTipDirective, SidebarRailService, provideSidebarRail } from '@nexago/sidebar-rail';
import { AuthService } from '../auth/auth.service';
import { CenterContextService } from '../core/center-context.service';
import { CenterStore } from '../data/center-store.service';
import { LocationsActions } from '../data/actions/locations.actions';
import { awaitingTooLong, holdExpired } from '../domain/enrollment';
import { initialsOf } from '../domain/models';
import { canAccessArea, ROLE_LABELS } from '../domain/roles';
import { IconComponent } from '../ui/icon.component';
import { BannerComponent } from '../ui/kit';
import { PhotoViewerComponent } from '../ui/photo-viewer';
import { CenterAvatarComponent } from './center-avatar.component';
import { NAV_GROUPS } from './nav';
import { SIDEBAR_RAIL_STORAGE_KEY } from './sidebar-rail';
import { needsReview } from '../features/requests/request-view';

/** Mesma largura do `@media (max-width: 900px)` do SCSS: abaixo dela a sidebar vira gaveta. */
const DRAWER_QUERY = '(max-width: 900px)';

/**
 * Layout de `/centro/:centerId/**`: fixa o centro ativo a partir da URL, monta a sidebar do
 * protótipo (CtSidebar) e, se o vínculo não existe ou foi revogado, mostra o bloqueio em vez do
 * painel. Centro suspenso ganha a faixa vermelha de somente leitura (W5) em todas as telas.
 */
@Component({
  selector: 'ct-center-shell',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterOutlet, RouterLink, RouterLinkActive, IconComponent, BannerComponent, CenterAvatarComponent, PhotoViewerComponent, RailTipDirective, RailTipComponent, RailItemComponent],
  providers: [provideSidebarRail(SIDEBAR_RAIL_STORAGE_KEY)],
  host: { '(document:keydown.escape)': 'closeAll()' },
  templateUrl: './center-shell.component.html',
  styleUrl: './center-shell.component.scss',
})
export class CenterShellComponent {
  readonly centerId = input.required<string>();

  protected readonly ctx = inject(CenterContextService);
  private readonly store = inject(CenterStore);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  protected readonly switcherOpen = signal(false);
  protected readonly menuOpen = signal(false);
  /** Menu recolhido (só ícones) no desktop — o mesmo de `@nexago/sidebar-rail` dos outros painéis.
   *  Na gaveta (celular/tablet) a escolha fica guardada mas não vale: o menu abre inteiro. */
  protected readonly rail = inject(SidebarRailService);
  protected readonly railToggleLabel = computed(() => (this.rail.active() ? 'Expandir menu' : 'Recolher menu'));
  protected readonly roleLabels = ROLE_LABELS;

  protected readonly me = this.ctx.me;
  protected readonly center = this.ctx.center;
  protected readonly displayName = computed(() => this.me()?.displayName || this.auth.displayName());
  protected readonly initials = computed(() => initialsOf(this.displayName()));
  protected readonly roleLabel = computed(() => {
    const m = this.me();
    return m ? ROLE_LABELS[m.role] : '';
  });

  protected readonly groups = computed(() => {
    const me = this.me();
    const badges: Record<string, number> = {
      enrollments: this.store.enrollments().filter((e) => e.status === 'waitlisted' || (e.status === 'pending' && holdExpired(e))).length,
      finance: this.store.invoices().filter((i) => awaitingTooLong(i)).length,
      requests: this.store.requests().filter(needsReview).length,
    };
    return NAV_GROUPS.map((g) => ({
      title: g.title,
      items: g.items.filter((i) => canAccessArea(me, i.area)).map((i) => ({ ...i, badge: badges[i.area] ?? 0 })),
    })).filter((g) => g.items.length > 0);
  });

  /** Fase do layout: carregando, sem vínculo, revogado ou painel. */
  protected readonly phase = computed(() => {
    if (!this.ctx.ready()) {
      return 'loading';
    }
    const m = this.me();
    if (!m && this.ctx.membershipsError()) {
      return 'error';
    }
    if (!m) {
      return 'no-member';
    }
    if (m.status === 'revoked') {
      return 'revoked';
    }
    if (!this.ctx.centerReady()) {
      return 'loading';
    }
    return this.center() ? 'panel' : 'missing';
  });

  protected readonly otherCenters = computed(() => this.ctx.activeMemberships());

  private readonly locations = inject(LocationsActions);
  private migratedFor = '';

  constructor() {
    const mq = window.matchMedia(DRAWER_QUERY);
    this.rail.narrow.set(mq.matches);
    const onDrawerChange = (e: MediaQueryListEvent) => this.rail.narrow.set(e.matches);
    mq.addEventListener('change', onDrawerChange);
    inject(DestroyRef).onDestroy(() => mq.removeEventListener('change', onDrawerChange));
    // O menu troca de itens sem a rota mudar (papel, permissões): a etiqueta ficaria no vizinho.
    effect(() => {
      this.groups();
      this.rail.hideTip();
    });

    effect(() => this.ctx.activeCenterId.set(this.centerId()));
    // Centro de antes dos locais: o gestor que abrir o painel pendura quadras/turmas numa "Sede".
    effect(() => {
      const id = this.centerId();
      const ready =
        this.ctx.isManager() &&
        this.ctx.canWrite() &&
        this.store.loaded.locations() &&
        this.store.loaded.courts() &&
        this.store.loaded.classes() &&
        this.store.loaded.sessions();
      if (!ready || this.migratedFor === id) return;
      this.migratedFor = id;
      untracked(() => void this.locations.migrateLegacy().catch((e) => console.warn('[locais] migração', e)));
    });
    this.router.events
      .pipe(
        filter((e) => e instanceof NavigationEnd),
        takeUntilDestroyed(),
      )
      .subscribe(() => this.closeAll());
  }

  protected closeAll(): void {
    this.switcherOpen.set(false);
    this.menuOpen.set(false);
    this.rail.hideTip();
  }

  protected toggleRail(): void {
    this.switcherOpen.set(false);
    this.rail.toggle();
  }

  protected switchTo(centerId: string): void {
    this.closeAll();
    void this.router.navigate(['/centro', centerId, 'dashboard']);
  }

  protected async signOut(): Promise<void> {
    await this.auth.signOutUser();
    void this.router.navigateByUrl('/entrar');
  }
}
