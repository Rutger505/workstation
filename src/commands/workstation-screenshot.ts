#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+S, Print: region into satty; Enter saves to ~/Pictures/Screenshots, copies and closes
import { mkdirSync } from "node:fs";
import { $ } from "bun";
import { home } from "../lib/paths.ts";
import { output } from "../lib/shell.ts";

const dir = `${home}/Pictures/Screenshots`;
mkdirSync(dir, { recursive: true });
const region = await output($`slurp`);
if (region !== "") {
  const image = await $`grim -g ${region} -`.quiet();
  // Not $: satty's wl-copy keeps the output open long after satty closed
  await Bun.spawn([
    "satty", "--filename", "-",
    "--output-filename", `${dir}/%Y-%m-%d_%H-%M-%S.png`,
    "--copy-command", "wl-copy",
    "--actions-on-enter", "save-to-clipboard,save-to-file,exit",
  ], { stdin: image.stdout, stdout: "inherit", stderr: "inherit" }).exited;
}
