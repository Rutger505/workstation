#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// workstation-dim on|off: laptop screen to 5% while idle (hypridle-laptop.conf) and back
import { existsSync, rmSync } from "node:fs";
import { $ } from "bun";
import { readBacklight } from "../lib/backlight.ts";
import { runtimeDir } from "../lib/paths.ts";
import { die } from "../lib/shell.ts";

// workstation-power-tune changes the level to return to while this exists
const dimmed = `${runtimeDir}/workstation-dimmed`;

switch (process.argv[2]) {
  case "on": {
    const backlight = await readBacklight();
    if (!backlight) die("workstation-dim: no backlight");
    if (backlight.current > Math.floor(backlight.max / 20) + 1) {
      await $`brightnessctl -q -c backlight -s set 5%`;
      await Bun.write(dimmed, "");
    }
    break;
  }
  case "off":
    if (existsSync(dimmed)) {
      await $`brightnessctl -q -c backlight -r`;
      rmSync(dimmed);
    }
    break;
  default:
    die("usage: workstation-dim on|off");
}
