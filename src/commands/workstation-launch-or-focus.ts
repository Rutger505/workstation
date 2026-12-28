#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// workstation-launch-or-focus [--tui] CLASS COMMAND...: focus the window whose class matches the regex CLASS, else start COMMAND.
// --tui runs COMMAND in ghostty with CLASS as its class.
import { $ } from "bun";
import { hyprctl } from "../lib/hyprland.ts";
import { die, launchApp } from "../lib/shell.ts";

const args = process.argv.slice(2);
const tui = args[0] === "--tui";
const [name, ...command] = tui ? args.slice(1) : args;
if (!name || command.length === 0) die("usage: workstation-launch-or-focus [--tui] CLASS COMMAND...");

const pattern = new RegExp(`^(${name})$`);
const clients = await hyprctl<{ class: string; address: string }[]>("clients");
const window = clients.find((client) => pattern.test(client.class));

if (window) {
  await $`hyprctl dispatch ${`hl.dsp.focus({ window = "address:${window.address}" })`}`.quiet();
} else if (tui) {
  launchApp("ghostty", `--class=${name}`, "-e", ...command);
} else {
  launchApp(...command);
}
