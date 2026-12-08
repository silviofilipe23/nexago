import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { EXTRAS, EXTRA_KIND_LABEL, PODIUM_BONUSES, PODIUM_GIFTS, PODIUM_PLACES, SCHEDULE, instagramUrl, podiumGiftsFor } from './open-data';

/**
 * INFO: a programação do sábado numa linha do tempo horizontal em mono, o que cada degrau do pódio
 * leva e o que acontece fora da quadra (sorteio, show, ranking de equipes).
 */
@Component({
  selector: 'app-open-info',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section id="info" class="o3-section" aria-labelledby="info-title">
      <div class="o3-wrap">
        <div class="head">
          <p class="o3-label">05 — Programação</p>
          <h2 id="info-title" class="o3-title title">Sábado, 13 de março, hora a hora.</h2>
        </div>

        <div class="scroll">
          <ol class="timeline">
            @for (moment of schedule; track moment.time) {
              <li [class.is-final]="moment.final">
                <span class="o3-title time">{{ moment.time }}</span>
                <i class="tick" aria-hidden="true"></i>
                <strong class="o3-mono">{{ moment.title }}</strong>
                @if (moment.note) {
                  <span class="o3-mono note">{{ moment.note }}</span>
                }
              </li>
            }
          </ol>
        </div>
        <p class="o3-label hint">Sexta, 12/03: retirada do kit e, se um Open passar de 16 duplas, o qualify.</p>

        <div class="block">
          <div>
            <p class="o3-label">Pódio</p>
            <h3 class="o3-title sub">O que cada degrau leva.</h3>
          </div>
          <div>
            <ol class="podium">
              @for (step of places; track step.place) {
                <li nxReveal>
                  <span class="o3-title place">{{ step.place }}º</span>
                  <span class="o3-label">{{ step.label }}</span>
                  <ul>
                    @for (gift of giftsFor(step.place); track gift.text) {
                      <li>
                        <span class="o3-mono value">{{ gift.value }} {{ gift.caption }}</span>
                        <span class="o3-mono note">{{ gift.text }}@if (gift.scope) { Só no {{ gift.scope }}.}</span>
                      </li>
                    }
                  </ul>
                </li>
              }
            </ol>
            @for (bonus of bonuses; track bonus.headline) {
              <p class="bonus o3-mono"><span class="o3-dot"></span> {{ bonus.scope }} · {{ bonus.text }}</p>
            }
          </div>
        </div>

        <div class="block">
          <div>
            <p class="o3-label">Fora da quadra</p>
            <h3 class="o3-title sub">Sorteio, show e ranking.</h3>
          </div>
          <ul class="extras">
            @for (extra of extras; track extra.headline) {
              <li nxReveal>
                <span class="o3-label">{{ kindLabel[extra.kind] }}</span>
                <span class="o3-title headline">{{ extra.headline }}</span>
                <span class="o3-body">
                  {{ extra.text }}
                  @if (extra.partner?.instagram; as handle) {
                    <a class="link" [href]="instagram(handle)" target="_blank" rel="noopener">&#64;{{ handle }}</a>
                  }
                </span>
              </li>
            }
          </ul>
        </div>
      </div>
    </section>
  `,
  styles: `
    .head,
    .block {
      display: grid;
      gap: 1.5rem;
    }

    .title {
      max-width: 50rem;
      font-size: clamp(2.3rem, 5.2vw, 5rem);
    }

    .scroll {
      overflow-x: auto;
      margin: clamp(3rem, 7vw, 6rem) calc(clamp(1.25rem, 4vw, 3.5rem) * -1) 0;
      padding: 0 clamp(1.25rem, 4vw, 3.5rem) 1rem;
      scrollbar-width: thin;
    }

    .timeline {
      display: grid;
      grid-auto-flow: column;
      grid-auto-columns: minmax(13.5rem, 1fr);
      min-width: max-content;
    }

    .timeline li {
      display: grid;
      align-content: start;
      gap: 0.5rem;
      padding-right: 1.6rem;
    }

    .time {
      font-size: clamp(2.2rem, 3.6vw, 3.4rem);
      font-variant-numeric: tabular-nums;
    }

    .tick {
      position: relative;
      display: block;
      height: 1px;
      margin: 0.9rem -1.6rem 0.9rem 0;
      background: var(--o3-ink);
    }

    .tick::before {
      content: '';
      position: absolute;
      left: 0;
      top: -4px;
      width: 1px;
      height: 9px;
      background: var(--o3-ink);
    }

    .is-final .tick::before {
      top: -5px;
      width: 11px;
      height: 11px;
      border-radius: 50%;
      background: var(--o3-sun);
    }

    .note {
      color: var(--o3-mute);
    }

    .hint {
      margin-top: 1.5rem;
    }

    .block {
      margin-top: clamp(4rem, 9vw, 8rem);
    }

    .sub {
      margin-top: 1rem;
      font-size: clamp(1.8rem, 3vw, 2.8rem);
    }

    .podium {
      display: grid;
      border-top: 1px solid var(--o3-ink);
    }

    .podium > li {
      display: grid;
      grid-template-columns: 5rem 1fr;
      gap: 0.4rem 1rem;
      align-items: baseline;
      padding: 1.5rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .place {
      grid-row: span 2;
      font-size: 3.2rem;
    }

    .podium ul {
      display: grid;
      gap: 0.9rem;
      margin-top: 0.6rem;
    }

    .podium ul li {
      display: grid;
      gap: 0.15rem;
    }

    .value {
      font-weight: 700;
      text-transform: uppercase;
      letter-spacing: 0.08em;
    }

    .bonus {
      margin-top: 1.4rem;
    }

    .extras {
      border-top: 1px solid var(--o3-ink);
    }

    .extras li {
      display: grid;
      gap: 0.6rem;
      padding: 1.6rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .headline {
      font-size: clamp(2rem, 3.4vw, 3rem);
    }

    .link {
      display: inline-block;
      margin-left: 0.4rem;
      font-family: var(--o3-mono);
      font-size: 13px;
      color: var(--o3-ink);
      text-decoration: underline;
      text-decoration-color: var(--o3-sun);
      text-underline-offset: 0.25em;
    }

    @media (min-width: 900px) {
      .head {
        grid-template-columns: 14rem 1fr;
        gap: 3rem;
      }

      .block {
        grid-template-columns: 1fr 1.6fr;
        gap: 4rem;
      }

      .extras li {
        grid-template-columns: 7rem 12rem 1fr;
        gap: 2rem;
        align-items: baseline;
      }
    }
  `,
})
export class OpenInfo {
  protected readonly schedule = SCHEDULE;
  protected readonly places = PODIUM_PLACES;
  protected readonly bonuses = PODIUM_BONUSES;
  protected readonly extras = EXTRAS;
  protected readonly kindLabel = EXTRA_KIND_LABEL;
  protected readonly instagram = instagramUrl;

  protected giftsFor(place: 1 | 2 | 3): ReturnType<typeof podiumGiftsFor> {
    return podiumGiftsFor(place, PODIUM_GIFTS);
  }
}
