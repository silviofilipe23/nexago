import { ChangeDetectionStrategy, Component, computed, inject, input, signal } from '@angular/core';
import { CenterContextService } from '../../core/center-context.service';
import { CenterActions, type CenterImageKind } from '../../data/actions/center.actions';
import { writeErrorMessage } from '../../data/actions/actor';
import { CenterAvatarComponent } from '../../shell/center-avatar.component';
import { PhotoViewerService } from '../../ui/photo-viewer';

const LABEL: Record<CenterImageKind, string> = { logo: 'avatar', cover: 'capa' };

/**
 * Configurações › Dados: avatar (logo) e capa do centro, no formato de cabeçalho de perfil.
 * Cada envio grava na hora (sem "Salvar"). O avatar vai no menu, no seletor de centros, nos
 * contratos e no diretório de aulas do app; a capa é a mesma da vitrine no app.
 */
@Component({
  selector: 'ct-center-identity',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [CenterAvatarComponent],
  template: `
    @if (ctx.center(); as c) {
      <section class="ct-card ident">
        <div class="cover" [class.empty]="!c.showcase.coverUrl">
          @if (c.showcase.coverUrl; as url) {
            <button type="button" class="zoom-cover" aria-label="Ampliar capa do centro" (click)="zoom(url, 'Capa', c.name)">
              <img [src]="url" alt="" />
            </button>
          } @else {
            <span class="empty-txt">{{ editable() ? 'Sem capa. Envie uma foto na horizontal do seu centro.' : 'Sem capa' }}</span>
          }
          @if (editable()) {
            <div class="cover-actions">
              <button type="button" class="ct-mini-btn" [disabled]="busy() !== null" (click)="coverFile.click()">
                {{ busy() === 'cover' ? 'Enviando…' : c.showcase.coverUrl ? 'Trocar capa' : 'Enviar capa' }}
              </button>
              @if (c.showcase.coverUrl) {
                <button type="button" class="ct-ghost-btn on-img" [disabled]="busy() !== null" (click)="remove('cover')">Remover</button>
              }
            </div>
            <input #coverFile type="file" accept="image/jpeg,image/png,image/webp" hidden (change)="onFile('cover', $event)" />
          }
        </div>

        <div class="foot">
          <div class="av-ring">
            @if (c.logoUrl; as url) {
              <button type="button" class="zoom-av" aria-label="Ampliar avatar do centro" (click)="zoom(url, 'Avatar', c.name)">
                <ct-center-avatar [id]="c.id" [name]="c.name" [size]="84" />
              </button>
            } @else {
              <ct-center-avatar [id]="c.id" [name]="c.name" [size]="84" />
            }
          </div>
          <div class="ct-grow who">
            <div class="ct-kick">Identidade do centro</div>
            <div class="ct-card-title">{{ c.name }}</div>
            @if (place(); as p) {
              <div class="ct-dim">{{ p }}</div>
            }
          </div>
          @if (editable()) {
            <div class="av-actions">
              <button type="button" class="ct-mini-btn" [disabled]="busy() !== null" (click)="logoFile.click()">
                {{ busy() === 'logo' ? 'Enviando…' : c.logoUrl ? 'Trocar avatar' : 'Enviar avatar' }}
              </button>
              @if (c.logoUrl) {
                <button type="button" class="ct-ghost-btn" [disabled]="busy() !== null" (click)="remove('logo')">Remover</button>
              }
              <input #logoFile type="file" accept="image/jpeg,image/png,image/webp" hidden (change)="onFile('logo', $event)" />
            </div>
          }
        </div>

        @if (editable()) {
          <p class="ct-dim hint">
            Avatar quadrado (o logo do centro): aparece no menu, nos contratos e no app. Capa na horizontal: aparece aqui e na
            vitrine do app. JPG, PNG ou WebP até 5 MB.
          </p>
        }
        @if (error()) {
          <p class="ct-error-text" role="alert">{{ error() }}</p>
        } @else if (done()) {
          <p class="ok" role="status">{{ done() }}</p>
        }
      </section>
    }
  `,
  styles: `
    .ident { padding: 0; overflow: hidden; }
    .cover { position: relative; aspect-ratio: 4 / 1; min-height: 120px; background: var(--nx-surface-1); border-bottom: 1px solid var(--nx-line); }
    .cover.empty { display: grid; place-items: center; background: repeating-linear-gradient(135deg, var(--nx-surface-1) 0 12px, var(--nx-surface-2) 12px 24px); }
    .empty-txt { font-size: 12.5px; color: var(--nx-text-dim); padding: 0 16px; text-align: center; }
    .zoom-cover { all: unset; position: absolute; inset: 0; cursor: zoom-in; }
    .zoom-cover:focus-visible { outline: 2px solid var(--nx-orange-400); outline-offset: -2px; }
    .zoom-cover img { width: 100%; height: 100%; object-fit: cover; display: block; }
    .cover-actions { position: absolute; right: 12px; bottom: 12px; display: flex; gap: 8px; }
    .on-img { background: rgba(0, 0, 0, 0.55); color: #fff; }
    .foot { display: flex; align-items: flex-end; gap: 14px; padding: 0 18px 14px; flex-wrap: wrap; }
    .av-ring { margin-top: -38px; padding: 4px; border-radius: 30px; background: var(--nx-surface-0); line-height: 0; position: relative; }
    .zoom-av { all: unset; cursor: zoom-in; border-radius: 27px; line-height: 0; }
    .zoom-av:focus-visible { outline: 2px solid var(--nx-orange-400); outline-offset: 2px; }
    .who { min-width: 160px; padding-bottom: 2px; }
    .av-actions { display: flex; gap: 8px; }
    .hint { font-size: 11.5px; margin: 0; padding: 0 18px 14px; }
    .ct-error-text, .ok { margin: 0; padding: 0 18px 14px; font-size: 12.5px; }
    .ok { color: var(--nx-win); }
  `,
})
export class CenterIdentityComponent {
  protected readonly ctx = inject(CenterContextService);
  private readonly actions = inject(CenterActions);
  private readonly viewer = inject(PhotoViewerService);

  readonly editable = input(false);

  protected readonly busy = signal<CenterImageKind | null>(null);
  protected readonly error = signal('');
  protected readonly done = signal('');
  protected readonly place = computed(() => {
    const c = this.ctx.center();
    return c ? [c.city, c.state].filter((v) => v.trim()).join(' · ') : '';
  });

  protected zoom(url: string, role: string, name: string): void {
    this.viewer.open({ url, role, name });
  }

  protected async onFile(kind: CenterImageKind, event: Event): Promise<void> {
    const el = event.target as HTMLInputElement;
    const file = el.files?.[0];
    el.value = '';
    if (!file) return;
    await this.run(kind, async () => {
      const url = await this.actions.uploadCenterImage(kind, file);
      await this.write(kind, url);
      return `${kind === 'logo' ? 'Avatar salvo' : 'Capa salva'}.`;
    });
  }

  protected async remove(kind: CenterImageKind): Promise<void> {
    await this.run(kind, async () => {
      await this.write(kind, null);
      return `${kind === 'logo' ? 'Avatar removido' : 'Capa removida'}.`;
    });
  }

  private write(kind: CenterImageKind, url: string | null): Promise<void> {
    return kind === 'logo' ? this.actions.updateLogo(url) : this.actions.updateCover(url);
  }

  private async run(kind: CenterImageKind, job: () => Promise<string>): Promise<void> {
    if (!this.editable() || this.busy()) return;
    this.busy.set(kind);
    this.error.set('');
    this.done.set('');
    try {
      this.done.set(await job());
    } catch (err) {
      // Formato/tamanho já vêm em português (writeErrorMessage repassa); erro do Storage vem em inglês.
      const code = err && typeof err === 'object' && 'code' in err ? String(err.code) : '';
      this.error.set(code.startsWith('storage/') ? `Não foi possível enviar a ${LABEL[kind]}. Tente de novo.` : writeErrorMessage(err));
    } finally {
      this.busy.set(null);
    }
  }
}
