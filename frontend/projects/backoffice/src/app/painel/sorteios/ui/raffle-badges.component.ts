import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { IconComponent } from '../../ui/icon.component';
import { PillComponent } from '../../ui/pill.component';
import { STATUS_LABELS, STATUS_TONES, initialsOf, type RaffleStatus } from '../data/raffle';

/** Foto quadrada de prêmio/sorteio; sem foto, um ícone de presente. */
@Component({
  selector: 'bo-raffle-thumb',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [IconComponent],
  template: `
    <span class="thumb" [style.width.px]="size()" [style.height.px]="size()">
      @if (url(); as src) {
        <img [src]="src" alt="" loading="lazy" />
      } @else {
        <bo-icon name="gift" [size]="Math.round(size() * 0.42)" />
      }
    </span>
  `,
  styles: `
    .thumb {
      flex: none;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      overflow: hidden;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text-dim);
    }
    img {
      width: 100%;
      height: 100%;
      object-fit: cover;
      display: block;
    }
  `,
})
export class RaffleThumbComponent {
  readonly url = input<string | null>(null);
  readonly size = input(44);
  protected readonly Math = Math;
}

@Component({
  selector: 'bo-raffle-status-pill',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PillComponent],
  template: `<bo-pill [tone]="tone()">{{ label() }}</bo-pill>`,
})
export class RaffleStatusPillComponent {
  readonly status = input.required<RaffleStatus>();
  protected readonly label = computed(() => STATUS_LABELS[this.status()]);
  protected readonly tone = computed(() => STATUS_TONES[this.status()]);
}

/** Avatar redondo do atleta (foto ou iniciais). */
@Component({
  selector: 'bo-raffle-avatar',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <span class="avatar">
      @if (photoUrl(); as src) {
        <img [src]="src" alt="" loading="lazy" />
      } @else {
        {{ initials() }}
      }
    </span>
  `,
  styles: `
    .avatar {
      flex: none;
      width: 32px;
      height: 32px;
      border-radius: 50%;
      overflow: hidden;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      background: var(--nx-surface-2);
      color: var(--nx-text-mute);
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 11px;
    }
    img {
      width: 100%;
      height: 100%;
      object-fit: cover;
    }
  `,
})
export class RaffleAvatarComponent {
  readonly name = input.required<string>();
  readonly photoUrl = input<string | null>(null);
  protected readonly initials = computed(() => initialsOf(this.name()));
}
