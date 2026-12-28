#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+C: save the gsr-ui replay, upload it to the CDN, copy its URL
import { mkdirSync, statSync } from "node:fs";
import { basename } from "node:path";
import { $ } from "bun";
import { copy } from "../lib/clipboard.ts";
import { readText } from "../lib/files.ts";
import { configDir, home } from "../lib/paths.ts";
import { succeeds } from "../lib/shell.ts";

function clipsDir(): string {
  try {
    return JSON.parse(readText(`${configDir}/gpu-screen-recorder/config_ui`)).replay.save_directory || `${home}/Videos`;
  } catch {
    return `${home}/Videos`;
  }
}

/**
 * gsr-ui writes the clip in the root and only moves it into a per-window subfolder once it's complete, so clips in
 * subfolders are always finished. Names only have second precision and a save in the same second overwrites the
 * previous one, so new clips are recognised by mtime instead of by path.
 */
function newestSince(dir: string, since: number): string | undefined {
  return [...new Bun.Glob("*/**/*.mp4").scanSync({ cwd: dir, absolute: true })]
    .map((path) => ({ path, changed: statSync(path).mtimeMs }))
    .filter(({ changed }) => changed > since)
    .sort((a, b) => b.changed - a.changed)[0]?.path;
}

async function saveReplay(): Promise<string> {
  const dir = clipsDir();
  mkdirSync(dir, { recursive: true });
  const start = Date.now();
  await $`gsr-ui-cli replay-save`;
  for (let attempt = 0; attempt < 60; attempt++) {
    await Bun.sleep(500);
    const clip = newestSince(dir, start);
    if (clip) return clip;
  }
  throw new Error(`No new clip in ${dir} after 30 seconds`);
}

/** Upload key from install/optional/gaming.arch.ts; without it mcli uses this machine's own homecdn alias */
function uploadEnvironment(): Record<string, string> {
  const key = new Map([...readText(`${configDir}/clips-upload/env`).matchAll(/^(?:export )?(\w+)=(["']?)(.*)\2$/gm)]
    .map(([, name, , value]) => [name!, value!]));
  if (key.size === 0) return {};
  return { MC_HOST_homecdn: `https://${key.get("CLIPS_ACCESS_KEY")}:${key.get("CLIPS_SECRET_KEY")}@cdn.rutgerpronk.com` };
}

async function upload(clip: string): Promise<string> {
  const name = basename(clip).replaceAll(" ", "_").replace(/[^A-Za-z0-9._-]/g, "");
  const env = { ...process.env, ...uploadEnvironment() };
  // 5s plus 1s per 10 MB, a 120 MB clip normally uploads in ~2s
  const seconds = 5 + Math.floor(statSync(clip).size / 10_000_000);
  for (let attempt = 0; attempt < 3; attempt++) {
    if (await succeeds($`timeout ${seconds} mcli cp --quiet ${clip} homecdn/clips/${name}`.env(env))) {
      return `https://cdn.rutgerpronk.com/clips/${name}`;
    }
  }
  throw new Error(`Uploading ${clip} failed`);
}

try {
  const url = await upload(await saveReplay());
  await copy(url);
  await $`notify-send ${"Clip geüpload"} ${"URL gekopieerd naar klembord"}`;
} catch (error) {
  console.error(error);
  await $`notify-send -u critical ${"Clip delen mislukt"}`;
  process.exit(1);
}
