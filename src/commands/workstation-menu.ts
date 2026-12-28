#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// workstation-menu [--prompt TEXT] [--info] [--with-nth N] [--icons]: dmenu on the shell's menu.
// Lines from stdin, prints the chosen line, exits 1 on cancel. Options: src/lib/menu.ts
import { parseArgs } from "node:util";
import { menu } from "../lib/menu.ts";
import { die } from "../lib/shell.ts";

function options() {
  try {
    return parseArgs({
      options: {
        prompt: { type: "string" },
        info: { type: "boolean" },
        "with-nth": { type: "string" },
        icons: { type: "boolean" },
      },
    }).values;
  } catch (error) {
    return die(`workstation-menu: ${(error as Error).message}`, 2);
  }
}

const { prompt, info, icons, "with-nth": withNth = "1" } = options();
const choice = await menu(await Bun.stdin.text(), { prompt, info, icons, withNth: Number(withNth) });
if (choice === null) process.exit(1);
console.log(choice);
