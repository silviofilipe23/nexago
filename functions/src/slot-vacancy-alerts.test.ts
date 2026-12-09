import assert from "node:assert/strict";
import {test} from "node:test";

import {
  alertWantsFreedSlot,
  buildSlotsDeepLink,
  extractBookingSlotMatch,
  hhmmToMinutes,
  isBookingCanceledTransition,
  normalizeBookingStatus,
} from "./slot-vacancy-alerts";

test("normalizeBookingStatus lowercases", () => {
  assert.equal(normalizeBookingStatus("Canceled"), "canceled");
});

test("isBookingCanceledTransition detects new cancel", () => {
  assert.equal(
    isBookingCanceledTransition({status: "active"}, {status: "canceled"}),
    true
  );
  assert.equal(
    isBookingCanceledTransition({status: "canceled"}, {status: "canceled"}),
    false
  );
  assert.equal(isBookingCanceledTransition(undefined, {status: "active"}), false);
});

test("extractBookingSlotMatch parses booking fields", () => {
  const match = extractBookingSlotMatch({
    arenaId: "arena1",
    courtId: "court2",
    date: "2026-05-23",
    startTime: "10:00",
    endTime: "11:00",
    arenaName: "Arena CFC",
    athleteId: "user_a",
  });
  assert.ok(match);
  assert.equal(match?.dateKey, "2026-05-23");
  assert.equal(match?.canceledByAthleteId, "user_a");
});

const freed = (startTime: string, endTime: string) => ({startTime, endTime});

test("hhmmToMinutes reads HH:MM and rejects junk", () => {
  assert.equal(hhmmToMinutes("19:00"), 1140);
  assert.equal(hhmmToMinutes("07:30:00"), 450);
  assert.equal(hhmmToMinutes("24:00"), 1440);
  assert.equal(hhmmToMinutes("24:30"), null);
  assert.equal(hhmmToMinutes(""), null);
  assert.equal(hhmmToMinutes(undefined), null);
});

test("alertWantsFreedSlot: day alert (no startTime) takes any freed slot", () => {
  assert.equal(alertWantsFreedSlot({}, freed("08:00", "09:00")), true);
  assert.equal(alertWantsFreedSlot({startTime: ""}, freed("22:00", "23:00")), true);
});

test("alertWantsFreedSlot: time alert fires only when the freed slot crosses it", () => {
  const alert = {startTime: "19:00", endTime: "20:00"};
  assert.equal(alertWantsFreedSlot(alert, freed("19:00", "20:00")), true);
  assert.equal(alertWantsFreedSlot(alert, freed("18:00", "21:00")), true);
  assert.equal(alertWantsFreedSlot(alert, freed("19:30", "20:30")), true);
  assert.equal(alertWantsFreedSlot(alert, freed("18:00", "19:00")), false);
  assert.equal(alertWantsFreedSlot(alert, freed("20:00", "21:00")), false);
  assert.equal(alertWantsFreedSlot(alert, freed("08:00", "09:00")), false);
});

test("alertWantsFreedSlot: time alert without endTime assumes one hour", () => {
  const alert = {startTime: "19:00"};
  assert.equal(alertWantsFreedSlot(alert, freed("19:30", "20:00")), true);
  assert.equal(alertWantsFreedSlot(alert, freed("20:00", "21:00")), false);
});

test("alertWantsFreedSlot: windows crossing midnight", () => {
  const late = {startTime: "23:00", endTime: "00:00"};
  assert.equal(alertWantsFreedSlot(late, freed("23:00", "24:00")), true);
  assert.equal(alertWantsFreedSlot(late, freed("22:00", "23:00")), false);
});

test("alertWantsFreedSlot: booking without readable time still notifies", () => {
  assert.equal(alertWantsFreedSlot({startTime: "19:00"}, freed("", "")), true);
});

test("buildSlotsDeepLink opens on the alert's time when given", () => {
  const match = extractBookingSlotMatch({
    arenaId: "a1",
    courtId: "q1",
    date: "2026-12-10",
    startTime: "18:00",
    endTime: "20:00",
  })!;
  assert.equal(
    buildSlotsDeepLink(match),
    "/arena/a1/slots?date=2026-12-10&courtId=q1&startTime=18%3A00"
  );
  assert.equal(
    buildSlotsDeepLink(match, "19:00"),
    "/arena/a1/slots?date=2026-12-10&courtId=q1&startTime=19%3A00"
  );
});
