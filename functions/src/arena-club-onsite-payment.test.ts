/** Clubinho: gestor confirma pagamento feito na arena. */
import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {
  confirmClubParticipantPaymentCore,
  type ConfirmOnsitePaymentDeps,
} from "./arena-club-onsite-payment";

const SESSION = "club_c1_2030-07-26";
const sessionPath = `arenaClubSessions/${SESSION}`;
const participantPath = (id: string): string => `${sessionPath}/clubParticipants/${id}`;

function setup(sessionOverrides: Record<string, unknown> = {}): {fake: FakeFirestore; db: Firestore} {
  const fake = new FakeFirestore();
  fake.seedDoc(sessionPath, {
    clubId: "c1",
    arenaId: "arena1",
    arenaName: "Arena Sol",
    clubName: "Clubinho da tarde",
    date: "2030-07-26",
    startTime: "15:00",
    endTime: "19:00",
    status: "scheduled",
    capacity: 4,
    confirmedCount: 1,
    pendingCount: 1,
    priceReais: 15,
    blockBookingIds: [],
    ...sessionOverrides,
  });
  return {fake, db: fake as unknown as Firestore};
}

function deps(overrides: Partial<ConfirmOnsitePaymentDeps> = {}): ConfirmOnsitePaymentDeps {
  return {
    deletePayment: async () => undefined,
    notify: async () => undefined,
    ...overrides,
  };
}

function isHttpsError(code: string): (e: unknown) => boolean {
  return (e) => e instanceof HttpsError && e.code === code;
}

const PAID = {paid: true, byUid: "manager1"};

describe("confirmClubParticipantPaymentCore", () => {
  it("marca como paga a vaga onsite já confirmada, sem mexer nos contadores", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid1"), {
      athleteId: "uid1", status: "confirmed", paymentMethod: "onsite", amountReais: 15,
    });

    const result = await confirmClubParticipantPaymentCore(db, SESSION, "uid1", PAID, deps());

    assert.equal(result.outcome, "marked_paid");
    const p = fake.store.get(participantPath("uid1"))!;
    assert.equal(p["onsitePaid"], true);
    assert.equal(p["onsitePaidByUid"], "manager1");
    assert.equal(p["status"], "confirmed");
    assert.equal(fake.store.get(sessionPath)!["confirmedCount"], 1);
  });

  it("é idempotente quando a vaga já está paga", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid1"), {
      athleteId: "uid1", status: "confirmed", paymentMethod: "onsite", onsitePaid: true,
    });

    const result = await confirmClubParticipantPaymentCore(db, SESSION, "uid1", PAID, deps());
    assert.equal(result.outcome, "unchanged");
  });

  it("converte PIX pendente em pago na arena: cancela a cobrança, ajusta contadores e avisa", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid2"), {
      athleteId: "uid2", status: "pending_payment", paymentMethod: "pix",
      asaasPaymentId: "pay_2", pixCopyPaste: "000201...", amountReais: 15,
    });
    const deleted: string[] = [];
    const notified: string[] = [];

    const result = await confirmClubParticipantPaymentCore(db, SESSION, "uid2", PAID, deps({
      deletePayment: async (id) => {
        deleted.push(id);
      },
      notify: async (i) => {
        notified.push(i.userId);
      },
    }));

    assert.equal(result.outcome, "converted");
    assert.deepEqual(deleted, ["pay_2"]);
    assert.deepEqual(notified, ["uid2"]);
    const p = fake.store.get(participantPath("uid2"))!;
    assert.equal(p["status"], "confirmed");
    assert.equal(p["paymentMethod"], "onsite");
    assert.equal(p["onsitePaid"], true);
    assert.equal(p["asaasPaymentId"], null);
    assert.equal(p["platformFeeReais"], 0);
    const session = fake.store.get(sessionPath)!;
    assert.equal(session["confirmedCount"], 2);
    assert.equal(session["pendingCount"], 0);
  });

  it("não converte se o Asaas recusar o cancelamento do PIX (pode ter acabado de pagar)", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid2"), {
      athleteId: "uid2", status: "pending_payment", asaasPaymentId: "pay_2",
    });

    await assert.rejects(
      confirmClubParticipantPaymentCore(db, SESSION, "uid2", PAID, deps({
        deletePayment: async () => {
          throw new Error("payment already received");
        },
      })),
      isHttpsError("failed-precondition"),
    );
    assert.equal(fake.store.get(participantPath("uid2"))!["status"], "pending_payment");
    assert.equal(fake.store.get(sessionPath)!["pendingCount"], 1);
  });

  it("recusa vaga já paga pelo PIX", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid3"), {
      athleteId: "uid3", status: "confirmed", paymentMethod: "pix", asaasPaymentId: "pay_3",
    });

    await assert.rejects(
      confirmClubParticipantPaymentCore(db, SESSION, "uid3", PAID, deps()),
      /PIX/,
    );
  });

  it("recusa quem já saiu da lista e sessão cancelada", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid4"), {athleteId: "uid4", status: "canceled"});
    await assert.rejects(
      confirmClubParticipantPaymentCore(db, SESSION, "uid4", PAID, deps()),
      isHttpsError("failed-precondition"),
    );

    const canceled = setup({status: "canceled"});
    canceled.fake.seedDoc(participantPath("uid1"), {
      athleteId: "uid1", status: "confirmed", paymentMethod: "onsite",
    });
    await assert.rejects(
      confirmClubParticipantPaymentCore(canceled.db, SESSION, "uid1", PAID, deps()),
      /cancelada/,
    );
  });

  it("confirma pagamento de vaga onsite em sessão já concluída", async () => {
    const {fake, db} = setup({status: "completed"});
    fake.seedDoc(participantPath("guest_x"), {
      athleteId: null, status: "confirmed", paymentMethod: "onsite",
    });

    const result = await confirmClubParticipantPaymentCore(db, SESSION, "guest_x", PAID, deps());
    assert.equal(result.outcome, "marked_paid");
  });

  it("desfaz a marcação de pagamento na arena", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid1"), {
      athleteId: "uid1", status: "confirmed", paymentMethod: "onsite", onsitePaid: true,
      onsitePaidByUid: "manager1",
    });

    const result = await confirmClubParticipantPaymentCore(
      db, SESSION, "uid1", {paid: false, byUid: "manager1"}, deps(),
    );

    assert.equal(result.outcome, "unmarked");
    const p = fake.store.get(participantPath("uid1"))!;
    assert.equal(p["onsitePaid"], false);
    assert.equal(p["onsitePaidByUid"], null);
    assert.equal(p["status"], "confirmed");
  });

  it("não deixa desfazer pagamento de PIX", async () => {
    const {fake, db} = setup();
    fake.seedDoc(participantPath("uid3"), {athleteId: "uid3", status: "confirmed", paymentMethod: "pix"});
    await assert.rejects(
      confirmClubParticipantPaymentCore(db, SESSION, "uid3", {paid: false, byUid: "m"}, deps()),
      isHttpsError("failed-precondition"),
    );
  });

  it("participante inexistente → not-found", async () => {
    const {db} = setup();
    await assert.rejects(
      confirmClubParticipantPaymentCore(db, SESSION, "nobody", PAID, deps()),
      isHttpsError("not-found"),
    );
  });
});
