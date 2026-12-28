import { $ } from "bun";

const systemUnits: string[] = [];
const userUnits: string[] = [];

/** Enabled together at the end of the run: every systemctl enable reloads all units */
export function enable(...units: string[]): void {
  systemUnits.push(...units);
}

export function enableUser(...units: string[]): void {
  userUnits.push(...units);
}

export async function enableUnits(): Promise<void> {
  if (systemUnits.length > 0) await $`sudo systemctl enable ${systemUnits}`;
  if (userUnits.length > 0) await $`systemctl --user enable ${userUnits}`;
}
