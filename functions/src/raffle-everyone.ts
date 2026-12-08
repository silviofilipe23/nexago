import type {UserRecord} from "firebase-admin/auth";
import {getFirestore, type DocumentData} from "firebase-admin/firestore";
import {USER_FLAGS} from "./athlete-base-model";
import {listAllAuthUsers, rowOf, userDocs} from "./backoffice-athlete-base";
import type {DrawCandidate} from "./raffle-draw";
import {evaluateRequirement} from "./raffle-eligibility";
import {
  PROFILE_ONLY_REQUIREMENT_KINDS,
  publicNameOf,
  type RaffleRequirement,
} from "./raffle-model";
import {athleteDisplayName} from "./tournament-spot-pass-grant";

/**
 * Sorteio `everyone`: quem concorre é a base de atletas que o backoffice conta como
 * ATIVA (mesma régua da tela Atletas, `athlete-base-model.ts`: cadastro válido, já
 * entrou, não desativada, não robô, não marcada inativa), com 1 chance cada.
 *
 * Os requisitos que se conferem só com perfil e conta filtram aqui, antes do sorteio.
 * Torneios e reservas pedem consulta por atleta: ficam para `isStillEligible`, só em
 * quem for sorteado — mesmo resultado que conferir todos antes, sem milhares de consultas.
 */

export interface PoolMember {
  uid: string;
  /** Tem o app instalado: ao menos um token em `users/{uid}/tokens` (só o app grava). */
  hasApp: boolean;
  doc: DocumentData | undefined;
  status: string;
  isAthlete: boolean;
  createdAtMs: number | null;
}

const PROFILE_ONLY: readonly string[] = PROFILE_ONLY_REQUIREMENT_KINDS;

/** Puro: membros ativos que passam nos requisitos de perfil/conta → candidatos. */
export function everyoneCandidates(
  members: readonly PoolMember[],
  requirements: readonly RaffleRequirement[],
): DrawCandidate[] {
  const cheap = requirements.filter((r) => PROFILE_ONLY.includes(r.kind));
  return members
    .filter((m) => m.status === "active" && m.isAthlete && m.hasApp)
    .filter((m) => cheap.every((req) => evaluateRequirement(req, {
      user: (m.doc as Record<string, unknown>) ?? null,
      accountCreatedMs: m.createdAtMs,
      paidTournaments: 0,
      bookings: 0,
    }).met === true))
    .map((m) => {
      const name = athleteDisplayName((m.doc as Record<string, unknown>) ?? null);
      const photo = m.doc ? (m.doc["profilePhotoUrl"] ?? m.doc["avatarUrl"] ?? m.doc["photoURL"]) : null;
      return {
        uid: m.uid,
        publicName: publicNameOf(name),
        photoUrl: typeof photo === "string" && photo.trim() ? photo : null,
        luckyNumber: null,
        tickets: 1,
      };
    });
}

/**
 * Uids com o app instalado, a partir dos caminhos dos docs do collection group `tokens`.
 * Só conta `users/{uid}/tokens/{id}` (outra coleção chamada `tokens` não entra).
 */
export function uidsWithApp(tokenPaths: readonly string[]): Set<string> {
  const out = new Set<string>();
  for (const path of tokenPaths) {
    const parts = path.split("/");
    if (parts.length === 4 && parts[0] === "users" && parts[2] === "tokens" && parts[1]) out.add(parts[1]);
  }
  return out;
}

/**
 * O app grava o token FCM em `users/{uid}/tokens/{instalação}` a cada boot e apaga ao
 * sair da conta; o envio de push apaga token inválido (app desinstalado). Os portais web
 * não escrevem ali (usam `webPushSubscriptions`).
 */
export async function hasAppInstalled(uid: string): Promise<boolean> {
  const snap = await getFirestore().collection(`users/${uid}/tokens`).limit(1).get();
  return !snap.empty;
}

/** Carrega Auth + `users` + marcas de inativo + tokens do app e monta os candidatos. */
export async function loadEveryoneCandidates(requirements: readonly RaffleRequirement[]): Promise<DrawCandidate[]> {
  const users: UserRecord[] = await listAllAuthUsers();
  const db = getFirestore();
  const [docs, flagsSnap, tokensSnap] = await Promise.all([
    userDocs(users.map((u) => u.uid)),
    db.collection(USER_FLAGS).get(),
    db.collectionGroup("tokens").select().get(),
  ]);
  const withApp = uidsWithApp(tokensSnap.docs.map((d) => d.ref.path));
  const flags = new Map(flagsSnap.docs.map((d) => [d.id, d.data()]));
  const members: PoolMember[] = users.map((u) => {
    const doc = docs.get(u.uid);
    const row = rowOf(u, doc, flags.get(u.uid));
    return {
      uid: u.uid,
      hasApp: withApp.has(u.uid),
      doc,
      status: row.status,
      isAthlete: row.isAthlete,
      createdAtMs: row.createdAtMs,
    };
  });
  return everyoneCandidates(members, requirements);
}
