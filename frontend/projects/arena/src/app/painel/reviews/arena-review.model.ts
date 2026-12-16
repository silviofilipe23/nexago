import { Timestamp, type QueryDocumentSnapshot } from 'firebase/firestore';

/** Espelha `nexago_app/.../athlete/domain/arena_review.dart` — schema de `arena_reviews`
 *  (coleção top-level, uma avaliação por reserva concluída). */

export interface ArenaReviewReply {
  message: string;
  createdAt: Date | null;
  updatedAt: Date | null;
  repliedBy: string | null;
}

export interface ArenaReview {
  id: string;
  arenaId: string;
  userId: string;
  bookingId: string;
  rating: number;
  comment: string | null;
  createdAt: Date | null;
  likesCount: number;
  reported: boolean;
  reply: ArenaReviewReply | null;
  /** Opções marcadas pelo atleta (`tags`): destaques na nota 4–5, o que melhorar na 1–3. */
  tags: string[];
}

function toDate(v: unknown): Date | null {
  return v instanceof Timestamp ? v.toDate() : null;
}

function replyFromMap(v: unknown): ArenaReviewReply | null {
  if (v == null || typeof v !== 'object') return null;
  const data = v as Record<string, unknown>;
  const message = typeof data['message'] === 'string' ? data['message'] : '';
  if (!message) return null;
  return {
    message,
    createdAt: toDate(data['createdAt']),
    updatedAt: toDate(data['updatedAt']),
    repliedBy: typeof data['repliedBy'] === 'string' ? data['repliedBy'] : null,
  };
}

export function arenaReviewFromDoc(doc: QueryDocumentSnapshot): ArenaReview {
  const d = doc.data() as Record<string, unknown>;
  const comment = typeof d['comment'] === 'string' ? d['comment'].trim() : '';
  return {
    id: doc.id,
    arenaId: typeof d['arenaId'] === 'string' ? d['arenaId'] : '',
    userId: typeof d['userId'] === 'string' ? d['userId'] : '',
    bookingId: typeof d['bookingId'] === 'string' ? d['bookingId'] : '',
    rating: typeof d['rating'] === 'number' ? d['rating'] : 0,
    comment: comment || null,
    createdAt: toDate(d['createdAt']),
    likesCount: typeof d['likesCount'] === 'number' ? d['likesCount'] : 0,
    reported: d['reported'] === true,
    reply: replyFromMap(d['reply']),
    tags: Array.isArray(d['tags']) ? d['tags'].filter((t): t is string => typeof t === 'string' && t.trim() !== '').map((t) => t.trim()) : [],
  };
}

/** Tom das opções da avaliação: elogio (4 e 5) ou o que melhorar (1 a 3) — mesma régua de
 *  `arenaReviewToneFor` (Dart) e `reviewToneFor` (portal do atleta). */
export type ArenaReviewTone = 'praise' | 'improve';

export function reviewToneOf(rating: number): ArenaReviewTone {
  return rating >= 4 ? 'praise' : 'improve';
}

export interface ArenaReviewBody {
  tags: string[];
  text: string | null;
}

const TAGS_LINE = /^(Destaques|A melhorar):\s*(.*)$/;

/** Separa as opções do texto livre. App e portal gravam as opções duas vezes: em `tags` e na
 *  primeira linha de `comment` ("Destaques: a, b" / "A melhorar: a, b") para os apps antigos.
 *  O painel mostra as opções como chips, então essa linha sai do texto. Avaliação antiga, sem
 *  `tags`, tem as opções lidas da própria linha. */
export function splitReviewBody(review: Pick<ArenaReview, 'comment' | 'tags'>): ArenaReviewBody {
  const lines = (review.comment ?? '').split('\n');
  const match = TAGS_LINE.exec(lines[0]?.trim() ?? '');
  const rest = match ? lines.slice(1) : lines;
  const text = rest.join('\n').trim() || null;
  if (review.tags.length > 0) return { tags: review.tags, text };
  const parsed = match ? match[2]!.split(',').map((t) => t.trim()).filter(Boolean) : [];
  return { tags: parsed, text };
}

export interface ArenaReviewReputationMetrics {
  totalReviews: number;
  averageRating: number;
  repliedReviews: number;
  repliedPercent: number;
  negativePendingCount: number;
}

/** Espelha `arenaReviewReputationMetricsProvider` (Flutter) — tudo derivado client-side da
 *  lista de reviews, sem depender do agregado `arena_reputation` (que é só leitura server-side). */
export function computeReviewMetrics(reviews: readonly ArenaReview[]): ArenaReviewReputationMetrics {
  const total = reviews.length;
  if (total === 0) {
    return { totalReviews: 0, averageRating: 0, repliedReviews: 0, repliedPercent: 0, negativePendingCount: 0 };
  }
  let replied = 0;
  let negativePending = 0;
  let ratingSum = 0;
  for (const r of reviews) {
    ratingSum += r.rating;
    const hasReply = r.reply != null;
    if (hasReply) replied++;
    if (r.rating <= 2 && !hasReply) negativePending++;
  }
  return {
    totalReviews: total,
    averageRating: ratingSum / total,
    repliedReviews: replied,
    repliedPercent: (replied / total) * 100,
    negativePendingCount: negativePending,
  };
}

/** Faixa de cor da nota: verde (4–5), amarela (3), vermelha (1–2). */
export function ratingTone(rating: number): 'green' | 'yellow' | 'red' {
  if (rating >= 4) return 'green';
  if (rating >= 3) return 'yellow';
  return 'red';
}

export function formatRating(value: number): string {
  return value.toLocaleString('pt-BR', { minimumFractionDigits: 1, maximumFractionDigits: 1 });
}

export function formatRelativeDate(date: Date | null): string {
  if (!date) return '';
  return new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: 'short', year: 'numeric' }).format(date);
}
