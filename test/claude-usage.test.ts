import { expect, test } from "bun:test";
import { usageStatus } from "../src/lib/claude-usage.ts";

const usage = (week: number) => ({ five_hour: { utilization: 10 }, seven_day: { utilization: week } });

test("numbers", () => {
  expect(usageStatus(false, usage(63))).toEqual({ text: "󰚩 63%", tooltip: "Claude usage\nSession 10%\nWeek 63%", class: "" });
  expect(usageStatus(false, usage(90))!.class).toBe("high");
});

test("logged out warns, with or without numbers", () => {
  expect(usageStatus(true, usage(90))).toMatchObject({ text: "󰚩 90% 󰀦", class: "loggedout" });
  expect(usageStatus(true, null)!.text).toBe("󰚩 󰀦");
});

test("hidden before the first numbers", () => {
  expect(usageStatus(false, null)).toBeNull();
});
