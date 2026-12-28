import { mkdtempSync, rmSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { $ } from "bun";
import { runtimeDir } from "./paths.ts";
import { die, succeeds } from "./shell.ts";

interface MenuOptions {
  prompt?: string;
  /** A list to read, nothing to select */
  info?: boolean;
  /** Show tab-separated fields N and later, still return the whole line (cliphist ids) */
  withNth?: number;
  /** The first word of every line is an icon, shown large */
  icons?: boolean;
}

/** dmenu on the shell's menu (menu/Menu.qml): the chosen line, null on cancel */
export async function menu(items: string | string[], options: MenuOptions = {}): Promise<string | null> {
  const { prompt = "> ", info = false, withNth = 1, icons = false } = options;
  const dir = mkdtempSync(`${runtimeDir}/workstation-menu.`);
  const cleanUp = () => rmSync(dir, { recursive: true, force: true });
  const interrupted = () => {
    cleanUp();
    process.exit(1);
  };
  for (const signal of ["SIGINT", "SIGTERM", "SIGHUP"] as const) process.once(signal, interrupted);
  try {
    await Bun.write(`${dir}/items`, Array.isArray(items) ? `${items.join("\n")}\n` : items);
    await $`mkfifo ${dir}/result`;
    const opened = await succeeds(
      $`qs ipc call menu open ${dir}/items ${dir}/result ${prompt} ${String(info)} ${String(withNth)} ${String(icons)}`);
    if (!opened) {
      cleanUp();
      die("workstation-menu: the shell (quickshell.service) isn't running", 2);
    }
    return (await readFile(`${dir}/result`, "utf8")).split("\n")[0] || null;
  } finally {
    cleanUp();
  }
}
