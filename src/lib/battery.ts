import { readdirSync } from "node:fs";
import { dirname } from "node:path";
import { readText } from "./files.ts";
import { systemBattery } from "./machine.ts";

const icons = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];

interface Battery {
  percent: number;
  status: string;
  volts: number;
  watts: number;
  time: { label: string; value: string } | null;
  health: number | null;
  cycles: number;
  charger: { plugged: boolean; description: string };
}

const compact = (value: number): string => String(Number(value.toPrecision(6)));
const duration = (hours: number): string => hours >= 1 ? `${hours.toFixed(1)}h` : `${Math.trunc(hours * 60)}m`;

/** USB-C PD (UCSI): voltage_now is the negotiated voltage, current_max the charger's limit at that voltage */
function readCharger(supplies: string): Battery["charger"] {
  const plugged = readdirSync(supplies).sort().map((name) => `${supplies}/${name}`)
    .filter((supply) => readText(`${supply}/online`) === "1");
  for (const supply of plugged) {
    const [volts, amps] = ["voltage_now", "current_max"].map((name) => readText(`${supply}/${name}`));
    if (!volts || !amps) continue;
    const [v, a] = [Number(volts) / 1e6, Number(amps) / 1e6];
    return { plugged: true, description: `${(v * a).toFixed(0)}W ${compact(v)}V ${compact(a)}A` };
  }
  return { plugged: plugged.length > 0, description: "" };
}

/** Null on a desktop */
export function readBattery(): Battery | null {
  const path = systemBattery();
  if (!path) return null;

  const values = new Map(readText(`${path}/uevent`).split("\n").map((line) => {
    const [key = "", value = ""] = line.replace(/^POWER_SUPPLY_/, "").split("=");
    return [key, value];
  }));
  const number = (key: string): number => Number(values.get(key) || 0);

  const status = values.get("STATUS") ?? "";
  const volts = number("VOLTAGE_NOW") / 1e6;
  // Batteries report energy (uWh, uW) or charge (uAh, uA); some report the rate negative while discharging
  const unit = values.has("ENERGY_NOW") ? "ENERGY" : "CHARGE";
  const [now, full, design] = [number(`${unit}_NOW`), number(`${unit}_FULL`), number(`${unit}_FULL_DESIGN`)];
  const current = Math.abs(number("CURRENT_NOW"));
  const rate = unit === "CHARGE" ? current : values.has("POWER_NOW") ? Math.abs(number("POWER_NOW")) : current * volts;

  return {
    percent: number("CAPACITY"),
    status,
    volts,
    watts: unit === "CHARGE" ? rate / 1e6 * volts : rate / 1e6,
    time: rate > 0 && status === "Charging" ? { label: "Full in", value: duration((full - now) / rate) }
      : rate > 0 && status === "Discharging" ? { label: "Time left", value: duration(now / rate) }
      : null,
    health: design > 0 ? Math.round(full / design * 100) : null,
    cycles: number("CYCLE_COUNT"),
    charger: readCharger(dirname(path)),
  };
}

export function batteryStatus({ percent, status, watts, time }: Battery): { text: string; tooltip: string; class: string } {
  const charging = status === "Charging";
  const icon = charging ? "󰂄" : icons[Math.min(9, Math.floor(percent / 10))];
  const level = percent <= 10 ? "critical" : percent <= 20 ? "low" : "";
  return {
    text: `${icon} ${percent}%${time ? ` ${time.value}` : ""}`,
    tooltip: `${status}, ${watts.toFixed(0)}W${time ? `, ${time.label.toLowerCase()} ${time.value}` : ""}`,
    class: charging ? "charging" : status === "Discharging" ? level : "",
  };
}

export function batteryDetails({ percent, status, volts, watts, time, health, cycles, charger }: Battery): string[] {
  const row = (label: string, value: string) => `${label.padEnd(11)} ${value}`;
  return [
    charger.description === "" && status === "Charging"
      ? row("Into battery", `${watts.toFixed(0)}W ${volts.toFixed(1)}V ${(volts > 0 ? watts / volts : 0).toFixed(2)}A`)
      : row("Charger", charger.description || (charger.plugged ? "connected" : "not connected")),
    row("Battery", `${percent}%, ${status.toLowerCase()}, ${watts.toFixed(0)}W`),
    ...(time ? [row(time.label, time.value)] : []),
    row("Health", `${health === null ? "unknown" : `${health}%`}${cycles > 0 ? `, ${cycles} cycles` : ""}`),
  ];
}
