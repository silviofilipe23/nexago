import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import type { PrizeAwardStatus, PrizeDraw } from '../data/prize-draw.model';
import { luckyLabel, remainingUnits, telaoFocusOf, usedUnits, winnersOf } from '../data/prize-draw-selectors';
import { OgIconComponent } from '../ui/icon.component';
import { prizeRevealPhaseAt, prizeRollProgressAt, rollingLuckyNumberAt } from './prize-reveal';

/** Quantos ganhadores cabem na tela de encerramento. */
const MAX_CLOSING_WINNERS = 12;

const AWARD_NOTE: Partial<Record<PrizeAwardStatus, string>> = {
  delivered: 'Brinde entregue',
  absent: 'Ausente · a unidade volta ao sorteio',
  unmet: 'Não cumpriu o requisito · a unidade volta ao sorteio',
};

/**
 * Arte do telão de brindes, desenhada num canvas lógico fixo (1920×1080 deitado,
 * 1080×1920 em pé) que o `og-telao-stage` escala. É o MESMO componente na TV pública e no
 * espelho do console — os dois leem só o doc do sorteio e o relógio, então ficam iguais.
 */
@Component({
  selector: 'og-brindes-telao-screen',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [DatePipe, OgIconComponent],
  host: { '[class.portrait]': 'portrait()' },
  template: `
    <header class="bt-top">
      <div>
        <span class="bt-kicker">Sorteio de brindes</span>
        <span class="bt-tournament">{{ tournamentName() }}</span>
      </div>
      @if (draw().status === 'live') {
        <span class="bt-live">Ao vivo</span>
      }
    </header>

    @if (focus().kind === 'closed') {
      <section class="bt-closed">
        <span class="bt-kicker">Sorteio encerrado</span>
        <h1>Parabéns aos ganhadores</h1>
        <ol class="bt-winners">
          @for (w of closingWinners(); track w.prize.id + '-' + w.award.index) {
            <li>
              <span class="bt-winner-num">Nº {{ lucky(w.award.luckyNumber) }}</span>
              <span class="bt-winner-name">{{ w.award.displayName }}</span>
              <span class="bt-winner-prize">{{ w.prize.name }}</span>
            </li>
          } @empty {
            <li class="bt-muted">Nenhum brinde sorteado.</li>
          }
        </ol>
      </section>
    } @else {
      <section class="bt-body">
        <div class="bt-prize">
          @if (focus().prize?.imageUrl; as img) {
            <img class="bt-prize-img" [src]="img" alt="" />
          } @else {
            <div class="bt-prize-img bt-prize-ph" aria-hidden="true"><og-icon name="trophy" [size]="160" /></div>
          }
          @if (focus().prize; as prize) {
            <span class="bt-kicker">{{ focus().kind === 'drawn' ? 'Brinde sorteado' : 'Próximo brinde' }}</span>
            <h2 class="bt-prize-name">{{ prize.name }}</h2>
            @if (prize.sponsorName) {
              <span class="bt-sponsor">Oferecido por {{ prize.sponsorName }}</span>
            }
            <span class="bt-units">{{ unitsLabel() }}</span>
          } @else {
            <h2 class="bt-prize-name">Brindes em breve</h2>
          }
        </div>

        <div class="bt-stage">
          @switch (phase()) {
            @case ('rolling') {
              <span class="bt-kicker">Sorteando…</span>
              <span class="bt-number rolling">Nº {{ rollingNumber() }}</span>
              <span class="bt-bar"><span [style.width.%]="rollProgress() * 100"></span></span>
            }
            @case ('revealed') {
              @if (focus().award; as award) {
                <span class="bt-kicker">Número da sorte</span>
                <span class="bt-number">Nº {{ lucky(award.luckyNumber) }}</span>
                <span class="bt-name">{{ award.displayName }}</span>
                @if (awardNote(); as note) {
                  <span class="bt-note" [class.ok]="award.status === 'delivered'">{{ note }}</span>
                }
              }
            }
            @default {
              <span class="bt-kicker">Entre pelo app nexaGO</span>
              <span class="bt-name">Quem está na lista concorre</span>
              @if (draw().drawAt; as at) {
                <span class="bt-note">Sorteio às {{ at | date: 'HH:mm' }}</span>
              }
            }
          }
        </div>
      </section>
    }
  `,
  styles: `
    :host {
      position: absolute;
      inset: 0;
      display: flex;
      flex-direction: column;
      padding: 64px 88px;
      gap: 40px;
      background: radial-gradient(120% 90% at 80% 10%, rgb(255 106 26 / 16%), transparent 55%), var(--nx-bg);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      overflow: hidden;
    }
    :host(.portrait) {
      padding: 72px 64px;
    }
    .bt-top {
      display: flex;
      align-items: center;
      justify-content: space-between;
    }
    .bt-top > div {
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
    .bt-kicker {
      font-family: var(--nx-font-mono);
      font-size: 26px;
      letter-spacing: 0.18em;
      text-transform: uppercase;
      color: var(--nx-orange-400);
    }
    .bt-tournament {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 40px;
    }
    .bt-live {
      padding: 10px 26px;
      border-radius: 999px;
      background: var(--nx-live);
      color: #fff;
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 26px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
    }
    .bt-body {
      flex: 1;
      min-height: 0;
      display: grid;
      grid-template-columns: 640px 1fr;
      gap: 72px;
      align-items: center;
    }
    :host(.portrait) .bt-body {
      grid-template-columns: 1fr;
      grid-template-rows: auto 1fr;
      gap: 56px;
    }
    .bt-prize,
    .bt-stage {
      display: flex;
      flex-direction: column;
      gap: 18px;
      min-width: 0;
    }
    .bt-prize-img {
      width: 100%;
      aspect-ratio: 4 / 3;
      object-fit: cover;
      border-radius: 32px;
      border: 2px solid var(--nx-line-strong);
      background: var(--nx-surface-1);
    }
    :host(.portrait) .bt-prize-img {
      width: 520px;
    }
    .bt-prize-ph {
      display: grid;
      place-items: center;
      color: var(--nx-orange-400);
    }
    .bt-prize-name {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 64px;
      line-height: 1.05;
      letter-spacing: -0.02em;
    }
    .bt-sponsor,
    .bt-units {
      font-size: 30px;
      color: var(--nx-text-mute);
    }
    .bt-units {
      font-family: var(--nx-font-mono);
    }
    .bt-stage {
      align-items: flex-start;
    }
    .bt-number {
      font-family: var(--nx-font-mono);
      font-weight: 800;
      font-size: 220px;
      line-height: 1;
      color: var(--nx-orange-500);
      font-variant-numeric: tabular-nums;
    }
    .bt-number.rolling {
      color: var(--nx-text-mute);
    }
    .bt-name {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 96px;
      line-height: 1.02;
      letter-spacing: -0.03em;
      animation: bt-in 600ms var(--nx-ease-out) both;
    }
    .bt-note {
      font-size: 34px;
      color: var(--nx-pending);
    }
    .bt-note.ok {
      color: var(--nx-win);
    }
    .bt-bar {
      width: 100%;
      height: 14px;
      border-radius: 7px;
      background: var(--nx-surface-1);
      overflow: hidden;
    }
    .bt-bar span {
      display: block;
      height: 100%;
      background: var(--nx-orange-500);
    }
    .bt-closed {
      flex: 1;
      display: flex;
      flex-direction: column;
      gap: 24px;
      min-height: 0;
    }
    .bt-closed h1 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 80px;
      letter-spacing: -0.03em;
    }
    .bt-winners {
      list-style: none;
      margin: 0;
      padding: 0;
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 16px 48px;
    }
    :host(.portrait) .bt-winners {
      grid-template-columns: 1fr;
    }
    .bt-winners li {
      display: flex;
      align-items: baseline;
      gap: 20px;
      font-size: 32px;
      min-width: 0;
    }
    .bt-winner-num {
      font-family: var(--nx-font-mono);
      color: var(--nx-orange-500);
      flex: none;
    }
    .bt-winner-name {
      font-weight: 700;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .bt-winner-prize,
    .bt-muted {
      color: var(--nx-text-mute);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    @keyframes bt-in {
      from {
        opacity: 0;
        transform: translateY(24px) scale(0.96);
      }
    }
  `,
})
export class BrindesTelaoScreenComponent {
  readonly draw = input.required<PrizeDraw>();
  readonly now = input.required<number>();
  readonly tournamentName = input('');
  readonly portrait = input(false);

  protected readonly focus = computed(() => telaoFocusOf(this.draw()));

  protected readonly phase = computed(() => prizeRevealPhaseAt(this.focus().award?.drawnAt ?? null, this.now()));

  protected readonly rollProgress = computed(() =>
    prizeRollProgressAt(this.focus().award?.drawnAt ?? null, this.now()),
  );

  protected readonly rollingNumber = computed(() =>
    luckyLabel(
      rollingLuckyNumberAt(this.now(), this.draw().nextLuckyNumber - 1, this.focus().award?.luckyNumber ?? 0),
    ),
  );

  protected readonly unitsLabel = computed(() => {
    const prize = this.focus().prize;
    if (!prize) return '';
    if (this.focus().kind === 'drawn') return `${usedUnits(prize)} de ${prize.quantity} sorteadas`;
    const left = remainingUnits(prize);
    return `${left} ${left === 1 ? 'unidade' : 'unidades'}`;
  });

  protected readonly awardNote = computed(() => {
    const status = this.focus().award?.status;
    return status ? AWARD_NOTE[status] ?? null : null;
  });

  protected readonly closingWinners = computed(() => winnersOf(this.draw()).slice(0, MAX_CLOSING_WINNERS));

  protected lucky(n: number): string {
    return luckyLabel(n);
  }
}
