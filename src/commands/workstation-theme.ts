#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Renders theme/templates/* with the palette in theme/colors ({{name}} → hex without #) into
// ~/.config/workstation/theme, which the app configs include, links theme/wallpaper.jpg there,
// then reloads what's running.
import { mkdirSync, readdirSync, renameSync, rmSync, symlinkSync } from "node:fs";
import { $ } from "bun";
import { home, repo } from "../lib/paths.ts";
import { die, succeeds } from "../lib/shell.ts";

const theme = `${repo}/theme`;
const out = `${home}/.config/workstation/theme`;
const btopThemes = `${home}/.config/btop/themes`;

function parsePalette(text: string): Map<string, string> {
  const colors = text.split("\n").filter((line) => line !== "" && !line.startsWith("#"))
    .map((line) => ({ line, match: line.match(/^([a-z]+)=#?([0-9a-fA-F]{6})$/) }));
  const invalid = colors.filter(({ match }) => !match).map(({ line }) => line);
  if (invalid.length > 0) die(`${invalid.join("\n")}\nworkstation-theme: invalid lines in ${theme}/colors, expected name=#rrggbb`);
  return new Map(colors.map(({ match }) => [match![1]!, match![2]!]));
}

const palette = parsePalette(await Bun.file(`${theme}/colors`).text());
mkdirSync(out, { recursive: true });
mkdirSync(btopThemes, { recursive: true });

for (const name of readdirSync(`${theme}/templates`)) {
  const template = `${theme}/templates/${name}`;
  const target = name === "btop.theme" ? `${btopThemes}/workstation.theme` : `${out}/${name}`;
  const rendered = (await Bun.file(template).text()).replace(/\{\{([^}]*)\}\}/g, (placeholder, color: string) =>
    palette.get(color) ?? die(`${placeholder}\nworkstation-theme: ${template} uses colors missing from ${theme}/colors`));
  await Bun.write(`${target}.tmp`, rendered);
  renameSync(`${target}.tmp`, target);
}
rmSync(`${out}/wallpaper`, { force: true });
symlinkSync(`${theme}/wallpaper.jpg`, `${out}/wallpaper`);

if (await succeeds($`pgrep -x Hyprland`)) await $`hyprctl -i 0 reload`.quiet();
await $`pkill -USR2 -x ghostty`.nothrow();
await $`systemctl --user try-restart wallpaper.service`;
if (await succeeds($`tmux has-session`)) await $`tmux source-file ${home}/.config/tmux/tmux.conf`;
