#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+V: pick from the cliphist history and copy it again
import { $ } from "bun";
import { menu } from "../lib/menu.ts";

const choice = await menu(await $`cliphist list`.text(), { withNth: 2 });
if (choice !== null) await $`cliphist decode < ${Buffer.from(`${choice}\n`)} | wl-copy`;
