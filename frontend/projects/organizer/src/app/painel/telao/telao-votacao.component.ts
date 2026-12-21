import { ChangeDetectionStrategy, Component, computed, DestroyRef, effect, inject, input, signal } from '@angular/core';
import { environment } from '../../../environments/environment';
import { shareQrSvgDataUrl } from '../data/share-qr';
import { votingLink, type VotingStandings } from '../data/tournament-voting';
import { watchVotingStandings } from '../data/tournament-voting-repository';
import { TelaoDataService } from './telao-data.service';
import { telaoVotingCategory, telaoVotingOpenIds, telaoVotingTitle } from './telao-votacao';

/** Parte visual do telão da votação (T1): título, prêmio, top 3 e QR. Só apresenta. */
@Component({
  selector: 'og-telao-votacao-view',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'og-tv' },
  template: `
    @if (standing(); as s) {
      <div class="og-tv-main">
        <div class="og-tv-kick">{{ eventName() }} · {{ categoryName() }}</div>
        <h1 class="og-tv-title">{{ title(s) }}</h1>
        <div class="og-tv-tags">
          @if (s.prizeText) {
            <span class="og-tv-tag prize">Vale {{ s.prizeText }}</span>
          }
          <span class="og-tv-tag">Votação aberta</span>
        </div>
        @if (s.phase === 'final_stretch') {
          <div class="og-tv-hidden">Placar escondido · resultado na premiação</div>
        } @else {
          <div class="og-tv-rows">
            @for (l of top3(s); track l.uid) {
              <div class="og-tv-row">
                <span class="og-tv-name">{{ l.name }}</span>
                <span class="og-tv-trk"><i [style.width.%]="l.pct"></i></span>
                <span class="og-tv-pct">{{ l.pct }}%</span>
              </div>
            } @empty {
              <div class="og-tv-first">Seja o primeiro a votar</div>
            }
          </div>
        }
        <div class="og-tv-rule">Quem joga na categoria vale 3 votos. O público vale 1. Fecha no fim da final.</div>
      </div>
      <div class="og-tv-qr">
        @if (qrUrl(); as qr) {
          <img class="og-tv-qr-img" [src]="qr" alt="QR code da votação" />
        }
        <div class="og-tv-qr-cta">Aponte a câmera</div>
        <div class="og-tv-qr-link">{{ link() }}</div>
      </div>
    } @else {
      <div class="og-tv-empty">Nenhuma votação aberta agora</div>
    }
  `,
  styles: `
    :host {
      display: flex;
      align-items: center;
      gap: 96px;
      width: 100%;
      height: 100%;
      box-sizing: border-box;
      padding: 96px 120px;
      background: #050505;
      color: #f4f4f5;
    }
    .og-tv-main {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      gap: 32px;
    }
    .og-tv-kick {
      font-family: var(--nx-font-mono);
      font-size: 28px;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: var(--nx-orange-500);
    }
    .og-tv-title {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 104px;
      line-height: 1.06;
    }
    .og-tv-tags {
      display: flex;
      gap: 20px;
    }
    .og-tv-tag {
      font-size: 30px;
      padding: 14px 26px;
      border-radius: 999px;
      border: 2px solid rgba(244, 244, 245, 0.35);
    }
    .og-tv-tag.prize {
      background: var(--nx-orange-500);
      border-color: var(--nx-orange-500);
      color: #0a0a0a;
      font-weight: 700;
    }
    .og-tv-rows {
      display: flex;
      flex-direction: column;
      gap: 22px;
    }
    .og-tv-row {
      display: flex;
      align-items: center;
      gap: 24px;
      font-size: 38px;
    }
    .og-tv-name {
      width: 420px;
      flex: none;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-tv-trk {
      flex: 1;
      height: 24px;
      border-radius: 12px;
      background: rgba(244, 244, 245, 0.14);
      overflow: hidden;
    }
    .og-tv-trk i {
      display: block;
      height: 100%;
      background: var(--nx-orange-500);
    }
    .og-tv-pct {
      width: 120px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-weight: 700;
    }
    .og-tv-hidden {
      font-family: var(--nx-font-display);
      font-size: 48px;
      font-weight: 700;
      color: rgba(244, 244, 245, 0.85);
    }
    .og-tv-first {
      font-family: var(--nx-font-display);
      font-size: 48px;
      font-weight: 700;
      color: rgba(244, 244, 245, 0.85);
    }
    .og-tv-rule {
      font-size: 32px;
      line-height: 1.4;
      color: rgba(244, 244, 245, 0.75);
    }
    .og-tv-qr {
      flex: none;
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 28px;
    }
    .og-tv-qr-img {
      width: 560px;
      height: 560px;
      padding: 28px;
      box-sizing: border-box;
      border-radius: 36px;
      background: #fff;
    }
    .og-tv-qr-cta {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 44px;
    }
    .og-tv-qr-link {
      font-family: var(--nx-font-mono);
      font-size: 26px;
      color: rgba(244, 244, 245, 0.75);
    }
    .og-tv-empty {
      flex: 1;
      text-align: center;
      font-family: var(--nx-font-display);
      font-size: 72px;
      font-weight: 700;
      color: rgba(244, 244, 245, 0.8);
    }
  `,
})
export class TelaoVotacaoViewComponent {
  readonly standing = input<VotingStandings | null>(null);
  readonly eventName = input('');
  readonly categoryName = input('');
  readonly qrUrl = input<string | null>(null);
  readonly link = input('');

  protected top3(s: VotingStandings) {
    return s.leaders.slice(0, 3);
  }

  protected title(s: VotingStandings): string {
    return telaoVotingTitle(s.awardLabel);
  }
}

/** Telão da votação (`?tela=votacao`): lê SÓ `votingStandings` (público), roda as categorias
 *  abertas a cada 20 s e mostra QR + prêmio + top 3 (ou "placar escondido" na reta final). */
@Component({
  selector: 'og-telao-votacao',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [TelaoVotacaoViewComponent],
  host: { style: 'display:block;width:100%;height:100%' },
  template: `
    <og-telao-votacao-view
      [standing]="standing()"
      [eventName]="eventName()"
      [categoryName]="categoryName()"
      [qrUrl]="qrUrl()"
      [link]="link()"
    />
  `,
})
export class TelaoVotacaoComponent {
  private readonly svc = inject(TelaoDataService);

  private readonly now = signal(Date.now());
  private readonly standings = signal<Record<string, VotingStandings>>({});
  protected readonly qrUrl = signal<string | null>(null);

  protected readonly eventName = computed(() => this.svc.tournament()?.name ?? '');

  private readonly categories = computed(() => this.svc.tournament()?.categories ?? []);

  private readonly openIds = computed(() =>
    telaoVotingOpenIds(
      this.categories().map((c) => c.id),
      this.standings(),
    ),
  );

  private readonly currentId = computed(() => telaoVotingCategory(this.now(), this.openIds()));

  protected readonly standing = computed(() => {
    const id = this.currentId();
    return id == null ? null : (this.standings()[id] ?? null);
  });

  protected readonly categoryName = computed(() => {
    const id = this.currentId();
    return this.categories().find((c) => c.id === id)?.name ?? '';
  });

  protected readonly link = computed(() => {
    const id = this.currentId();
    const tid = this.svc.tournamentId();
    return id == null || !tid ? '' : votingLink(environment.athleteAppUrl, tid, id).replace(/^https?:\/\//, '');
  });

  constructor() {
    const timer = setInterval(() => this.now.set(Date.now()), 1000);
    inject(DestroyRef).onDestroy(() => clearInterval(timer));

    effect((onCleanup) => {
      const tid = this.svc.tournamentId();
      if (!tid) return;
      const unsub = watchVotingStandings(
        tid,
        (byCategory) => this.standings.set(byCategory),
        () => this.standings.set({}),
      );
      onCleanup(unsub);
    });

    effect((onCleanup) => {
      const id = this.currentId();
      const tid = this.svc.tournamentId();
      let stale = false;
      onCleanup(() => {
        stale = true;
      });
      if (id == null || !tid) {
        this.qrUrl.set(null);
        return;
      }
      void shareQrSvgDataUrl(votingLink(environment.athleteAppUrl, tid, id)).then((url) => {
        if (!stale) this.qrUrl.set(url);
      });
    });
  }
}
