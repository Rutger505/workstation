#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+E: emoji from Unicode's list into the clipboard
import { $ } from "bun";
import { menu } from "../lib/menu.ts";

const list = await Bun.file("/usr/share/unicode/emoji/emoji-test.txt").text();
const emoji = [...list.matchAll(/^[^#\n]*; fully-qualified *# (\S*) E[0-9.]* (.*)$/gm)].map(([, icon, name]) => `${icon} ${name}`);
const choice = await menu(emoji, { icons: true });
if (choice !== null) await $`wl-copy --trim-newline ${choice.split(" ")[0]!}`;
