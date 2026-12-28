#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Checks the working tree in a few seconds: types, shell, Lua, display layout, QML. Also the pre-merge-commit hook
// of main (every run installs it): a failure stops the merge before update-self puts it on the machines.
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { availableParallelism, tmpdir } from "node:os";
import { $ } from "bun";
import { repo } from "../src/lib/paths.ts";
import { die } from "../src/lib/shell.ts";

const start = performance.now();
process.chdir(repo);

const missing = ["shellcheck", "luac", "qs", "sway", "grim", "dbus-run-session"].filter((tool) => !Bun.which(tool));
if (missing.length > 0) die(`check: not installed: ${missing.join(" ")}`);

async function installHook(): Promise<void> {
  const hook = `${(await $`git rev-parse --path-format=absolute --git-common-dir`.text()).trim()}/hooks/pre-merge-commit`;
  // It used to be a symlink to test/check: don't write through it
  rmSync(hook, { force: true });
  writeFileSync(hook, '#!/bin/sh\n[ "$(git symbolic-ref --short -q HEAD)" = main ] || exit 0\nexec test/check\n', { mode: 0o755 });
}

async function trackedFiles(...patterns: string[]): Promise<string[]> {
  const files = await $`git ls-files -z --cached --others --exclude-standard -- ${patterns}`.text();
  return files.split("\0").filter((file) => file !== "" && existsSync(file));
}

async function isShellScript(file: string): Promise<boolean> {
  const stats = await Bun.file(file).stat();
  if (!stats.isFile()) return false;
  const [line = ""] = readFileSync(file, "latin1").split("\n", 1);
  return /^#!.*(bash|\/sh)|^# shellcheck shell/.test(line);
}

async function checkShell(): Promise<$.ShellOutput> {
  const files = await trackedFiles();
  const scripts = (await Promise.all(files.map(async (file) => await isShellScript(file) ? [file] : []))).flat();
  const list = Buffer.from(scripts.join("\0"));
  return $`xargs -0 -n 4 -P ${availableParallelism()} shellcheck --severity=warning --format=gcc < ${list}`.quiet();
}

async function checkTypes(): Promise<$.ShellOutput> {
  if (!existsSync("node_modules")) await $`bun install --frozen-lockfile`.quiet();
  return $`node_modules/.bin/tsc`.quiet();
}

const logs = mkdtempSync(`${tmpdir()}/workstation-check.`);
const checks: Record<string, () => Promise<$.ShellOutput>> = {
  types: checkTypes,
  tests: async () => $`bun test`.quiet(),
  shell: checkShell,
  lua: async () => {
    await $`lua test/globals.lua ${await trackedFiles("*.lua")}`.quiet();
    return $`lua test/hypr.lua`.quiet();
  },
  qml: async () => $`test/panel ${logs}/shell.png launcher toggle`.quiet(),
  lock: async () => $`test/panel ${logs}/lock.png`.env({ ...process.env, CONFIG: "lock" }).quiet(),
};

await installHook();
const failed: string[] = [];
await Promise.all(Object.entries(checks).map(async ([name, check]) => {
  try {
    await check();
  } catch (error) {
    failed.push(name);
    const { stdout = "", stderr = "" } = error as $.ShellError;
    console.log(`== ${name}\n${stdout}${stderr}` + (error instanceof $.ShellError ? "" : String(error)));
  }
}));
rmSync(logs, { recursive: true });
if (failed.length > 0) die(`check: FAILED: ${failed.join(" ")}`);
console.log(`check: ok (${((performance.now() - start) / 1000).toFixed(1)}s)`);
