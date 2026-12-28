#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Brightness keys: 5% grid, lowest step 5%: the panel's own minimum is higher, so below it nothing changes.
import { readBacklight, setBacklight } from "../lib/backlight.ts";
import { tryLock } from "../lib/lock.ts";
import { die } from "../lib/shell.ts";

const direction = process.argv[2];
if (direction !== "up" && direction !== "down") die("usage: workstation-brightness up|down");

// Key repeat (40/s) outruns backlight writes; overlapping runs read the same value and lose steps
if (!tryLock("workstation-brightness")) process.exit(0);

const backlight = await readBacklight();
if (!backlight) die("workstation-brightness: no backlight");
const { current, max } = backlight;

const percent = Math.floor((current * 100 + max / 2) / max);
const step = direction === "up" ? Math.floor(percent / 5) + 1 : Math.floor((percent - 1) / 5);
const target = Math.min(100, Math.max(5, step * 5));

let raw = Math.floor((target * max + 50) / 100);
if (raw === current) raw += direction === "up" ? 1 : -1;
await setBacklight(Math.min(max, Math.max(1, raw)));
