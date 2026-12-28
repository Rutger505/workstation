#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// After a resume Hyprland sends no frame callbacks until the cursor moves, so the lock screen keeps
// its frame from before the sleep and shows no typing. Hyprland gives up the seat around the sleep
// and drops every keyboard: a nudge before they are back is lost.
import { $ } from "bun";
import { hyprctl } from "../lib/hyprland.ts";

for (let attempt = 0; attempt < 50; attempt++) {
  if ((await hyprctl<{ keyboards: unknown[] }>("devices")).keyboards.length > 0) break;
  await Bun.sleep(100);
}

const { x, y } = await hyprctl<{ x: number; y: number }>("cursorpos");
for (const target of [x + 1, x]) await $`hyprctl dispatch ${`hl.dsp.cursor.move({ x = ${target}, y = ${y} })`}`.quiet();
