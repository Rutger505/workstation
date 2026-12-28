#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+I: keep the laptop from dimming until toggled off; the desktop has no idle actions.
// `workstation-idle-toggle status`: bar JSON, nothing while off.
import { $ } from "bun";
import { idleInhibited, idleInhibitUnit } from "../lib/idle.ts";
import { isLaptop } from "../lib/machine.ts";

if (process.argv[2] === "status") {
  if (await idleInhibited()) console.log(JSON.stringify({ text: "󰅶", tooltip: "Idle inhibited (Super+Ctrl+I)" }));
} else if (isLaptop()) {
  if (await idleInhibited()) {
    await $`systemctl --user stop ${idleInhibitUnit}`;
  } else {
    await $`systemd-run --user -q --collect --unit ${idleInhibitUnit} systemd-inhibit --what=idle --who=workstation ${"--why=Idle inhibit toggled by hand"} sleep infinity`;
  }
  await $`qs ipc call bar refresh idle`.quiet();
}
