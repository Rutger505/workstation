#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Screenshot of the working tree's Quickshell UI without the VM: headless sway on this machine, software rendering.
//   test/panel OUT.png [IPC-TARGET FUNCTION [ARGS...]]     e.g. test/panel /tmp/a.png audio toggle
// KEYS="Down Return" types keys (wtype names) before the shot. SIZE=1280x800. CONFIG=lock: the lock screen. Prints QML errors and then exits 1.
// Not Hyprland: no workspaces, focused monitor or binds, and services missing on this machine (PipeWire, iwd, BlueZ) stay empty; use test/vm for those.
import { copyFileSync, existsSync, mkdtempSync, openSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { resolve } from "node:path";
import { $ } from "bun";
import { repo } from "../src/lib/paths.ts";
import { readText } from "../src/lib/files.ts";
import { die, succeeds } from "../src/lib/shell.ts";

const args = process.argv.slice(2);

// Own session bus: the notification server would register on this machine's real one
if (!process.env.PANEL_BUS) {
  const bus = Bun.spawn(["dbus-run-session", `--config-file=${import.meta.dir}/panel-bus.conf`, "--", import.meta.path, ...args],
    { env: { ...process.env, PANEL_BUS: "1" }, stdio: ["inherit", "inherit", "inherit"] });
  process.exit(await bus.exited);
}

const [target, ...ipc] = args;
if (!target) die("usage: test/panel OUT.png [IPC-TARGET FUNCTION [ARGS...]]");
const image = resolve(target);
const config = `${repo}/.config/quickshell/${process.env.CONFIG ?? ""}`;
const dir = mkdtempSync(`${tmpdir()}/workstation-panel.`);
const children: Bun.Subprocess[] = [];

const env: Record<string, string | undefined> = {
  ...process.env,
  XDG_RUNTIME_DIR: dir,
  WLR_BACKENDS: "headless",
  WLR_RENDERER: "pixman",
  WLR_LIBINPUT_NO_DEVICES: "1",
  QT_QUICK_BACKEND: "software",
  QT_QPA_PLATFORM: "wayland",
  LC_ALL: "C.UTF-8",
  PATH: `${repo}/bin:${process.env.PATH}`,
  WAYLAND_DISPLAY: undefined,
  DISPLAY: undefined,
  HYPRLAND_INSTANCE_SIGNATURE: undefined,
};
$.env(env);

function start(name: string, command: string[]): void {
  const log = openSync(`${dir}/${name}.log`, "w");
  children.push(Bun.spawn(command, { env, stdio: ["ignore", log, log] }));
}

async function waitFor(name: string, seconds: number, ready: () => boolean | Promise<boolean>): Promise<void> {
  const deadline = Date.now() + seconds * 1000;
  while (!(await ready())) {
    if (Date.now() >= deadline) throw new Error(`${name} didn't start:\n${readText(`${dir}/${name}.log`)}`);
    await Bun.sleep(100);
  }
}

function qmlErrors(): string[] {
  const lines = readText(`${dir}/qs.log`).split("\n")
    .filter((line) => !/Launching config|pipewire/.test(line) && /ERROR|TypeError|ReferenceError|\.qml/.test(line));
  return [...new Set(lines)].sort().slice(0, 20);
}

async function takeShot(): Promise<string[]> {
  // The packaged sway has cap_sys_nice, which makes it drop the environment it needs; a copy has none
  copyFileSync(Bun.which("sway")!, `${dir}/sway`);
  await Bun.write(`${dir}/config`, `output HEADLESS-1 resolution ${process.env.SIZE || "1280x800"}\nxwayland disable\n`);
  start("sway", [`${dir}/sway`, "-c", `${dir}/config`]);
  await waitFor("sway", 10, () => existsSync(`${dir}/wayland-1`));

  env.WAYLAND_DISPLAY = "wayland-1";
  $.env(env);
  start("qs", ["qs", "-p", config]);
  await waitFor("qs", 15, () => succeeds($`qs -p ${config} ipc show`));
  if (ipc.length > 0) await $`qs -p ${config} ipc call ${ipc}`;
  await Bun.sleep(1000);

  // One wtype call: each creates a new keyboard, whose first events get lost without a pause
  const keys = (process.env.KEYS ?? "").split(" ").filter(Boolean);
  if (keys.length > 0) {
    await $`wtype -s 300 ${keys.flatMap((key) => ["-k", key, "-s", "100"])}`;
    await Bun.sleep(300);
  }
  await $`grim ${image}`;
  console.log(image);
  return qmlErrors();
}

let failure = "";
try {
  failure = (await takeShot()).join("\n");
} catch (error) {
  failure = (error as Error).message;
} finally {
  for (const child of children.reverse()) child.kill();
  await Promise.all(children.map((child) => child.exited));
  rmSync(dir, { recursive: true, force: true });
}
if (failure !== "") die(failure);
process.exit(0);
