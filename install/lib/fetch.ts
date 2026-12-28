import { accessSync, constants, mkdirSync, renameSync, rmSync, statSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { $ } from "bun";
import { todo } from "./todo.ts";

function isExecutable(path: string): boolean {
  try {
    accessSync(path, constants.X_OK);
    return true;
  } catch {
    return false;
  }
}

/** Downloads next to the target first: a failed download never leaves half a file */
export async function download(url: string, target: string, mode = 0o644): Promise<void> {
  const part = `${target}.${process.pid}`;
  mkdirSync(dirname(target), { recursive: true });
  try {
    await $`curl -fsSL --retry 3 ${url} -o ${part}`;
    await $`chmod ${mode.toString(8)} ${part}`;
    renameSync(part, target);
  } finally {
    rmSync(part, { force: true });
  }
}

/** Installs a binary from the latest GitHub release, unless the target exists: these programs update themselves */
export async function fetchRelease(repository: string, asset: string, target: string): Promise<void> {
  if (isExecutable(target)) return;
  await download(`https://github.com/${repository}/releases/latest/download/${asset}`, target, 0o755);
}

/** Copies a secret this public repo can't hold from the rocky VM (path relative to its home), unless this machine has it */
export async function fetchKey(what: string, remote: string, local: string): Promise<void> {
  if (statSync(local, { throwIfNoEntry: false })?.size) return;
  const result = await $`ssh -n -o BatchMode=yes -o ConnectTimeout=10 homelab-rocky cat ${remote}`.nothrow().quiet();
  const key = result.stdout.toString().trim();
  if (result.exitCode !== 0 || key === "") {
    process.stderr.write(result.stderr);
    todo(`${what}: off, the key couldn't be fetched from the rocky VM. At home, make 'ssh homelab-rocky' work (host key accepted, this machine's SSH key authorized), then rerun install.sh`);
    return;
  }
  mkdirSync(dirname(local), { recursive: true, mode: 0o700 });
  writeFileSync(local, `${key}\n`, { mode: 0o600 });
}
