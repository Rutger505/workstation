import { rmSync, symlinkSync } from "node:fs";
import { home } from "../../src/lib/paths.ts";
import { removePackages } from "../lib/distro.ts";

export default async function discord(): Promise<void> {
  // Replaced by discord-phoenix
  await removePackages(["discord"]);
  // The binds and autostart run discord on both distros
  const link = `${home}/.local/bin/discord`;
  rmSync(link, { force: true });
  symlinkSync("/usr/bin/discord-phoenix", link);
}
