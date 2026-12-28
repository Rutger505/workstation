import { chmodSync, mkdtempSync, rmSync, statSync } from "node:fs";
import { tmpdir } from "node:os";
import { $ } from "bun";
import { repo } from "../../src/lib/paths.ts";

async function isInstalled(path: string, content: Uint8Array, mode: number): Promise<boolean> {
  try {
    const stats = statSync(path);
    if (!stats.isFile() || stats.uid !== 0 || (stats.mode & 0o7777) !== mode) return false;
    return Buffer.from(await Bun.file(path).bytes()).equals(content);
  } catch {
    return false;
  }
}

/** Writes a file as root, only when it differs: a rerun needs no sudo. Returns whether it changed. */
export async function writeSystemFile(path: string, content: string | Uint8Array, mode = 0o644): Promise<boolean> {
  const bytes = typeof content === "string" ? Buffer.from(content) : content;
  if (await isInstalled(path, bytes, mode)) return false;
  // Through a file: Bun hands subprocesses a socket as stdin, which can't be opened as /dev/stdin
  const dir = mkdtempSync(`${tmpdir()}/workstation-install.`);
  try {
    chmodSync(dir, 0o700);
    await Bun.write(`${dir}/file`, bytes);
    await $`sudo install -Dm${mode.toString(8)} ${dir}/file ${path}`;
  } finally {
    rmSync(dir, { recursive: true });
  }
  return true;
}

/** install/files/<name>, installed at path */
export async function installFile(name: string, path: string, mode = 0o644): Promise<boolean> {
  return writeSystemFile(path, await Bun.file(`${repo}/install/files/${name}`).bytes(), mode);
}

export async function appendSystemFile(path: string, text: string): Promise<void> {
  await $`sudo tee -a ${path} < ${Buffer.from(text)}`.quiet();
}
