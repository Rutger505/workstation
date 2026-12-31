#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Claude subscription limits (5h session, week) as bar JSON, from the endpoint behind Claude Code's /usage.
// Borrows Claude Code's OAuth token but never refreshes it: refresh tokens rotate, so that would log Claude Code out.
// Nothing when not logged in or the token expired (Claude Code refreshes it on its next run).
import { rmSync } from "node:fs";
import { ageOf, readText } from "../lib/files.ts";
import { home, runtimeDir } from "../lib/paths.ts";

interface Limit {
  utilization?: number;
  resets_at?: string;
}

const cache = `${runtimeDir}/workstation-claude-usage.json`;

async function refreshCache(accessToken: string): Promise<void> {
  try {
    const response = await fetch("https://api.anthropic.com/api/oauth/usage", {
      headers: { Authorization: `Bearer ${accessToken}`, "anthropic-beta": "oauth-2025-04-20" },
      signal: AbortSignal.timeout(10_000),
    });
    // Refused (rate limit, outage): rewriting the old numbers postpones the next try like a success does
    await Bun.write(cache, `${response.ok ? await response.text() : readText(cache)}\n`);
  } catch {
    // Offline: the old numbers stay
  }
}

function describe(name: string, limit: Limit | null): { percent: number; line: string } {
  const percent = Math.round(limit?.utilization ?? 0);
  const resets = limit?.resets_at && new Date(limit.resets_at)
    .toLocaleString("en-GB", { weekday: "short", hour: "2-digit", minute: "2-digit" }).replace(",", "");
  return { percent, line: `${name} ${percent}%${resets ? `, resets ${resets}` : ""}` };
}

const credentials = readText(`${home}/.claude/.credentials.json`);
if (credentials === "") process.exit(0);

if (ageOf(cache) >= 5 * 60_000) {
  const { accessToken, expiresAt = 0 } = JSON.parse(credentials).claudeAiOauth ?? {};
  if (expiresAt < Date.now()) rmSync(cache, { force: true });
  else await refreshCache(accessToken);
}

const usage = readText(cache);
if (usage === "") process.exit(0);

const limits = JSON.parse(usage) as { five_hour: Limit | null; seven_day: Limit | null };
const session = describe("Session", limits.five_hour);
const week = describe("Week", limits.seven_day);
console.log(JSON.stringify({
  text: `󰚩 ${week.percent}%`,
  tooltip: `Claude usage\n${session.line}\n${week.line}`,
  class: Math.max(session.percent, week.percent) >= 90 ? "high" : "",
}));
