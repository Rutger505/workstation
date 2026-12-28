#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+V: pick from the cliphist history and copy it again
import { $ } from "bun";
import { copy } from "../lib/clipboard.ts";
import { menu } from "../lib/menu.ts";

const choice = await menu(await $`cliphist list`.text(), { withNth: 2 });
if (choice !== null) await copy((await $`cliphist decode < ${Buffer.from(`${choice}\n`)}`.quiet()).stdout);
