#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Token breakdown of a Claude Code session: context resent per call and the tool results that bloat it.
// Usage: cc-tokens [session.jsonl] [top-n]   (default: latest session of the current directory)
import { readdirSync, statSync } from "node:fs";
import { home } from "../lib/paths.ts";
import { die } from "../lib/shell.ts";

interface Usage {
  input_tokens: number;
  output_tokens: number;
  cache_read_input_tokens?: number;
  cache_creation_input_tokens?: number;
}

type Block =
  | { type: "tool_use"; id: string; name: string; input: Record<string, unknown> }
  | { type: "tool_result"; tool_use_id: string; content?: unknown }
  | { type: "text" };

interface Entry {
  type: string;
  message?: { id: string; usage?: Usage; content?: string | Block[] };
}

function latestSession(): string {
  const dir = `${home}/.claude/projects/${process.cwd().replace(/[^a-zA-Z0-9]/g, "-")}`;
  try {
    const [latest] = readdirSync(dir).filter((name) => name.endsWith(".jsonl")).map((name) => `${dir}/${name}`)
      .sort((a, b) => statSync(b).mtimeMs - statSync(a).mtimeMs);
    if (latest) return latest;
  } catch {}
  return die(`cc-tokens: no sessions in ${dir}`);
}

const [given, top = "15"] = process.argv.slice(2);
const session = given || latestSession();
if (!given) console.log(session);

const entries = (await Bun.file(session).text()).split("\n").filter(Boolean).map((line) => JSON.parse(line) as Entry);
const blocks = (type: string): Block[] => entries.filter((entry) => entry.type === type)
  .flatMap((entry) => Array.isArray(entry.message?.content) ? entry.message.content : []);

// One API call can span several JSONL lines with the same usage, so calls are deduplicated by message id
const calls = [...new Map(entries.filter((entry) => entry.type === "assistant" && entry.message?.usage)
  .map((entry) => [entry.message!.id, entry.message!.usage!])).values()];
const uses = new Map(blocks("assistant").flatMap((block) => block.type === "tool_use" ? [[block.id, block] as const] : []));
const results = blocks("user").flatMap((block) => block.type === "tool_result"
  ? [{ use: uses.get(block.tool_use_id), chars: (typeof block.content === "string" ? block.content : JSON.stringify(block.content ?? null)).length }]
  : []);

const context = (usage: Usage): number =>
  usage.input_tokens + (usage.cache_read_input_tokens ?? 0) + (usage.cache_creation_input_tokens ?? 0);
const sum = (value: (usage: Usage) => number): number => calls.reduce((total, usage) => total + value(usage), 0);
const last = calls.at(-1);

console.log(`calls: ${calls.length}
context sent (sum over calls): ${sum(context)}
  of which cache reads: ${sum((usage) => usage.cache_read_input_tokens ?? 0)}
output: ${sum((usage) => usage.output_tokens)}
final context: ${last ? context(last) : 0}

tool calls by name:`);
for (const [name, group] of [...Map.groupBy(uses.values(), (use) => use.name)].sort((a, b) => b[1].length - a[1].length)) {
  console.log(`  ${name}: ${group.length}`);
}
console.log("\nbiggest tool results (~tokens = chars/4):");
for (const { use, chars } of results.sort((a, b) => b.chars - a.chars).slice(0, Number(top))) {
  const { command, file_path, pattern, description } = use?.input ?? {};
  const summary = String(command ?? file_path ?? pattern ?? description ?? JSON.stringify(use?.input ?? {}));
  console.log(`  ${Math.floor(chars / 4)}\t${use?.name ?? "?"}\t${summary.replaceAll("\n", " ").slice(0, 100)}`);
}
