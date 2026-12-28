#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// The system battery as bar JSON, prints nothing on a desktop
import { batteryStatus, readBattery } from "../lib/battery.ts";

const battery = readBattery();
if (battery) console.log(JSON.stringify(batteryStatus(battery)));
