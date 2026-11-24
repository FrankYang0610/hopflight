import assert from "node:assert/strict";
import test from "node:test";
import { flightTimes, time } from "../public/flight-format.js";

test("local departure and arrival use each airport's offset on its own date", () => {
  const places = { YYZ: { time_zone: "America/Toronto" }, DEL: { time_zone: "Asia/Kolkata" } };
  const flight = {
    origin: "YYZ",
    destination: "DEL",
    departure_local: "2026-11-25T18:00",
    arrival_local: "2026-11-26T17:30",
  };
  assert.equal(
    flightTimes(flight, places),
    "11/25/2026 18:00 (America/Toronto GMT-05:00) → 11/26/2026 17:30 (Asia/Kolkata GMT+05:30)",
  );
});

test("local clocks on either side of a daylight-saving transition use different offsets", () => {
  const places = { YYZ: { time_zone: "America/Toronto" }, YOW: { time_zone: "America/Toronto" } };
  const flight = {
    origin: "YYZ",
    destination: "YOW",
    departure_local: "2026-03-08T01:30",
    arrival_local: "2026-03-08T03:30",
  };
  assert.equal(
    flightTimes(flight, places),
    "03/08/2026 01:30 (America/Toronto GMT-05:00) → 03/08/2026 03:30 (America/Toronto GMT-04:00)",
  );
});

test("a repeated local hour keeps both offsets unless the source supplies an instant", () => {
  const places = { YOW: { time_zone: "America/Toronto" } };
  const flight = {
    origin: "YOW",
    destination: "YOW",
    departure_local: "2026-11-01T01:30",
    arrival_local: "2026-11-01T02:30",
  };
  assert.match(flightTimes(flight, places), /01:30 \(America\/Toronto GMT-04:00 \/ GMT-05:00\)/);
  assert.equal(time("2026-11-01T05:30:00Z", "America/Toronto"), "11/01/2026 01:30 (America/Toronto GMT-04:00)");
  assert.equal(time("2026-11-01T06:30:00Z", "America/Toronto"), "11/01/2026 01:30 (America/Toronto GMT-05:00)");
});
