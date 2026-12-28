#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// resurrect only saves a pane's command line, which doesn't say which conversation claude has open
import { renameSync } from "node:fs";
import { $, Glob } from "bun";

const claudeDir = `${process.env.HOME}/.claude`;

async function claudeCommand(pane: string): Promise<string | null> {
  const panePid = (await $`tmux display-message -p -t ${pane} ${"#{pane_pid}"}`.quiet().nothrow()).stdout.toString().trim();
  if (panePid === "") return null;
  const children = (await $`pgrep -P ${panePid}`.quiet().nothrow()).stdout.toString().split("\n").filter(Boolean);
  for (const pid of children) {
    const session = Bun.file(`${claudeDir}/sessions/${pid}.json`);
    if (!(await session.exists())) continue;
    const { sessionId } = await session.json();
    // A session without messages has no transcript yet, and resuming it would exit with an error
    const [transcript] = new Glob(`*/${sessionId}.jsonl`).scanSync(`${claudeDir}/projects`);
    return transcript ? `claude --resume ${sessionId}` : "claude";
  }
  return null;
}

async function withClaudeSession(line: string): Promise<string> {
  const fields = line.split("\t");
  const [type, session, window, , , pane] = fields;
  const command = type === "pane" && await claudeCommand(`${session}:${window}.${pane}`);
  return command ? [...fields.slice(0, -1), `:${command}`].join("\t") : line;
}

const saveFile = process.argv[2]!;
const lines = (await Bun.file(saveFile).text()).split("\n");
await Bun.write(`${saveFile}.tmp`, (await Promise.all(lines.map(withClaudeSession))).join("\n"));
renameSync(`${saveFile}.tmp`, saveFile);
