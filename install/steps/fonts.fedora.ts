import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { $ } from "bun";
import { readText } from "../../src/lib/files.ts";
import { writeSystemFile } from "../lib/files.ts";

const version = "v3.5.1";
const sha256 = "04d5e8f903693f9dd13e16f867e994834e681eb3c72c0d337a770dcda09010cf";
const fonts = "/usr/local/share/fonts/JetBrainsMonoNLNerdFont";

// Fedora packages no Nerd Fonts: only the NL files from the release (40 MB instead of all variants)
export default async function nerdFont(): Promise<void> {
  if (readText(`${fonts}/version`) === version) return;

  const dir = mkdtempSync(`${tmpdir()}/workstation-font.`);
  try {
    const archive = `${dir}/font.tar.xz`;
    await $`curl -fsSL -o ${archive} https://github.com/ryanoasis/nerd-fonts/releases/download/${version}/JetBrainsMono.tar.xz`;
    const hash = new Bun.CryptoHasher("sha256").update(await Bun.file(archive).bytes()).digest("hex");
    if (hash !== sha256) throw new Error(`JetBrainsMono.tar.xz: checksum ${hash}, expected ${sha256}`);
    await $`tar -xJf ${archive} -C ${dir} --wildcards ${"JetBrainsMonoNLNerdFont-*.ttf"}`;
    const files = [...new Bun.Glob("*.ttf").scanSync({ cwd: dir, absolute: true })];
    await $`sudo rm -rf ${fonts}`;
    await $`sudo install -Dm644 -t ${fonts} ${files}`;
    await writeSystemFile(`${fonts}/version`, `${version}\n`);
    await $`sudo fc-cache ${fonts}`;
  } finally {
    rmSync(dir, { recursive: true });
  }
}
