import { readdirSync } from "node:fs";
import { readText } from "./files.ts";

/** The system battery's sysfs directory, null on a desktop: mice and headsets report theirs with scope Device */
export function systemBattery(): string | null {
  const supplies = process.env.WORKSTATION_POWER_SUPPLY || "/sys/class/power_supply";
  const battery = readdirSync(supplies).sort().map((name) => `${supplies}/${name}`)
    .find((supply) => readText(`${supply}/type`) === "Battery" && readText(`${supply}/scope`) !== "Device");
  return battery ?? null;
}

export const isLaptop = (): boolean => systemBattery() !== null;
