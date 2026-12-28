import { $ } from "bun";

/** The laptop panel's backlight, null without one */
export async function readBacklight(): Promise<{ current: number; max: number } | null> {
  const result = await $`brightnessctl -m -c backlight`.quiet().nothrow();
  const [, , current, , max] = result.stdout.toString().split("\n")[0]!.split(",");
  return result.exitCode === 0 && max ? { current: Number(current), max: Number(max) } : null;
}

export async function setBacklight(raw: number): Promise<void> {
  await $`brightnessctl -q -c backlight set ${raw}`;
}
