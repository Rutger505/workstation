import { readdirSync } from "node:fs";
import { stateDir, repo } from "../../src/lib/paths.ts";

/** What install.sh last applied on this machine */
export const installedManifest = `${stateDir}/workstation/installed`;

/** Checksums (sha256sum format) of everything install.sh applies, to spot a pending run */
export async function manifest(): Promise<string> {
  const files = ["install", "system"].flatMap((dir) =>
    readdirSync(`${repo}/${dir}`, { recursive: true, withFileTypes: true })
      .filter((entry) => entry.isFile())
      .map((entry) => `${entry.parentPath}/${entry.name}`.slice(repo.length + 1)));
  const lines = await Promise.all(["install.sh", ...files].sort().map(async (file) => {
    const hash = new Bun.CryptoHasher("sha256").update(await Bun.file(`${repo}/${file}`).bytes()).digest("hex");
    return `${hash}  ${file}\n`;
  }));
  return lines.join("");
}
