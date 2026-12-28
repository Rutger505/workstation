#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// workstation-monitors OUTPUT: ask what a new monitor does (extend, mirror, only this one, disable).
// Hyprland runs it for unknown monitors; ~/.config/hypr/monitors.lua saves the choice per monitor.
// Placing it and changing it later: the display panel (Super+Ctrl+D).
import { $ } from "bun";
import { readText } from "../lib/files.ts";
import { hyprctl } from "../lib/hyprland.ts";
import { tryLock } from "../lib/lock.ts";
import { menu } from "../lib/menu.ts";
import { stateDir } from "../lib/paths.ts";
import { die } from "../lib/shell.ts";

const choices: Record<string, string> = {
  Extend: "extend",
  Mirror: "mirror",
  "Only this monitor": "only",
  Disable: "disable",
};

const output = process.argv[2];
if (!output) die("usage: workstation-monitors OUTPUT");

// Monitors that arrive together get their menus one after the other
while (!tryLock("workstation-monitors")) await Bun.sleep(200);

// Answered already while this one waited, e.g. for a monitor that reconnected
const monitor = (await hyprctl<{ name: string; description: string }[]>("monitors", "all")).find(({ name }) => name === output);
if (!monitor) process.exit(0);
const key = monitor.description || monitor.name;
const known = readText(`${stateDir}/workstation/monitors`).split("\n").map((line) => line.slice(line.indexOf(" ") + 1));
if (known.includes(key)) process.exit(0);

const choice = choices[await menu(Object.keys(choices), { prompt: `${output}: ` }) ?? ""];
if (choice) await $`hyprctl eval ${`require('monitors').configure('${output}', { choice = '${choice}' })`}`.quiet();
