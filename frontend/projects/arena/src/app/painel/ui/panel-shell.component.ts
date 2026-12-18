import { DOCUMENT, NgTemplateOutlet } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  OnDestroy,
  computed,
  effect,
  inject,
  signal,
  viewChild,
} from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { NavigationEnd, Router, RouterLink, RouterLinkActive } from '@angular/router';
import { filter, map, startWith } from 'rxjs';
import { RailItemComponent, RailTipComponent, RailTipDirective, SidebarRailService } from '@nexago/sidebar-rail';
import { AuthService } from '../../auth/auth.service';
import { ArenaAccessService } from '../data/arena-access.service';
import { ArenaContextService } from '../data/arena-context.service';
import { ManagerPhotoService } from '../data/manager-photo.service';
import { DrawerComponent } from './drawer.component';
import { IconComponent } from './icon.component';
import { initialsOf } from './initials';
import {
  HELP_ROUTE,
  NAV_ITEMS,
  buildNavSections,
  findActiveId,
  type ArenaNavGroup,
  type PanelNavItem,
} from './panel-nav.model';
import { PanelNavStateService, type StoredOpenGroup } from './panel-nav-state.service';
import { PersonPhotoComponent } from './person-photo.component';
import { provideArenaSidebarRail } from './sidebar-rail';
import { ViewportService } from './viewport.service';

function pathOnly(url: string): string {
  const i = url.indexOf('?');
  return i >= 0 ? url.slice(0, i) : url;
}

/** Shell do painel da arena: sidebar fixa (protótipo ArPanelShell/ArSidebar) + conteúdo projetado.
 *
 *  Abaixo do breakpoint compacto a sidebar sai e vira topbar + drawer pela esquerda; no celular
 *  soma-se a bottom-nav. Quem decide as faixas é a `ViewportService` — não este componente. */
@Component({
  selector: 'ar-panel-shell',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    RouterLinkActive,
    IconComponent,
    NgTemplateOutlet,
    DrawerComponent,
    PersonPhotoComponent,
    RailTipDirective,
    RailTipComponent,
    RailItemComponent,
  ],
  providers: [provideArenaSidebarRail()],
  host: {
    '[class.compact]': 'viewport.isCompact()',
    '[class.phone]': 'viewport.isPhone()',
    '[class.rail]': 'rail.active()',
    '[class.animate-width]': 'animateWidth()',
  },
  template: `
    @if (viewport.isCompact()) {
      <header class="topbar">
        <button
          type="button"
          class="nav-trigger"
          data-nav-trigger
          aria-label="Abrir menu de navegação"
          [attr.aria-expanded]="drawerOpen()"
          (click)="drawerOpen.set(true)"
        >
          <ar-icon name="home" [size]="18" [strokeWidth]="2" />
        </button>
        <div class="topbar-name">{{ arenaName() }}</div>
        <a class="topbar-avatar" routerLink="/painel/perfil" title="Ver perfil">
          <ng-container [ngTemplateOutlet]="userPhoto" />
        </a>
      </header>
    }

    <div class="shell">
      @if (!viewport.isCompact()) {
        <aside id="ar-nav" class="sidebar">
          <ng-container [ngTemplateOutlet]="navTree" />
        </aside>
      }

      <div class="content">
        <ng-content />
      </div>
    </div>

    <!-- Nome do item no menu recolhido: fora da sidebar, que cortaria o que saísse dela. -->
    <nx-rail-tip />

    @if (viewport.isCompact() && drawerOpen()) {
      <ar-drawer side="left" ariaLabel="Menu de navegação" (close)="drawerOpen.set(false)">
        <ng-container [ngTemplateOutlet]="navTree" />
      </ar-drawer>
    }

    <!-- Foto ampliada de qualquer ar-avatar zoomable do painel — no shell para fugir de
         stacking context de card/tabela. -->
    <ar-person-photo />

    @if (viewport.isPhone()) {
      <nav class="bottom-nav" aria-label="Navegação principal">
        @for (item of bottomItems(); track item.id) {
          <a
            class="bottom-slot"
            data-bottom-slot
            [class.active]="activeId() === item.id"
            [routerLink]="item.route"
            [attr.aria-current]="activeId() === item.id ? 'page' : null"
          >
            <ar-icon [name]="item.icon" [size]="19" [strokeWidth]="1.9" />
            <span>{{ item.label }}</span>
          </a>
        }
        <button type="button" class="bottom-slot" data-bottom-slot (click)="drawerOpen.set(true)">
          <ar-icon name="gear" [size]="19" [strokeWidth]="1.9" />
          <span>Mais</span>
        </button>
      </nav>
    }

    <ng-template #navTree>
      <div class="brand">
        <img class="mark" src="/brand/logo.png" alt="" width="32" height="32" />
        <div class="wordmark">
          <div class="name">nexa<span>GO</span></div>
          <div class="tag">Arena</div>
        </div>
        @if (!viewport.isCompact()) {
          <!-- Mesmo padrão dos outros painéis: no topo, ao lado da marca, pra nunca ficar abaixo da
               dobra. O nome diz o que o botão faz agora, por isso não leva aria-expanded. -->
          <button
            type="button"
            class="rail-toggle"
            data-rail-toggle
            aria-controls="ar-nav"
            [attr.aria-label]="railToggleLabel()"
            [attr.title]="rail.active() ? null : railToggleLabel()"
            [nxRailTip]="railToggleLabel()"
            (click)="toggleRail()"
          >
            <ar-icon [name]="rail.active() ? 'sidebarExpand' : 'sidebarCollapse'" [size]="17" [strokeWidth]="1.9" />
          </button>
        } @else {
          <button
            type="button"
            class="drawer-close"
            aria-label="Fechar menu de navegação"
            (click)="drawerOpen.set(false)"
          >
            <ar-icon name="x" [size]="16" [strokeWidth]="2" />
          </button>
        }
      </div>

      <a
        class="switcher"
        routerLink="/painel/perfil"
        [attr.title]="rail.active() ? null : 'Ver perfil'"
        [nxRailTip]="arenaName()"
        (click)="drawerOpen.set(false)"
      >
        <div class="switcher-avatar" aria-hidden="true">
          @if (arenaLogo(); as logo) {
            <img [src]="logo" alt="" decoding="async" (error)="failedArenaLogo.set(logo)" />
          } @else {
            {{ arenaInitials() }}
          }
        </div>
        <div class="switcher-body">
          <div class="switcher-name">{{ arenaName() }}</div>
        </div>
        <ar-icon name="chevron-right" [size]="13" style="color: var(--nx-text-dim)" />
      </a>

      @if (hasMultipleArenas()) {
        <a
          class="switch-arena-link"
          routerLink="/painel/selecionar-arena"
          nxRailTip="Trocar arena"
          (click)="drawerOpen.set(false)"
        >
          <ar-icon name="repeat" [size]="12" />
          <span class="switch-arena-label">Trocar arena</span>
        </a>
      }

      <!-- (scroll): a etiqueta do menu recolhido é fixa na janela; rolou, ela acompanha o item. -->
      <nav class="nav" #navEl (scroll)="rememberScroll(navEl.scrollTop); rail.followScroll(navEl)">
        @for (section of sections(); track section.group) {
          @if (rail.active()) {
            <!-- Recolhido não há rótulo de grupo para clicar: todos os itens ficam à vista como
                 ícones, e o título do grupo vira um fio separando os blocos. O grupo aberto
                 guardado não muda: volta a valer ao expandir. -->
            @if (section.group !== null) {
              <div class="nav-group-rule" role="separator" [attr.aria-label]="section.label"></div>
            }
            @for (item of section.items; track item.id) {
              <ng-container [ngTemplateOutlet]="navLink" [ngTemplateOutletContext]="{ $implicit: item }" />
            }
          } @else if (section.group === null) {
            @for (item of section.items; track item.id) {
              <ng-container [ngTemplateOutlet]="navLink" [ngTemplateOutletContext]="{ $implicit: item }" />
            }
          } @else {
            <button
              type="button"
              class="nav-group-head"
              [attr.aria-expanded]="isOpen(section.group)"
              (click)="toggleGroup(section.group)"
            >
              <span>{{ section.label }}</span>
              <ar-icon name="chevron-right" [size]="12" />
            </button>
            @if (isOpen(section.group)) {
              @for (item of section.items; track item.id) {
                <ng-container [ngTemplateOutlet]="navLink" [ngTemplateOutletContext]="{ $implicit: item }" />
              }
            }
          }
        }
      </nav>

      <div class="spacer"></div>

      <a
        class="nav-item"
        data-nav-id="ajuda"
        nxRailItem
        [routerLink]="helpRoute"
        routerLinkActive="active"
        nxRailTip="Documentação"
        (click)="drawerOpen.set(false)"
      >
        <ar-icon name="help" [size]="17" [strokeWidth]="1.9" />
        <span>Documentação</span>
      </a>

      <div
        class="nav-item disabled"
        [attr.title]="rail.active() ? null : 'Em breve'"
        nxRailTip="Configurações (em breve)"
      >
        <ar-icon name="gear" [size]="17" [strokeWidth]="1.9" />
        <span>Configurações</span>
      </div>

      <div class="user-row">
        <a
          class="user-link"
          routerLink="/painel/perfil"
          [attr.title]="rail.active() ? null : 'Ver perfil'"
          [nxRailTip]="displayName()"
          (click)="drawerOpen.set(false)"
        >
          <div class="avatar" aria-hidden="true"><ng-container [ngTemplateOutlet]="userPhoto" /></div>
          <div class="who">
            <div class="who-name">{{ displayName() }}</div>
            <div class="who-role">Gestor</div>
          </div>
        </a>
        <button
          type="button"
          class="signout"
          data-signout
          aria-label="Sair da conta"
          [attr.title]="rail.active() ? null : 'Sair da conta'"
          nxRailTip="Sair da conta"
          [disabled]="signingOut()"
          (click)="signOut()"
        >
          <ar-icon name="log-out" [size]="16" [strokeWidth]="1.9" />
        </button>
      </div>
    </ng-template>

    <ng-template #userPhoto>
      @if (userPhotoUrl(); as photo) {
        <img [src]="photo" alt="" decoding="async" (error)="failedUserPhoto.set(photo)" />
      } @else {
        {{ userInitials() }}
      }
    </ng-template>

    <ng-template #navLink let-item>
      <a
        class="nav-item"
        [attr.data-nav-id]="item.id"
        nxRailItem
        [nxRailTip]="item.label"
        [class.active]="activeId() === item.id"
        [attr.aria-current]="activeId() === item.id ? 'page' : null"
        [routerLink]="item.route"
        (click)="drawerOpen.set(false)"
      >
        <ar-icon [name]="item.icon" [size]="17" [strokeWidth]="1.9" />
        <span>{{ item.label }}</span>
        @if (item.badge) {
          <span class="badge">{{ item.badge }}</span>
        }
      </a>
    </ng-template>
  `,
  styleUrl: './panel-shell.component.scss',
})
export class PanelShellComponent implements OnDestroy {
  private readonly router = inject(Router);
  private readonly auth = inject(AuthService);
  private readonly arenaContext = inject(ArenaContextService);
  private readonly access = inject(ArenaAccessService);
  private readonly navState = inject(PanelNavStateService);
  protected readonly viewport = inject(ViewportService);
  private readonly managerPhoto = inject(ManagerPhotoService);
  /** Menu recolhido (só ícones) no desktop — o mesmo `@nexago/sidebar-rail` dos outros painéis.
   *  A instância é da raiz (ver `sidebar-rail.ts`): este shell é recriado a cada navegação. */
  protected readonly rail = inject(SidebarRailService);

  protected readonly helpRoute = HELP_ROUTE;
  protected readonly drawerOpen = signal(false);
  protected readonly signingOut = signal(false);

  protected async signOut(): Promise<void> {
    if (this.signingOut()) return;
    this.signingOut.set(true);
    try {
      await this.auth.signOutUser();
      this.drawerOpen.set(false);
      void this.router.navigate(['/entrar']);
    } finally {
      this.signingOut.set(false);
    }
  }

  /** Itens fixos da bottom-nav, na ordem. O slot que o cargo não alcança cai
   *  para o próximo permitido, para nunca sobrar buraco; "Mais" é um botão à
   *  parte no template e garante que nada fique só-por-URL. */
  private static readonly BOTTOM_PREFERENCE = [
    'inicio',
    'agenda',
    'reservas',
    'comandas',
    'estoque',
    'financeiro',
  ];

  private canSee(item: PanelNavItem): boolean {
    if (item.area == null) return true;
    if (item.area === 'owner') return this.access.isOwner();
    return this.access.canRead(item.area);
  }

  protected readonly sections = computed(() =>
    buildNavSections(NAV_ITEMS, (item) => this.canSee(item)),
  );

  protected readonly bottomItems = computed(() => {
    const visiveis = NAV_ITEMS.filter((item) => this.canSee(item));
    const ordenado = PanelShellComponent.BOTTOM_PREFERENCE.map((id) =>
      visiveis.find((item) => item.id === id),
    ).filter((item): item is PanelNavItem => item != null);
    // 4 + o botão "Mais" do template = 5, o teto recomendado.
    return ordenado.slice(0, 4);
  });

  private readonly currentPath = toSignal(
    this.router.events.pipe(
      filter((e): e is NavigationEnd => e instanceof NavigationEnd),
      map(() => pathOnly(this.router.url)),
      startWith(pathOnly(this.router.url)),
    ),
    { initialValue: pathOnly(this.router.url) },
  );

  protected readonly activeId = computed(() => findActiveId(this.currentPath()));

  /** Grupo aberto: o da rota atual quando ainda não há escolha guardada.
   *  `null` = nada guardado (usa o fallback da rota ativa); `'none'` = o
   *  usuário fechou tudo de propósito e o fallback NÃO se aplica mais --
   *  sem esse terceiro estado, fechar o grupo da rota ativa gravava `null`,
   *  isOpen caía de volta no fallback, e o grupo reabria sozinho. */
  private readonly storedGroup = signal<StoredOpenGroup>(null);

  protected isOpen(group: ArenaNavGroup): boolean {
    const guardado = this.storedGroup();
    if (guardado === 'none') return false;
    if (guardado != null) return guardado === group;
    const active = this.activeId();
    return NAV_ITEMS.find((item) => item.id === active)?.group === group;
  }

  protected toggleGroup(group: ArenaNavGroup): void {
    const proximo: ArenaNavGroup | 'none' = this.isOpen(group) ? 'none' : group;
    this.storedGroup.set(proximo);
    this.navState.setOpenGroup(this.arenaContext.arenaId(), proximo);
  }

  private readonly navEl = viewChild<ElementRef<HTMLElement>>('navEl');
  private lastScrollTop: number | null = null;
  private scrollFlush: ReturnType<typeof setTimeout> | null = null;

  /** Restaura o grupo aberto e a rolagem quando o `arenaId` resolve — na carga
   *  fria ele começa `null` até o Firestore responder, então ler uma vez só no
   *  inicializador do campo (fora de um efeito) perderia a escolha guardada.
   *  `toggleGroup` grava direto no signal; este efeito só re-sincroniza quando
   *  o `arenaId` muda, nunca por causa da própria escrita do toggle. */
  constructor() {
    // Celular: a página rola no documento (ver ':host(.phone) .shell'), e a janela guarda a
    // rolagem da tela anterior. Cada tela monta o próprio shell, então tela nova começa no topo;
    // trocar só parâmetro da URL (aba, mês) reaproveita o shell e não pula.
    if (this.viewport.isPhone()) inject(DOCUMENT).defaultView?.scrollTo(0, 0);

    // Recolher só existe na sidebar fixa: no drawer (tablet/celular) o menu já some sozinho, e um
    // drawer só de ícones esconderia os rótulos de quem mais precisa deles. A escolha fica guardada
    // e volta a valer quando a janela alarga. Escrito já aqui (e não só no efeito) pra o shell
    // nascer no estado certo, sem um quadro largo → estreito.
    this.rail.narrow.set(this.viewport.isCompact());
    effect(() => this.rail.narrow.set(this.viewport.isCompact()));
    // O menu troca de itens sem a rota mudar (cargo, permissões): a etiqueta ficaria no vizinho.
    effect(() => {
      this.sections();
      this.rail.hideTip();
    });

    effect(() => {
      this.storedGroup.set(this.navState.openGroup(this.arenaContext.arenaId()));
    });

    effect(() => {
      const el = this.navEl()?.nativeElement;
      if (!el) return;
      const saved = this.navState.scrollTop(this.arenaContext.arenaId());
      if (saved > 0) el.scrollTop = saved;
    });
  }

  /** `(scroll)` dispara a cada quadro. Gravar direto seria uma escrita síncrona
   *  no `localStorage` dentro do caminho de rolagem — guarda o último valor e
   *  grava uma vez por janela de 200ms. */
  protected rememberScroll(value: number): void {
    this.lastScrollTop = value;
    if (this.scrollFlush != null) return;
    this.scrollFlush = setTimeout(() => this.flushScroll(), 200);
  }

  private flushScroll(): void {
    if (this.scrollFlush != null) {
      clearTimeout(this.scrollFlush);
      this.scrollFlush = null;
    }
    if (this.lastScrollTop != null) {
      this.navState.setScrollTop(this.arenaContext.arenaId(), this.lastScrollTop);
      this.lastScrollTop = null;
    }
  }

  /** O destroy é a cada navegação — é exatamente quando o valor precisa estar
   *  gravado, então a janela de 200ms pendente é descarregada aqui. */
  ngOnDestroy(): void {
    this.flushScroll();
  }

  /** Identidade da pessoa logada (gestor) — NÃO usar `auth.displayName()` aqui: esse campo do
   *  Firebase Auth guarda o nome da ARENA no cadastro self-service (`createArenaAccount`) e o
   *  nome da pessoa só em contas provisionadas por admin, então é ambíguo. O e-mail é o único
   *  identificador que é sempre da pessoa, nos dois fluxos. */
  protected readonly displayName = computed(() => this.auth.user()?.email || 'Conta');

  protected readonly arenaName = computed(() => this.arenaContext.arenaName() ?? 'Minha arena');
  protected readonly hasMultipleArenas = computed(() => this.arenaContext.managedArenas().length > 1);

  protected readonly userInitials = computed(() => initialsOf(this.displayName()));
  protected readonly arenaInitials = computed(() => initialsOf(this.arenaName()));

  protected readonly railToggleLabel = computed(() => (this.rail.active() ? 'Expandir menu' : 'Recolher menu'));

  /** Liga a transição de largura só depois do primeiro clique neste shell (ver o SCSS). */
  protected readonly animateWidth = signal(false);

  protected toggleRail(): void {
    this.animateWidth.set(true);
    this.rail.toggle();
  }

  /** URL que falhou ao carregar (link quebrado, arquivo removido): volta para as iniciais. Guarda
   *  a URL, não um booleano, para que uma foto nova (troca de arena, upload) tente de novo. */
  protected readonly failedArenaLogo = signal<string | null>(null);
  protected readonly failedUserPhoto = signal<string | null>(null);

  protected readonly arenaLogo = computed(() => {
    const url = this.arenaContext.arenaLogoUrl();
    return url && url !== this.failedArenaLogo() ? url : null;
  });

  protected readonly userPhotoUrl = computed(() => {
    const url = this.managerPhoto.photoUrl();
    return url && url !== this.failedUserPhoto() ? url : null;
  });
}
