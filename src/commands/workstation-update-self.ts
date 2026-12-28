#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// On pushes (workstation-update-listen), local commits (.path) and every 15 minutes (.timer): push local commits, fast-forward to upstream, apply.
// Packages and install scripts only change on the next install.sh run.
// Failures notify every quarter for as long as they last, a pending install.sh run every hour.
import { mkdirSync, rmSync, statSync } from "node:fs";
import { $ } from "bun";
import { installedManifest, manifest } from "../../install/lib/manifest.ts";
import { readText } from "../lib/files.ts";
import { home, repo } from "../lib/paths.ts";
import { output, succeeds } from "../lib/shell.ts";

type Notice = "sync" | "install";

const state = `${home}/.local/state/workstation`;
// Last commit applied completely: also covers commits this script didn't merge itself (pull, merge by hand) and retries a failed run
const applied = `${state}/applied`;
const spellFile = ".config/nvim/spell/en.utf-8.add";
const quarter = 15 * 60_000;

process.chdir(repo);
mkdirSync(state, { recursive: true });

const marker = (notice: Notice): string => `${state}/notified-${notice}`;
const settle = (notice: Notice): void => rmSync(marker(notice), { force: true });
const escapeMarkup = (text: string): string => text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");

/** At most once per clock period, so a push between two timer runs neither repeats the notification nor delays the next one */
async function remind(notice: Notice, period: number, title: string, body: string): Promise<void> {
  const last = statSync(marker(notice), { throwIfNoEntry: false });
  const samePeriod = last && Math.floor(last.mtimeMs / period) === Math.floor(Date.now() / period);
  if (samePeriod && readText(marker(notice)) === title) return;
  // Headless, or Quickshell isn't up yet: try again next run
  if (!(await succeeds($`busctl --user status org.freedesktop.Notifications`))) {
    console.log(`No notification daemon, not shown: ${title}`);
    return;
  }
  if (await succeeds($`notify-send -a workstation -t 30000 -- ${title} ${escapeMarkup(body)}`)) {
    await Bun.write(marker(notice), title);
  } else {
    console.log(`Notification failed: ${title}`);
  }
}

async function fail(reason: string, details: string): Promise<never> {
  console.log(`${reason}: ${details}`);
  await remind("sync", quarter, `Workstation sync: ${reason}`, details);
  process.exit(1);
}

async function attempt(command: $.ShellPromise): Promise<{ ok: boolean; log: string }> {
  const { exitCode, stdout, stderr } = await command.quiet().nothrow();
  const log = `${stdout}${stderr}`.trim();
  if (log !== "") console.log(log);
  return { ok: exitCode === 0, log };
}

async function must(reason: string, command: $.ShellPromise): Promise<void> {
  const { ok, log } = await attempt(command);
  if (!ok) await fail(reason, log.split("\n").filter(Boolean).slice(0, 3).join("\n"));
}

/** Plain HTTP: a captive portal answers these itself */
async function online(): Promise<boolean> {
  const get = (url: string) => fetch(url, { signal: AbortSignal.timeout(5000), redirect: "manual" });
  try {
    const answer = await (await get("http://ping.archlinux.org/nm-check.txt")).text();
    if (answer.startsWith("NetworkManager is online")) return true;
  } catch {}
  try {
    return (await get("http://connectivitycheck.gstatic.com/generate_204")).status === 204;
  } catch {
    return false;
  }
}

/**
 * networkd also calls a captive portal or a dead uplink online; nothing to do about those, so no failure.
 * Retried once: right after a resume the first try can fail on a network that works a moment later.
 */
async function mustRemote(reason: string, command: () => $.ShellPromise): Promise<void> {
  if ((await attempt(command())).ok) return;
  if (!(await online())) {
    console.log("No internet, skipped");
    process.exit(0);
  }
  await Bun.sleep(5000);
  await must(reason, command());
}

function ago(time: number): string {
  const minutes = Math.floor((Date.now() - time) / 60_000);
  if (minutes < 60) return `${minutes}m ago`;
  if (minutes < 1440) return `${Math.floor(minutes / 60)}h ago`;
  if (minutes < 2880) return `1.${Math.floor((minutes - 1440) * 10 / 1440)}d ago`;
  return `${Math.floor(minutes / 1440)}d ago`;
}

async function remindInstall(): Promise<void> {
  if ((await manifest()).trim() === readText(installedManifest)) {
    settle("install");
    return;
  }
  const installed = statSync(installedManifest, { throwIfNoEntry: false });
  await remind("install", 4 * quarter, "Workstation: run install.sh",
    `Packages, install scripts or system files changed since the last run (${installed ? ago(installed.mtimeMs) : "not recorded"})`);
}

/** Fast-forwards to upstream and pushes local commits */
async function sync(): Promise<void> {
  if (!(await succeeds($`git diff --quiet HEAD -- ${spellFile}`))) {
    await must("committing the spell file failed", $`git commit --quiet -m ${"chore(nvim): update spell word list"} -- ${spellFile}`);
  }
  if (!(await succeeds($`git diff --quiet HEAD`))) {
    await fail("uncommitted changes", (await output($`git diff --name-only HEAD`)).replaceAll("\n", " "));
  }
  await mustRemote("fetch failed", () => $`timeout 120 git fetch --quiet`);

  const count = async (range: string) => Number(await $`git rev-list --count ${range}`.text());
  const [ahead, behind] = [await count("@{upstream}..@"), await count("@..@{upstream}")];
  if (ahead > 0 && behind > 0) {
    await fail("local branch diverged", `${ahead} local and ${behind} remote commits: rebase or merge by hand`);
  }
  if (ahead > 0) await mustRemote("push failed", () => $`timeout 120 git push --quiet`);
  await must("fast-forward failed", $`git merge --quiet --ff-only ${"@{upstream}"}`);
}

async function apply(commit: string): Promise<void> {
  const last = readText(applied);
  // Nothing recorded, or a commit that is gone: everything counts as changed
  const old = (last && await output($`git rev-parse --verify --quiet ${`${last}^{commit}`}`)) ||
    await output($`git hash-object -t tree /dev/null`);
  const changed = async (...paths: string[]) => !(await succeeds($`git diff --quiet ${old} ${commit} -- ${paths}`));

  await must("stow failed", $`bin/workstation-stow --adopt`);
  // The tree was clean, so this only undoes what --adopt pulled in, like apps' own default configs
  await $`git checkout -- .`.quiet();
  // Before the theme: it restarts wallpaper.service, which must run the new unit file
  await must("reloading user units failed", $`systemctl --user daemon-reload`);
  // qs reloads by itself on the merge, but that misses files stow links later and fails on a file's first inline component
  if (await changed(".config/quickshell")) {
    await must("restarting quickshell failed", $`systemctl --user try-restart quickshell.service`);
  }
  if (await changed("bin/workstation-update-listen")) {
    await must("restarting the push listener failed", $`systemctl --user try-restart workstation-update-listen.service`);
  }
  if (await changed("theme", "src/commands/workstation-theme.ts")) {
    await must("rendering the theme failed", $`bin/workstation-theme`);
  }
  await Bun.write(applied, `${commit}\n`);
}

await sync();
const commit = await output($`git rev-parse @`);
if (readText(applied) !== commit) await apply(commit);
settle("sync");
await remindInstall();
