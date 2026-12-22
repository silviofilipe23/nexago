import { NgTemplateOutlet } from '@angular/common';
import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { environment } from '../../../environments/environment';
import { shareQrPngDataUrl } from '../data/share-qr';
import { votingLink, type VotingStandings, type VotingTally } from '../data/tournament-voting';
import type { OrganizerTournament } from '../data/tournament.model';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { DestaqueApi } from './destaque.api';
import { DESTAQUE_CARD_FORMATS, renderDestaqueCardPng, type DestaqueCardFormat } from './destaque-card';
import { DestaqueLoadState } from './destaque-load-state';
import {
  cardEventLabel,
  categoryHeaderTag,
  categoryTableRows,
  categoryTitle,
  closedNote,
  fileSlug,
  friendlyAnnounceError,
  liveLeaders,
  partialTallyLabel,
  pctLabel,
  winnersOf,
} from './destaque-view';

const SHARE_FEEDBACK_MS = 3000;

/** O3 · Uma categoria: aberta, quem está na frente, divulgar o link e a parcial; encerrada, o destaque, o anúncio e o card. */
@Component({
  selector: 'og-destaque-category',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgTemplateOutlet, RouterLink, OgPageHeaderComponent, OgCardComponent, OgConfirmDialogComponent, OgIconComponent],
  templateUrl: './destaque-category.component.html',
  styleUrl: './destaque-category.component.scss',
})
export class DestaqueCategoryComponent {
  /** `:id` do torneio e `:categoryId` (router input binding). */
  readonly id = input.required<string>();
  readonly categoryId = input.required<string>();

  private readonly api = inject(DestaqueApi);
  protected readonly load = new DestaqueLoadState();

  protected readonly tournament = signal<Pick<OrganizerTournament, 'name' | 'startAt' | 'categories'> | null>(null);
  /** `undefined` = carregando; `null` = categoria sem votação. */
  protected readonly standing = signal<VotingStandings | null | undefined>(undefined);
  protected readonly tallies = signal<Record<string, VotingTally>>({});

  protected readonly confirmOpen = signal(false);
  protected readonly announcing = signal(false);
  protected readonly announceError = signal<string | null>(null);
  protected readonly cardFormat = signal<DestaqueCardFormat>('stories');
  protected readonly cardBusy = signal(false);
  protected readonly cardError = signal<string | null>(null);
  protected readonly qrBusy = signal(false);
  protected readonly shareFeedback = signal<{ text: string; error: boolean } | null>(null);
  private shareTimer: ReturnType<typeof setTimeout> | null = null;
  protected readonly formats = (Object.keys(DESTAQUE_CARD_FORMATS) as DestaqueCardFormat[]).map((id) => ({ id, label: DESTAQUE_CARD_FORMATS[id].label }));

  protected readonly loading = computed(() => this.tournament() === null || this.standing() === undefined);
  protected readonly category = computed(() => this.tournament()?.categories.find((c) => c.id === this.categoryId()) ?? null);
  protected readonly categoryName = computed(() => this.category()?.name ?? '');
  protected readonly female = computed(() => this.category()?.gender === 'female');
  protected readonly tally = computed(() => this.tallies()[this.categoryId()] ?? null);
  protected readonly phase = computed(() => this.standing()?.phase ?? 'waiting');
  protected readonly isResult = computed(() => this.phase() === 'closed' || this.phase() === 'announced');
  protected readonly isLive = computed(() => this.phase() === 'open' || this.phase() === 'final_stretch');
  protected readonly title = computed(() => (this.standing() ? categoryTitle(this.phase()) : 'Destaque da categoria'));
  protected readonly headerTag = computed(() => {
    const s = this.standing();
    return s ? categoryHeaderTag(s) : null;
  });
  /** "Open Masculino · Melhor jogador da competição" (só a categoria enquanto não há votação). */
  protected readonly headerSubtitle = computed(() => {
    const award = this.standing()?.awardLabel;
    return award ? `${this.categoryName()} · ${award}` : this.categoryName();
  });
  /** Quem votou (atletas + público), no selo do ranking. */
  protected readonly votesLabel = computed(() => {
    const t = this.tally();
    const n = t ? t.athleteVoters + t.publicVoters : 0;
    return n === 1 ? '1 voto' : `${n} votos`;
  });
  protected readonly winners = computed(() => winnersOf(this.tally(), this.standing() ?? null));
  protected readonly winnerLine = computed(() => {
    const w = this.winners();
    return w.length === 1 && w[0]!.teamLabel ? `${this.categoryName()} · ${w[0]!.teamLabel}` : this.categoryName();
  });
  protected readonly tableRows = computed(() => {
    const t = this.tally();
    return t ? categoryTableRows(t, this.female()) : [];
  });
  /** Quem está na frente agora (empate traz todos). */
  protected readonly leaders = computed(() => liveLeaders(this.tally()));
  protected readonly leaderKick = computed(() => {
    const n = this.leaders().length;
    return n === 0 ? 'Ao vivo' : n > 1 ? 'Empate na frente' : 'Na frente agora';
  });
  protected readonly leaderLine = computed(() => {
    const l = this.leaders();
    if (l.length === 0) return 'Quem estiver na frente aparece aqui assim que os votos chegarem.';
    if (l.length > 1) return `${pctLabel(l[0]!.pct)} dos pontos cada`;
    return l[0]!.teamLabel ? `${pctLabel(l[0]!.pct)} dos pontos · ${l[0]!.teamLabel}` : `${pctLabel(l[0]!.pct)} dos pontos`;
  });
  protected readonly rankKicker = computed(() => (this.isResult() ? 'Apuração final' : partialTallyLabel(this.tally()?.updatedAtMs ?? null)));
  protected readonly voteLink = computed(() => votingLink(environment.athleteAppUrl, this.id(), this.categoryId()));
  protected readonly voteLinkLabel = computed(() => this.voteLink().replace(/^https?:\/\//, ''));
  protected readonly closesTitle = computed(() =>
    this.phase() === 'final_stretch' ? 'Reta final: só você vê quem está na frente' : 'Fecha quando você lançar o placar da final',
  );
  protected readonly closesText = computed(() =>
    this.phase() === 'final_stretch'
      ? 'A final já tem as duas equipes, então o público não vê mais o placar. A votação fecha quando você lançar o placar da final; sem ele, à meia-noite do último dia.'
      : 'Lance o placar assim que a final terminar. Sem placar, a votação fecha sozinha à meia-noite do último dia.',
  );
  protected readonly closedText = computed(() => closedNote(this.tally()));
  protected readonly pushNote = computed(
    () => `Não reabre, mesmo que o placar da final seja corrigido depois. Você recebeu o nome ${this.female() ? 'da vencedora' : 'do vencedor'} por push no mesmo minuto.`,
  );
  protected readonly privacyNote = computed(
    () =>
      `Os pontos por atleta juntam votos de atletas e do público. O painel não mostra a divisão por ${this.female() ? 'candidata' : 'candidato'}, para ninguém deduzir em quem cada atleta votou.`,
  );

  constructor() {
    inject(DestroyRef).onDestroy(() => this.clearShareTimer());
    effect((onCleanup) => {
      const id = this.id();
      const categoryId = this.categoryId();
      const l = this.load;
      const stops = [
        this.api.watchTournament(id, l.onData('tournament', (t) => this.tournament.set(t)), l.onError('tournament')),
        this.api.watchStanding(id, categoryId, l.onData('standing', (s) => this.standing.set(s)), l.onError('standing')),
        this.api.watchTallies(id, l.onData('tallies', (t) => this.tallies.set(t)), l.onError('tallies')),
      ];
      onCleanup(() => stops.forEach((stop) => stop()));
    });
  }

  protected async copyLink(): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.voteLink());
      this.showShareFeedback('Link copiado.', false);
    } catch {
      this.showShareFeedback(`Seu navegador não deixou copiar. Copie o endereço: ${this.voteLink()}`, true);
    }
  }

  protected async downloadQr(): Promise<void> {
    if (this.qrBusy()) return;
    this.qrBusy.set(true);
    const dataUrl = await shareQrPngDataUrl(this.voteLink());
    this.qrBusy.set(false);
    if (!dataUrl) {
      this.showShareFeedback('Não foi possível gerar o QR code. Tente de novo.', true);
      return;
    }
    const a = document.createElement('a');
    a.href = dataUrl;
    a.download = `qr-votacao-${fileSlug(this.categoryName())}.png`;
    a.click();
  }

  /** Sucesso some sozinho; erro fica até a próxima ação. */
  private showShareFeedback(text: string, error: boolean): void {
    this.clearShareTimer();
    this.shareFeedback.set({ text, error });
    if (!error) this.shareTimer = setTimeout(() => this.shareFeedback.set(null), SHARE_FEEDBACK_MS);
  }

  private clearShareTimer(): void {
    if (this.shareTimer) clearTimeout(this.shareTimer);
    this.shareTimer = null;
  }

  protected openConfirm(): void {
    this.announceError.set(null);
    this.confirmOpen.set(true);
  }

  protected closeConfirm(): void {
    if (this.announcing()) return;
    this.confirmOpen.set(false);
  }

  protected async announce(): Promise<void> {
    if (this.announcing()) return;
    this.announcing.set(true);
    this.announceError.set(null);
    try {
      await this.api.announce(this.id(), this.categoryId());
      this.confirmOpen.set(false);
    } catch (e) {
      this.announceError.set(friendlyAnnounceError(e));
    } finally {
      this.announcing.set(false);
    }
  }

  protected async downloadCard(): Promise<void> {
    const t = this.tournament();
    const s = this.standing();
    if (!t || !s || this.cardBusy() || this.winners().length === 0) return;
    this.cardBusy.set(true);
    this.cardError.set(null);
    const fmt = this.cardFormat();
    const blob = await renderDestaqueCardPng(
      {
        eventLabel: cardEventLabel(t.name, t.startAt),
        awardLabel: s.awardLabel,
        categoryName: this.categoryName(),
        winners: this.winners().map((w) => ({ name: w.name, photoUrl: w.photoUrl })),
        sharedPrize: this.winners().length > 1,
      },
      fmt,
    );
    this.cardBusy.set(false);
    if (!blob) {
      this.cardError.set('Não foi possível gerar o card. Tente de novo.');
      return;
    }
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `destaque-${fileSlug(this.categoryName())}-${fmt}.png`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
}
