import { readdirSync, rmSync } from "node:fs";
import { home } from "../../src/lib/paths.ts";

// zsh is the login shell, the skeleton bash files only clutter $HOME
export default function bash(): void {
  for (const name of readdirSync(home)) {
    if (name.startsWith(".bash")) rmSync(`${home}/${name}`);
  }
}
