#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Run by the lock screen after 10 s without input: suspends a laptop on battery, unless idle is inhibited (Super+Ctrl+I)
import { $ } from "bun";
import { readBattery } from "../lib/battery.ts";
import { idleInhibited } from "../lib/idle.ts";

const battery = readBattery();
if (battery && !battery.charger.plugged && !(await idleInhibited())) await $`systemctl suspend-then-hibernate`;
