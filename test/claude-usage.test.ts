import { expect, test } from "bun:test";
import { usageStatus } from "../src/lib/claude-usage.ts";

const usage = (week: number) => ({ five_hour: { utilization: 10 }, seven_day: { utilization: week } });
const minutes = 60_000;

test("current numbers", () => {
  expect(usageStatus("valid", usage(63), 5 * minutes))
    .toEqual({ text: "󰚩 63%", tooltip: "Claude usage\nSession 10%\nWeek 63%", class: [] });
  expect(usageStatus("valid", usage(90), 0)!.class).toEqual(["high"]);
});

test("old numbers are marked", () => {
  const status = usageStatus("valid", usage(63), 11 * minutes)!;
  expect(status.text).toBe("󰚩 63%");
  expect(status.tooltip).toContain("Not current, last updated");
  expect(status.class).toEqual(["stale"]);
});

test("expired and logged out warn, with or without numbers", () => {
  const expired = usageStatus("expired", usage(63), 11 * minutes)!;
  expect(expired.text).toBe("󰚩 63% 󰀦");
  expect(expired.tooltip).toContain("token expired");
  expect(expired.class).toEqual(["expired", "stale"]);
  expect(usageStatus("loggedout", null, Infinity)!.text).toBe("󰚩 󰀦");
});

test("hidden before the first numbers", () => {
  expect(usageStatus("valid", null, Infinity)).toBeNull();
});
