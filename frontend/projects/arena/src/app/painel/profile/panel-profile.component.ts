import { ChangeDetectionStrategy, Component, computed, effect, inject, linkedSignal, signal, untracked } from '@angular/core';
import { RouterLink } from '@angular/router';
import { ARENA_AMENITIES_EMPTY } from '@nexago/arena-discovery';
import { ArenaContextService } from '../data/arena-context.service';
import {
  ARENA_AMENITY_KEYS,
  ARENA_AMENITY_LABEL,
  ARENA_SPORT_OPTIONS,
  ARENA_SURFACE_OPTIONS,
  type ArenaProfile,
} from '../data/arena-profile.model';
import { arenaFirestore } from '../data/firestore';
import { arenaStorage } from '../data/storage';
import { IconComponent } from '../ui/icon.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelCardComponent } from '../ui/panel-card.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import { ToggleComponent } from '../ui/toggle.component';
import { arenaProfileFromDoc, saveArenaBasicInfo, uploadArenaImage, validateArenaImageFile, type ArenaImageKind } from './arena-profile-repository';

function initialsOfName(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '·';
  const first = parts[0]![0] ?? '';
  const last = parts.length > 1 ? (parts[parts.length - 1]![0] ?? '') : '';
  return (first + last).toUpperCase();
}

/** Tela Perfil do painel: dados reais de `arenas/{arenaId}` (nome, descrição, modalidades,
 *  superfícies, comodidades, pagamento, capa/logo), editáveis inline. Avaliação/avaliações são
 *  agregadas por Cloud Function (só leitura). Sem "seguidores"/"visitas da semana"/"completude
 *  do perfil" — não existe nenhum desses campos no backend, eram só protótipo. Capa/logo sobem
 *  direto para o Storage (`arenas/{arenaId}/{cover|logo}-{ms}`, ver storage.rules) assim que o arquivo é
 *  escolhido; a URL retornada só é persistida no Firestore quando o gestor clica em
 *  "Salvar alterações", igual aos demais campos desta tela. */
@Component({
  selector: 'ar-panel-profile',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PanelShellComponent, PageHeaderComponent, PanelCardComponent, IconComponent, ToggleComponent, RouterLink],
  template: `
    <ar-panel-shell>
      <ar-page-header title="Perfil da arena" subtitle="Como os atletas veem a arena no app">
        <button type="button" class="ar-mini-btn ar-mini-btn-primary" [disabled]="saving() || arenaLoading()" (click)="save()">
          <ar-icon name="check" [size]="14" />
          {{ saving() ? 'Salvando…' : 'Salvar alterações' }}
        </button>
      </ar-page-header>

      <div class="body">
        @if (arenaNotFound()) {
          <p class="state-text">Nenhuma arena vinculada à sua conta ainda. Fale com o suporte para concluir o cadastro.</p>
        } @else if (arenaLoading()) {
          <p class="state-text">Carregando perfil…</p>
        } @else if (profile()) {
          <div class="page">
            @if (saveError(); as serr) {
              <div class="error-banner" role="alert">{{ serr }}</div>
            }
            @if (uploadError(); as uerr) {
              <div class="error-banner" role="alert">{{ uerr }}</div>
            }

            <!-- Faixa de identidade: capa em largura total + nome, cidade e números da arena. -->
            <section class="banner" aria-label="Identidade da arena">
              <div class="cover">
                @if (coverUrl().trim()) {
                  <img [src]="coverUrl()" alt="" class="cover-img" />
                } @else {
                  <svg width="100%" height="100%" viewBox="0 0 1000 192" preserveAspectRatio="none" class="cover-svg">
                    <defs>
                      <radialGradient id="arProfileG1" cx="24%" cy="45%">
                        <stop offset="0%" stop-color="#FF6A1A" stop-opacity="0.45" />
                        <stop offset="100%" stop-color="#FF6A1A" stop-opacity="0" />
                      </radialGradient>
                      <radialGradient id="arProfileG2" cx="82%" cy="30%">
                        <stop offset="0%" stop-color="#2BD17E" stop-opacity="0.22" />
                        <stop offset="100%" stop-color="#2BD17E" stop-opacity="0" />
                      </radialGradient>
                    </defs>
                    <rect width="1000" height="192" fill="#0d0d0e" />
                    <rect width="1000" height="192" fill="url(#arProfileG1)" />
                    <rect width="1000" height="192" fill="url(#arProfileG2)" />
                  </svg>
                }
                <div class="cover-fade" aria-hidden="true"></div>

                <div class="cover-actions">
                  <span class="cover-ratio-hint" id="arCoverRatioHint">Proporção ideal: 24:9</span>
                  <button
                    type="button"
                    class="cover-edit-btn"
                    aria-describedby="arCoverRatioHint"
                    [disabled]="coverUploading()"
                    (click)="coverFileInput.click()"
                  >
                    @if (coverUploading()) {
                      <span class="spinner-light" aria-hidden="true"></span>
                      Enviando…
                    } @else {
                      <ar-icon name="camera" [size]="14" />
                      {{ coverUrl().trim() ? 'Alterar capa' : 'Adicionar capa' }}
                    }
                  </button>
                </div>
                <input
                  #coverFileInput
                  type="file"
                  accept="image/jpeg,image/png,image/webp"
                  class="visually-hidden-input"
                  aria-label="Selecionar imagem de capa"
                  (change)="onCoverFileSelected($event)"
                />
              </div>

              <div class="identity-bar">
                <div class="identity">
                  <div class="identity-avatar" [style.background-image]="logoUrl().trim() ? 'url(' + logoUrl() + ')' : null">
                    @if (!logoUrl().trim()) {
                      <span>{{ initials() }}</span>
                    }
                    <button
                      type="button"
                      class="avatar-edit-btn"
                      [disabled]="logoUploading()"
                      aria-label="Alterar logo da arena"
                      (click)="logoFileInput.click()"
                    >
                      @if (logoUploading()) {
                        <span class="spinner-light spinner-sm" aria-hidden="true"></span>
                      } @else {
                        <ar-icon name="camera" [size]="14" />
                      }
                    </button>
                    <input
                      #logoFileInput
                      type="file"
                      accept="image/jpeg,image/png,image/webp"
                      class="visually-hidden-input"
                      aria-label="Selecionar logo da arena"
                      (change)="onLogoFileSelected($event)"
                    />
                  </div>
                  <div class="identity-body">
                    <h2 class="identity-name">{{ name() || 'Nome da arena' }}</h2>
                    @if (cityLine(); as city) {
                      <div class="identity-city">{{ city }}</div>
                    }
                  </div>
                </div>

                <div class="kpis">
                  <div class="kpi accent">
                    <ar-icon name="star" [size]="16" [filled]="true" class="kpi-icon" />
                    <span class="kpi-value">{{ ratingLabel() }}</span>
                    <span class="kpi-label">Avaliação</span>
                  </div>
                  <div class="kpi">
                    <ar-icon name="message" [size]="16" class="kpi-icon" />
                    <span class="kpi-value">{{ profile()!.reviewsCount }}</span>
                    <span class="kpi-label">{{ profile()!.reviewsCount === 1 ? 'Avaliação' : 'Avaliações' }}</span>
                  </div>
                  <div class="kpi">
                    <ar-icon name="courts" [size]="16" class="kpi-icon win" />
                    <span class="kpi-value">{{ courtsCount() }}</span>
                    <span class="kpi-label">{{ courtsCount() === 1 ? 'Quadra' : 'Quadras' }}</span>
                  </div>
                </div>
              </div>
            </section>

            <div class="main-grid ar-split">
              <div class="col-left">
                <ar-panel-card title="Dados básicos" pad="lg">
                  <div class="fields">
                    <div class="field">
                      <label class="field-label" for="arProfileName">Nome da arena</label>
                      <input id="arProfileName" type="text" class="input-box" [value]="name()" (input)="name.set($any($event.target).value)" />
                    </div>
                    <div class="field">
                      <label class="field-label" for="arProfileDescription">Descrição</label>
                      <textarea
                        id="arProfileDescription"
                        class="input-box textarea"
                        rows="3"
                        placeholder="Conte aos atletas sobre as quadras, estrutura, estacionamento e diferenciais da arena…"
                        [value]="description()"
                        (input)="description.set($any($event.target).value)"
                      ></textarea>
                    </div>
                  </div>
                </ar-panel-card>

                <ar-panel-card title="Modalidades" pad="lg">
                  <div class="group">
                    <div class="field-label">Esportes</div>
                    <div class="chip-row">
                      @for (s of sportOptions; track s.value) {
                        <button
                          type="button"
                          class="ar-chip"
                          [class.active]="courtTypes().includes(s.value)"
                          [attr.aria-pressed]="courtTypes().includes(s.value)"
                          (click)="toggleSport(s.value)"
                        >
                          {{ s.label }}
                        </button>
                      }
                    </div>
                  </div>

                  <div class="group group-divided">
                    <div class="field-label">Superfícies</div>
                    <div class="chip-row">
                      @for (s of surfaceOptions; track s) {
                        <button
                          type="button"
                          class="ar-chip"
                          [class.active]="surfaces().includes(s)"
                          [attr.aria-pressed]="surfaces().includes(s)"
                          (click)="toggleSurface(s)"
                        >
                          {{ s }}
                        </button>
                      }
                    </div>
                  </div>
                </ar-panel-card>

                <ar-panel-card title="Comodidades" pad="lg">
                  <div class="tile-grid">
                    @for (key of amenityKeys; track key) {
                      <div class="tile">
                        <span>{{ amenityLabel[key] }}</span>
                        <ar-toggle [checked]="amenities()[key]" [label]="amenityLabel[key]" (changed)="setAmenity(key, $event)" />
                      </div>
                    }
                  </div>
                </ar-panel-card>
              </div>

              <aside class="col-right">
                <ar-panel-card title="Formas de pagamento">
                  <div class="tile-stack">
                    <div class="tile">
                      <span>Pagamento online (Pix)</span>
                      <ar-toggle label="Pagamento online (Pix)" [checked]="onlinePaymentEnabled()" (changed)="onlinePaymentEnabled.set($event)" />
                    </div>
                    <div class="tile">
                      <span>Pagamento no local</span>
                      <ar-toggle label="Pagamento no local" [checked]="onsitePaymentEnabled()" (changed)="onsitePaymentEnabled.set($event)" />
                    </div>
                  </div>
                </ar-panel-card>

                <ar-panel-card title="Horários de funcionamento">
                  <a routerLink="/painel/perfil/horarios" class="ar-ghost-btn" card-actions>
                    <ar-icon name="edit" [size]="13" />
                    Editar
                  </a>
                  @if (courtsCount() > 0) {
                    <p class="text">{{ courtsCount() }} quadra{{ courtsCount() === 1 ? '' : 's' }} cadastrada{{ courtsCount() === 1 ? '' : 's' }}.</p>
                  } @else {
                    <p class="text">Nenhuma quadra cadastrada ainda — cadastre quadras antes de definir horários.</p>
                  }
                </ar-panel-card>

                <ar-panel-card title="Dados cadastrais">
                  <a routerLink="/painel/perfil/cadastro" class="ar-ghost-btn" card-actions>
                    <ar-icon name="edit" [size]="13" />
                    Editar
                  </a>
                  @if (profile()!.address) {
                    <p class="text text-sm">{{ profile()!.address }}</p>
                  } @else {
                    <p class="text text-sm">Endereço e CNPJ ainda não cadastrados — sem endereço a arena não aparece no mapa do app.</p>
                  }
                </ar-panel-card>

                <ar-panel-card title="Contato">
                  <a routerLink="/painel/perfil/contatos" class="ar-ghost-btn" card-actions>
                    <ar-icon name="edit" [size]="13" />
                    Editar
                  </a>
                  <div class="tile contact">
                    <div class="contact-icon">
                      <ar-icon name="message" [size]="16" />
                    </div>
                    <div class="contact-body">
                      <div class="contact-label">WhatsApp</div>
                      <div class="contact-value">{{ profile()!.whatsapp || 'Não informado' }}</div>
                    </div>
                  </div>
                </ar-panel-card>
              </aside>
            </div>
          </div>
        }
      </div>
    </ar-panel-shell>
  `,
  styleUrl: './panel-profile.component.scss',
})
export class PanelProfileComponent {
  private readonly arenaContext = inject(ArenaContextService);

  protected readonly sportOptions = ARENA_SPORT_OPTIONS;
  protected readonly surfaceOptions = ARENA_SURFACE_OPTIONS;
  protected readonly amenityKeys = ARENA_AMENITY_KEYS;
  protected readonly amenityLabel = ARENA_AMENITY_LABEL;

  protected readonly arenaLoading = computed(() => this.arenaContext.loading());
  protected readonly arenaNotFound = computed(() => this.arenaContext.notFound());
  protected readonly courtsCount = computed(() => this.arenaContext.courtsCount());

  protected readonly profile = signal<ArenaProfile | null>(null);
  protected readonly saving = signal(false);
  protected readonly saveError = signal<string | null>(null);
  protected readonly coverUploading = signal(false);
  protected readonly logoUploading = signal(false);
  protected readonly uploadError = signal<string | null>(null);

  protected readonly name = linkedSignal(() => this.profile()?.name ?? '');
  protected readonly description = linkedSignal(() => this.profile()?.description ?? '');
  protected readonly coverUrl = linkedSignal(() => this.profile()?.coverUrl ?? '');
  protected readonly logoUrl = linkedSignal(() => this.profile()?.logoUrl ?? '');
  protected readonly courtTypes = linkedSignal(() => this.profile()?.courtTypes ?? []);
  protected readonly surfaces = linkedSignal(() => this.profile()?.surfaces ?? []);
  protected readonly amenities = linkedSignal(() => this.profile()?.amenities ?? ARENA_AMENITIES_EMPTY);
  protected readonly onlinePaymentEnabled = linkedSignal(() => this.profile()?.onlinePaymentEnabled ?? true);
  protected readonly onsitePaymentEnabled = linkedSignal(() => this.profile()?.onsitePaymentEnabled ?? true);

  protected readonly initials = computed(() => initialsOfName(this.name() || 'Arena'));
  protected readonly ratingLabel = computed(() => (this.profile()?.ratingAverage ?? 0).toFixed(1).replace('.', ','));
  protected readonly cityLine = computed(() => {
    const p = this.profile();
    if (!p) return '';
    return [p.city, p.state].filter((part) => part.trim()).join(' · ');
  });

  constructor() {
    effect(() => {
      const arenaId = this.arenaContext.arenaId();
      if (!arenaId) return;
      // Semente única por arena: o doc do contexto é ao vivo, e reagir a ele reescreveria os
      // campos por baixo de quem está editando. Ler daqui não custa ida ao servidor.
      this.seedFromContext();
    });
  }

  /** Relê o doc que o contexto mantém — sempre `untracked`: reagir a ele reescreveria os campos
   *  por baixo de quem está editando. */
  private seedFromContext(): void {
    const data = untracked(() => this.arenaContext.arenaDocData());
    this.profile.set(data ? arenaProfileFromDoc(data) : null);
  }

  protected toggleSport(sport: string): void {
    this.courtTypes.update((current) => (current.includes(sport) ? current.filter((s) => s !== sport) : [...current, sport]));
  }

  protected toggleSurface(surface: string): void {
    this.surfaces.update((current) => (current.includes(surface) ? current.filter((s) => s !== surface) : [...current, surface]));
  }

  protected setAmenity(key: keyof ArenaProfile['amenities'], value: boolean): void {
    this.amenities.update((current) => ({ ...current, [key]: value }));
  }

  protected onCoverFileSelected(event: Event): void {
    void this.handleImageSelected(event, 'cover');
  }

  protected onLogoFileSelected(event: Event): void {
    void this.handleImageSelected(event, 'logo');
  }

  private async handleImageSelected(event: Event, kind: ArenaImageKind): Promise<void> {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0] ?? null;
    input.value = '';
    if (!file) return;

    const arenaId = this.arenaContext.arenaId();
    if (!arenaId) return;

    const validationError = validateArenaImageFile(file);
    if (validationError) {
      this.uploadError.set(validationError);
      return;
    }

    this.uploadError.set(null);
    const uploading = kind === 'cover' ? this.coverUploading : this.logoUploading;
    uploading.set(true);
    try {
      const url = await uploadArenaImage(arenaStorage(), arenaId, kind, file);
      if (kind === 'cover') {
        this.coverUrl.set(url);
      } else {
        this.logoUrl.set(url);
      }
    } catch {
      this.uploadError.set('Não foi possível enviar a imagem. Tente novamente.');
    } finally {
      uploading.set(false);
    }
  }

  protected async save(): Promise<void> {
    const arenaId = this.arenaContext.arenaId();
    if (!arenaId) return;

    this.saving.set(true);
    this.saveError.set(null);
    try {
      await saveArenaBasicInfo(arenaFirestore(), arenaId, {
        name: this.name(),
        description: this.description(),
        coverUrl: this.coverUrl(),
        logoUrl: this.logoUrl(),
        courtTypes: this.courtTypes(),
        surfaces: this.surfaces(),
        amenities: this.amenities(),
        onlinePaymentEnabled: this.onlinePaymentEnabled(),
        onsitePaymentEnabled: this.onsitePaymentEnabled(),
      });
      // Sem reler o doc: o SDK aplica a escrita local antes mesmo do ack do servidor, então o
      // contexto já reflete o que acabou de ser salvo (inclusive nome/descrição já aparados).
      this.seedFromContext();
    } catch (err) {
      this.saveError.set(err instanceof Error ? err.message : 'Não foi possível salvar o perfil.');
    } finally {
      this.saving.set(false);
    }
  }
}
