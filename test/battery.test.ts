import { expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { batteryDetails, batteryStatus, readBattery } from "../src/lib/battery.ts";

async function withSupplies(files: Record<string, string>, check: () => void): Promise<void> {
  const dir = mkdtempSync(`${tmpdir()}/workstation-battery.`);
  process.env.WORKSTATION_POWER_SUPPLY = dir;
  try {
    mkdirSync(dir, { recursive: true });
    for (const [path, content] of Object.entries(files)) await Bun.write(`${dir}/${path}`, `${content}\n`);
    check();
  } finally {
    delete process.env.WORKSTATION_POWER_SUPPLY;
    rmSync(dir, { recursive: true });
  }
}

const uevent = (values: Record<string, string | number>): string =>
  Object.entries(values).map(([key, value]) => `POWER_SUPPLY_${key}=${value}`).join("\n");

test("discharging, counted in energy", async () => {
  await withSupplies({
    "BAT0/type": "Battery",
    "BAT0/uevent": uevent({ STATUS: "Discharging", CAPACITY: 57, VOLTAGE_NOW: 15e6, POWER_NOW: -10e6,
      ENERGY_NOW: 30e6, ENERGY_FULL: 50e6, ENERGY_FULL_DESIGN: 60e6, CYCLE_COUNT: 12 }),
  }, () => {
    const battery = readBattery()!;
    expect(batteryStatus(battery)).toEqual({ text: "󰁿 57% 3.0h", tooltip: "Discharging, 10W, time left 3.0h", class: "" });
    expect(batteryDetails(battery)).toEqual([
      "Charger     not connected", "Battery     57%, discharging, 10W", "Time left   3.0h", "Health      83%, 12 cycles"]);
  });
});

test("charging, counted in charge, with a USB-C charger", async () => {
  await withSupplies({
    "BAT0/type": "Battery",
    "BAT0/uevent": uevent({ STATUS: "Charging", CAPACITY: 100, VOLTAGE_NOW: 12e6, CURRENT_NOW: 2e6, CHARGE_NOW: 3e6, CHARGE_FULL: 4e6 }),
    "ucsi-source-psy-1/online": "1",
    "ucsi-source-psy-1/voltage_now": "20000000",
    "ucsi-source-psy-1/current_max": "3250000",
  }, () => {
    const battery = readBattery()!;
    expect(batteryStatus(battery)).toEqual({ text: "󰂄 100% 30m", tooltip: "Charging, 24W, full in 30m", class: "charging" });
    expect(batteryDetails(battery)[0]).toBe("Charger     65W 20V 3.25A");
    expect(batteryDetails(battery).at(-1)).toBe("Health      unknown");
  });
});

test("a mouse's battery doesn't make a laptop", async () => {
  await withSupplies({ "hid/type": "Battery", "hid/scope": "Device" }, () => expect(readBattery()).toBeNull());
});
