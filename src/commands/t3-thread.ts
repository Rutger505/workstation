#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Read and drive T3 Code threads on the rocky VM from this machine, through T3's own CLI over SSH.
import { die } from "../lib/shell.ts";

const host = process.env.T3_THREAD_HOST || "homelab-rocky";

const usage = (): never => die(`usage: t3-thread find <words>
       t3-thread list <project>
       t3-thread show [--messages N] <thread id>
       t3-thread send [--wait] <thread id> <file|->
       t3-thread start [--title T] [--worktree <base branch>] [--wait] <project> <file|->
project: repo name (~/Source/<name> on the VM), scratch (T3's "No project"), agents (~/.agents) or a VM path`, 2);

/** Relative to the VM's $HOME (ssh's cwd), so nothing here expands ~ locally */
function projectPath(project: string): string {
  if (project === "scratch") return ".t3/scratch";
  if (project === "agents") return ".agents";
  return /^(\/|\.\/|~\/)/.test(project) ? project.replace(/^~\//, "") : `Source/${project}`;
}

const quote = (argument: string): string => `'${argument.replaceAll("'", `'\\''`)}'`;

async function ssh(command: string[], what: string, input?: Uint8Array): Promise<void> {
  const exitCode = await Bun.spawn(["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", host, command.map(quote).join(" ")], {
    stdin: input ?? "inherit",
    stdout: "inherit",
    stderr: "inherit",
  }).exited;
  if (exitCode !== 0) die(`t3-thread: ssh ${host}: ${what} failed (exit ${exitCode})`);
}

const thread = (action: string, args: string[], input?: Uint8Array): Promise<void> =>
  ssh(["t3", "thread", action, ...args], `t3 ${action}`, input);

async function readMessage(path: string): Promise<Uint8Array> {
  if (path === "-") return await Bun.stdin.bytes();
  try {
    return await Bun.file(path).bytes();
  } catch {
    return die(`t3-thread: can't read ${path}`);
  }
}

// T3 has no cross-project listing: list every project-like dir on the VM in parallel, match titles on all words
const findScript = String.raw`set -euo pipefail
term=$1
printf '%s\0' "$HOME"/Source/*/ "$HOME/.t3/scratch" "$HOME/.agents" |
  xargs -0 -P6 -I{} sh -c 't3 thread list --project "$1" --json 2>/dev/null || true' _ {} |
  jq -rs --arg term "$term" '
    add // [] | unique_by(.threadId)
    | map(select((.title // "" | ascii_downcase) as $t
        | all($term | ascii_downcase | splits("\\s+") | select(. != ""); . as $w | $t | contains($w))))
    | sort_by(.updatedAt // .createdAt) | reverse | .[]
    | "\(.threadId)\t\(.status)\t\(.title)\t\(.link)"'`;

const [command, ...args] = process.argv.slice(2);
switch (command) {
  case "find":
    if (args.length === 0) usage();
    await ssh(["bash", "-c", findScript, "find", args.join(" ")], "find");
    break;
  case "list":
    if (args.length !== 1) usage();
    await thread("list", ["--project", projectPath(args[0]!)]);
    break;
  case "show":
    if (args.length === 0) usage();
    await thread("show", args);
    break;
  case "send":
  case "start": {
    const flags: string[] = [];
    while (args[0]?.startsWith("--")) {
      const flag = args.shift()!;
      if (flag === "--wait") flags.push(flag);
      else if (command === "start" && ["--title", "--worktree"].includes(flag) && args.length > 0) flags.push(flag, args.shift()!);
      else usage();
    }
    if (args.length !== 2) usage();
    const target = command === "start" ? projectPath(args[0]!) : args[0]!;
    await thread(command, [...flags, target, "-"], await readMessage(args[1]!));
    break;
  }
  default:
    usage();
}
