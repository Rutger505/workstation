#!/usr/bin/env -S bun --no-env-file --config=/dev/null
import { lstatSync, mkdirSync, rmSync } from "node:fs";
import { readText } from "../lib/files.ts";
import { configDir, home, repo } from "../lib/paths.ts";

// Stow links a whole directory when it doesn't exist yet, but some programs ignore symlinked
// directories, like systemd with drop-in directories, and some write their state next to their config
// (onedrive, the GTK file chooser's bookmarks). These get created as real directories.
const realDirs = [
  ".config/autostart",
  ".config/gtk-3.0",
  ".config/onedrive",
  ".config/sunshine",
  String.raw`.config/systemd/user/app-epic\x2dgames\x2dlauncher@autostart.service.d`,
  ".config/systemd/user/app-steam@autostart.service.d",
  ".config/systemd/user/hypridle.service.d",
  ".config/systemd/user/onedrive.service.d",
  ".mozilla/managed-storage",
];

for (const dir of realDirs.map((path) => `${home}/${path}`)) {
  if (lstatSync(dir, { throwIfNoEntry: false })?.isSymbolicLink()) rmSync(dir);
  mkdirSync(dir, { recursive: true });
}

// Per-machine exclusions, one regex per line matched against the path in the repo (`^\.claude/CLAUDE\.md`),
// for files a machine owns itself: stow aborts on a foreign link there, and --adopt pulls a real file into the repo.
const ignored = readText(`${configDir}/workstation/stow-ignore`).split("\n").filter((line) => line !== "" && !line.startsWith("#"));

const stow = Bun.spawnSync(
  ["stow", "--restow", `--target=${home}`, ...ignored.map((regex) => `--ignore=${regex}`), ...process.argv.slice(2), "."],
  { cwd: repo, stdio: ["inherit", "inherit", "inherit"] });
process.exit(stow.exitCode);
