#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+C: photo without preview, shutter sound or flash; the first frames are dropped so auto-exposure settles
import { mkdirSync, readdirSync } from "node:fs";
import { $ } from "bun";
import { copy } from "../lib/clipboard.ts";
import { readText, timestamp } from "../lib/files.ts";
import { home } from "../lib/paths.ts";
import { launchApp } from "../lib/shell.ts";

const devices = "/sys/class/video4linux";

function findCamera(): string | undefined {
  try {
    // Index 0 is a camera's capture node, the others are metadata
    return readdirSync(devices).sort().find((node) => node.startsWith("video") && readText(`${devices}/${node}/index`) === "0");
  } catch {
    return undefined;
  }
}

const node = findCamera();
if (!node) {
  await $`notify-send Webcam ${"No camera"}`;
  process.exit(0);
}
const camera = `/dev/${node}`;

// v4l2 defaults to the camera's current mode, often 640x480: ask for its largest MJPEG size (listing exits non-zero)
const formats = (await $`ffmpeg -hide_banner -f v4l2 -list_formats compressed -i ${camera}`.quiet().nothrow()).stderr.toString();
const [largest] = [...(formats.match(/mjpeg *: *Motion-JPEG *: *(.*)/)?.[1] ?? "").matchAll(/(\d+)x(\d+)/g)]
  .map(([size, width, height]) => ({ size, width: Number(width), height: Number(height) }))
  .sort((a, b) => b.width - a.width || b.height - a.height);
const input = largest ? ["-input_format", "mjpeg", "-video_size", largest.size] : [];

const dir = `${home}/Pictures/Webcam`;
mkdirSync(dir, { recursive: true });
const file = `${dir}/${timestamp()}.jpg`;
await $`ffmpeg -hide_banner -loglevel error -f v4l2 ${input} -i ${camera} -vf ${"select=gte(n\\,10)"} -frames:v 1 -q:v 2 ${file}`;
await copy(await Bun.file(file).bytes(), "--type", "image/jpeg");
launchApp("imv", file);
