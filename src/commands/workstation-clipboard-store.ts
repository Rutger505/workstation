#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// stdin → cliphist history (cliphist.service). cliphist silently drops anything over 5 MB, like most phone photos:
// those are stored as JPEG, scaled down if that's still too big. The clipboard itself keeps the original.
import { mkdtempSync, rmSync } from "node:fs";
import { $ } from "bun";
import { runtimeDir } from "../lib/paths.ts";

const limit = 5_000_000;

async function shrink(image: Uint8Array): Promise<Uint8Array> {
  const dir = mkdtempSync(`${runtimeDir}/workstation-clipboard.`);
  try {
    await Bun.write(`${dir}/clip`, image);
    if (!(await $`file -b --mime-type ${dir}/clip`.text()).startsWith("image/")) return image;
    for (const size of [8192, 2560]) {
      const scale = `scale=w='min(${size},iw)':h='min(${size},ih)':force_original_aspect_ratio=decrease`;
      await $`ffmpeg -nostdin -loglevel error -y -i ${dir}/clip -frames:v 1 -q:v 3 -vf ${scale} ${dir}/clip.jpg`;
      if (Bun.file(`${dir}/clip.jpg`).size <= limit) break;
    }
    return await Bun.file(`${dir}/clip.jpg`).bytes();
  } finally {
    rmSync(dir, { recursive: true });
  }
}

const clip = await Bun.stdin.bytes();
const store = Bun.spawn(["cliphist", "store"], {
  stdin: clip.length > limit ? await shrink(clip) : clip,
  stdout: "inherit",
  stderr: "inherit",
});
process.exit(await store.exited);
