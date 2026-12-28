#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Prints laptop or desktop: a laptop has a system battery.
// `workstation-machine battery` prints that battery's sysfs directory instead, or fails on a desktop.
// WORKSTATION_POWER_SUPPLY replaces /sys/class/power_supply to test with a fake battery.
import { systemBattery } from "../lib/machine.ts";

const battery = systemBattery();
if (process.argv[2] !== "battery") {
  console.log(battery ? "laptop" : "desktop");
} else if (battery) {
  console.log(battery);
} else {
  process.exit(1);
}
