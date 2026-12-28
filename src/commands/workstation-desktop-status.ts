#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Laptop bar: whether the desktop answers ping over Tailscale (the LAN IP only answers at home), as a reminder to shut it down.
// Prints nothing on the desktop itself; the daily-driver VM has no battery but runs on the laptop.
import { $ } from "bun";
import { isLaptop } from "../lib/machine.ts";
import { succeeds } from "../lib/shell.ts";

if (!isLaptop() && !(await succeeds($`systemd-detect-virt --quiet --vm`))) process.exit(0);
const on = await succeeds($`ping -c 1 -W 2 rutger-desktop`);
console.log(JSON.stringify(on
  ? { text: "󰍹 󰀦", tooltip: "Desktop is still on, don't forget to shut it down", class: "on" }
  : { text: "󰍹", tooltip: "Desktop is off", class: "off" }));
