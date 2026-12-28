#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+F1: every bind with its description
import { hyprctl } from "../lib/hyprland.ts";
import { menu } from "../lib/menu.ts";

const modifiers = [[64, "SUPER"], [1, "SHIFT"], [4, "CTRL"], [8, "ALT"]] as const;
const mouse: Record<string, string> = { "mouse:272": "LMB", "mouse:273": "RMB" };

const binds = await hyprctl<{ modmask: number; key: string; description: string }[]>("binds");
const rows = binds.map(({ modmask, key, description }) => ({
  keys: [...modifiers.filter(([bit]) => modmask & bit).map(([, name]) => name), mouse[key] ?? key].join(" "),
  description,
}));
const width = Math.max(...rows.map(({ keys }) => keys.length));
await menu(rows.map(({ keys, description }) => `${keys.padEnd(width)}  ${description}`), { info: true });
