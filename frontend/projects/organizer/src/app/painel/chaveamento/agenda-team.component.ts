import { booleanAttribute, ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { OgAvatarComponent } from '../ui/avatar.component';
import type { BracketFace } from './bracket-faces';

/** Um lado da partida: os rostos do elenco empilhados + o nome da equipe.
 *
 *  Lado ainda não decidido ("Vencedor do jogo 12") não tem rosto: entra um círculo
 *  tracejado no lugar, pra não fabricar iniciais de um rótulo que não é uma pessoa. */
@Component({
  selector: 'og-agenda-team',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent],
  host: { '[class.pending]': 'pending()' },
  template: `
    <span class="faces">
      @if (pending()) {
        <span class="slot" [style.width.px]="size()" [style.height.px]="size()"></span>
      } @else {
        @for (face of faces(); track $index; let i = $index; let n = $count) {
          <og-avatar
            [zoomable]="zoomable()"
            [initials]="face.initials"
            [photoUrl]="face.photoUrl"
            [personName]="face.name"
            [meta]="label()"
            [size]="size()"
            [style.margin-left.px]="i ? -overlap() : 0"
            [style.z-index]="n - i"
          />
        }
      }
    </span>
    <span class="nome">{{ label() }}</span>
  `,
  styles: `
    :host {
      display: flex;
      align-items: center;
      gap: 7px;
      min-width: 0;
    }
    .faces {
      display: inline-flex;
      flex: none;
    }
    .faces og-avatar {
      position: relative;
      /* Anel na cor do fundo: separa os rostos empilhados sem depender da foto. */
      box-shadow: 0 0 0 1.5px var(--nx-surface-0);
    }
    .slot {
      display: block;
      border-radius: 50%;
      border: 1px dashed var(--nx-line-strong);
    }
    .nome {
      min-width: 0;
      overflow-wrap: anywhere;
    }
    :host(.pending) .nome {
      color: var(--nx-text-mute);
      font-weight: 600;
    }
  `,
})
export class OgAgendaTeamComponent {
  readonly faces = input.required<readonly BracketFace[]>();
  readonly label = input.required<string>();
  readonly size = input(20);
  /** Lado sem equipe definida. */
  readonly pending = input(false, { transform: booleanAttribute });
  /** Clicar no rosto abre a foto ampliada. Não usar dentro de <button>. */
  readonly zoomable = input(false, { transform: booleanAttribute });

  protected readonly overlap = computed(() => Math.round(this.size() * 0.34));
}
