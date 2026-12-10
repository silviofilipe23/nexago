import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {calculateBookingTotal} from "./arena-pricing";

const WEEKDAYS = [
  "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
];

/** Quadra de R$ 70/h, slot de 1h, aberta das 17:00 à meia-noite todo dia. */
const openUntilMidnight = {
  basePricePerHourReais: 70,
  slotDurationMinutes: 60,
  availabilitySchedule: Object.fromEntries(
    WEEKDAYS.map((day) => [day, [{start: "17:00", end: "00:00"}]]),
  ),
};

function totalFor(startTime: string, endTime: string) {
  return calculateBookingTotal({
    arenaId: "arena",
    courtId: "quadra-1",
    dateKey: "2026-12-10",
    startTime,
    endTime,
    courtData: openUntilMidnight,
    arenaFallback: null,
    promotions: [],
  });
}

const startsOf = (result: ReturnType<typeof totalFor>) =>
  result.lineItems.map((item) => item.startTime);

describe("calculateBookingTotal: dia que fecha à meia-noite", () => {
  it("1h antes das 23h não cobra o horário das 23:00", () => {
    const result = totalFor("18:00", "19:00");
    assert.equal(result.amountReais, 70);
    assert.deepEqual(startsOf(result), ["18:00"]);
  });

  it("2h no meio da noite cobra só os dois horários", () => {
    const result = totalFor("20:00", "22:00");
    assert.equal(result.amountReais, 140);
    assert.deepEqual(startsOf(result), ["20:00", "21:00"]);
  });

  it("o último horário (23:00–00:00) é cobrado uma vez", () => {
    const result = totalFor("23:00", "00:00");
    assert.equal(result.amountReais, 70);
    assert.deepEqual(startsOf(result), ["23:00"]);
  });

  it("até a meia-noite inclui o último horário", () => {
    const result = totalFor("22:00", "00:00");
    assert.equal(result.amountReais, 140);
    assert.deepEqual(startsOf(result), ["22:00", "23:00"]);
  });
});
