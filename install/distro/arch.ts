import { existsSync } from "node:fs";
import { $ } from "bun";
import { ageOf } from "../../src/lib/files.ts";
import { run, succeeds } from "../../src/lib/shell.ts";
import { writeSystemFile } from "../lib/files.ts";

const pacmanConf = "/etc/pacman.conf";
const syncDir = "/var/lib/pacman/sync";

export async function setupRepos(): Promise<void> {
  let conf = await Bun.file(pacmanConf).text();
  // Steam and the lib32 libraries
  if (!/^\[multilib\]/m.test(conf)) {
    conf = conf.replace(/^#\[multilib\]\n[\s\S]*?^#Include/m, (section) => section.replace(/^#/gm, ""));
  }
  if (!/^\[chaotic-aur\]/m.test(conf)) {
    await run`sudo pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com`;
    await run`sudo pacman-key --lsign-key 3056513887B78AEB`;
    await run`sudo pacman -U --needed --noconfirm https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-mirrorlist.pkg.tar.zst`;
    conf += "[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist\n";
  }
  await writeSystemFile(pacmanConf, conf);

  if (await packageListsOutdated()) {
    // Before the upgrade, in its own transaction (pacman only runs hooks it had at the start): keeps the
    // running kernel's modules after a kernel upgrade, else ufw, USB drives etc. break until the next reboot
    await run`sudo pacman -Sy --needed --noconfirm kernel-modules-hook`;
    await run`sudo pacman -Su --noconfirm`;
  }
  if (!Bun.which("paru")) await run`sudo pacman -S --needed --noconfirm paru`;
}

/** Refreshing the lists always comes with an upgrade: Arch doesn't support new packages on top of older libraries */
async function packageListsOutdated(): Promise<boolean> {
  const repos = (await $`pacman-conf --repo-list`.text()).trim().split("\n");
  if (repos.some((repo) => !existsSync(`${syncDir}/${repo}.db`))) return true;
  // Refreshed without a finished upgrade
  if (await succeeds($`pacman -Qu`)) return true;
  // The directory: the .db files carry the mirror's timestamps
  return ageOf(syncDir) >= 7 * 24 * 60 * 60 * 1000;
}

export async function installPackages(packages: string[]): Promise<void> {
  // --useask only covers AUR packages, --ask 4 also lets a repo package replace a conflicting one
  await run`paru -S --needed --noconfirm --useask --ask 4 --skipreview ${packages}`;
}

export async function removePackages(packages: string[]): Promise<void> {
  // Exits 1 when one of them isn't installed
  const names = (await $`pacman -Qq ${packages}`.quiet().nothrow()).stdout.toString().split("\n");
  const installed = packages.filter((name) => names.includes(name));
  if (installed.length > 0) await run`sudo pacman -Rns --noconfirm ${installed}`;
}
