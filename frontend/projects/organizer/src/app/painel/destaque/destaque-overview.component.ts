import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { environment } from '../../../environments/environment';
import { shareQrPngDataUrl } from '../data/share-qr';
import { votingLink, type VotingConfig, type VotingStandings, type VotingTally } from '../data/tournament-voting';
import type { OrganizerTournament } from '../data/tournament.model';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { DestaqueApi } from './destaque.api';
import { votableCategories } from './destaque-config.logic';
import { DestaqueLoadState } from './destaque-load-state';
import { fileSlug, isVotingOff, overviewKpis, overviewRows, type OverviewRow } from './destaque-view';

/** O2 · Acompanhar a votação de todas as categorias (ou a entrada do O1, se desligada). */
@Component({
  selector: 'og-destaque-overview',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgIconComponent],
  templateUrl: './destaque-overview.component.html',
  styleUrl: './destaque-overview.component.scss',
})
export class DestaqueOverviewComponent {
  /** `:id` do torneio (router input binding). */
  readonly id = input.required<string>();

  private readonly api = inject(DestaqueApi);
  protected readonly load = new DestaqueLoadState();

  protected readonly tournament = signal<Pick<OrganizerTournament, 'categories' | 'qualifyLinks'> | null>(null);
  /** `undefined` = carregando; `null` = doc ausente (votação nunca ligada). */
  protected readonly config = signal<VotingConfig | null | undefined>(undefined);
  protected readonly standings = signal<Record<string, VotingStandings>>({});
  protected readonly tallies = signal<Record<string, VotingTally>>({});

  protected readonly qrMenuOpen = signal(false);
  protected readonly qrError = signal<string | null>(null);

  protected readonly loading = computed(() => this.tournament() === null || this.config() === undefined);
  protected readonly off = computed(() => isVotingOff(this.config()));
  protected readonly rows = computed<OverviewRow[]>(() => {
    const t = this.tournament();
    return t ? overviewRows(votableCategories(t), this.standings(), this.tallies(), this.config() ?? null) : [];
  });
  protected readonly kpis = computed(() => overviewKpis(this.tallies(), this.standings()));
  protected readonly qrRows = computed(() => this.rows().filter((r) => r.phase !== 'cancelled'));
  /** "Premiação individual · 3 categorias" (sem a contagem enquanto nenhuma categoria tem votação). */
  protected readonly subtitle = computed(() => {
    const n = this.off() ? 0 : this.rows().length;
    if (n === 0) return 'Premiação individual · votação por categoria';
    return `Premiação individual · ${n === 1 ? '1 categoria' : `${n} categorias`}`;
  });
  /** Selo do card da tabela: quantas ainda recebem voto. */
  protected readonly openLabel = computed(() => {
    const n = this.rows().filter((r) => r.phase === 'open' || r.phase === 'final_stretch').length;
    if (n === 0) return null;
    return n === 1 ? '1 aberta' : `${n} abertas`;
  });
  protected readonly telaoHref = computed(() => `/telao/${this.id()}?tela=votacao`);
  protected readonly title = computed(() => {
    if (this.off()) return 'Destaque da categoria';
    const rows = this.rows();
    const done = rows.length > 0 && rows.every((r) => r.phase === 'closed' || r.phase === 'announced' || r.phase === 'cancelled');
    return done ? 'Votação encerrada' : 'Votação em andamento';
  });

  constructor() {
    effect((onCleanup) => {
      const id = this.id();
      const l = this.load;
      const stops = [
        this.api.watchTournament(id, l.onData('tournament', (t) => this.tournament.set(t)), l.onError('tournament')),
        this.api.watchConfig(id, l.onData('config', (c) => this.config.set(c)), l.onError('config')),
        this.api.watchStandings(id, l.onData('standings', (s) => this.standings.set(s)), l.onError('standings')),
        this.api.watchTallies(id, l.onData('tallies', (t) => this.tallies.set(t)), l.onError('tallies')),
      ];
      onCleanup(() => stops.forEach((stop) => stop()));
    });
  }

  /** Uma categoria baixa direto; mais de uma abre a lista pra escolher. */
  protected async onQrClick(): Promise<void> {
    const rows = this.qrRows();
    if (rows.length === 1) {
      await this.downloadQr(rows[0]!);
      return;
    }
    this.qrMenuOpen.update((open) => !open);
  }

  protected async downloadQr(row: OverviewRow): Promise<void> {
    this.qrMenuOpen.set(false);
    this.qrError.set(null);
    const dataUrl = await shareQrPngDataUrl(votingLink(environment.athleteAppUrl, this.id(), row.categoryId));
    if (!dataUrl) {
      this.qrError.set('Não foi possível gerar o QR code. Tente de novo.');
      return;
    }
    const a = document.createElement('a');
    a.href = dataUrl;
    a.download = `qr-votacao-${fileSlug(row.name)}.png`;
    a.click();
  }
}
