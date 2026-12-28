#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+P: charger and battery details, laptop only
import { batteryDetails, readBattery } from "../lib/battery.ts";
import { menu } from "../lib/menu.ts";

const battery = readBattery();
if (battery) await menu(batteryDetails(battery), { info: true });
