import { readText } from "../../src/lib/files.ts";
import { appendSystemFile } from "./files.ts";

export async function setZdotdir(zshenv: string): Promise<void> {
  if (!/^export ZDOTDIR=/m.test(readText(zshenv))) {
    await appendSystemFile(zshenv, 'export ZDOTDIR="$HOME/.config/zsh"\n');
  }
}
