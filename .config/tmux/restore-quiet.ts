#!/usr/bin/env -S bun --no-env-file --config=/dev/null
import { existsSync, rmSync } from "node:fs";
import { $ } from "bun";

const tmuxData = `${process.env.HOME}/.local/share/tmux`;
const closedLastPane = `${tmuxData}/resurrect/closed-last-pane`;

if (existsSync(closedLastPane)) {
  rmSync(closedLastPane);
  process.exit(0);
}

await $`${tmuxData}/plugins/tmux-resurrect/scripts/restore.sh`.nothrow();

// resurrect leaves "Tmux restore complete!" on the status line for 5s after every auto-restore,
// and the spinner can print its end message just after restore.sh returns
for (let attempt = 0; attempt < 7; attempt++) {
  await Bun.sleep(50);
  await $`tmux display-message -d 1 ""`.nothrow();
}
