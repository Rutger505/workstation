#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// workstation-monitor-brightness list                 "<output> <percent>" per screen with brightness control
// workstation-monitor-brightness set OUTPUT PERCENT   lowest 1% instead of off, 5% on laptop panels
// Laptop panels use the backlight, monitors DDC/CI. Finding a monitor's I2C bus takes seconds, so list remembers it for set.
import { appendFileSync, writeFileSync } from "node:fs";
import { $ } from "bun";
import { readBacklight, setBacklight } from "../lib/backlight.ts";
import { readText } from "../lib/files.ts";
import { hyprctl } from "../lib/hyprland.ts";
import { runtimeDir } from "../lib/paths.ts";
import { die } from "../lib/shell.ts";

const buses = `${runtimeDir}/workstation-monitor-buses`;
const isPanel = (output: string): boolean => /^(eDP|LVDS|DSI)-/.test(output);
const toPercent = (current: number, max: number): number => Math.floor((current * 100 + max / 2) / max);

async function listPanel(): Promise<void> {
  const output = (await hyprctl<{ name: string }[]>("monitors", "all")).find(({ name }) => isPanel(name))?.name;
  const backlight = output && await readBacklight();
  if (backlight) console.log(output, toPercent(backlight.current, backlight.max));
}

async function detectMonitors(): Promise<{ output: string; bus: string }[]> {
  const displays = (await $`ddcutil detect --brief`.quiet().nothrow()).stdout.toString().split(/\n(?=\S)/);
  return displays.flatMap((display) => {
    const bus = display.match(/I2C bus:.*\/i2c-(\d+)/)?.[1];
    const output = display.match(/DRM.connector:\s*(?:card\d+-)?(\S+)/)?.[1];
    return bus && output && !isPanel(output) ? [{ output, bus }] : [];
  });
}

async function listMonitor(output: string, bus: string): Promise<void> {
  const [, , , current, max] = (await $`ddcutil --bus ${bus} --brief getvcp 10`.quiet().nothrow()).stdout.toString().trim().split(/\s+/);
  if (!/^\d+$/.test(current ?? "") || !/^[1-9]\d*$/.test(max ?? "")) return;
  appendFileSync(buses, `${output} ${bus} ${max}\n`);
  console.log(output, toPercent(Number(current), Number(max)));
}

async function set(output: string, wanted: number): Promise<void> {
  if (isPanel(output)) {
    const backlight = await readBacklight();
    if (!backlight) die("workstation-monitor-brightness: no backlight");
    await setBacklight(Math.floor((Math.max(5, wanted) * backlight.max + 50) / 100));
    return;
  }
  const [, bus, max] = readText(buses).split("\n").map((line) => line.split(" ")).find(([name]) => name === output) ?? [];
  if (!bus) die(`workstation-monitor-brightness: ${output} isn't in the last list`);
  await $`ddcutil --bus ${bus} --noverify setvcp 10 ${Math.max(1, Math.floor((wanted * Number(max) + 50) / 100))}`;
}

const [action, output, percent] = process.argv.slice(2);
if (action === "list") {
  await listPanel();
  writeFileSync(buses, "");
  await Promise.all((await detectMonitors()).map((monitor) => listMonitor(monitor.output, monitor.bus)));
} else if (action === "set" && output && Number.isInteger(Number(percent))) {
  await set(output, Math.min(100, Math.max(1, Number(percent))));
} else {
  die("usage: workstation-monitor-brightness list | set OUTPUT PERCENT");
}
