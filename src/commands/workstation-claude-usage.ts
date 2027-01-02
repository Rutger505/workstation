#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Claude subscription limits (5h session, week) as bar JSON, from the endpoint behind Claude Code's /usage.
// Borrows Claude Code's OAuth token and lets Claude Code itself refresh an expired one: refresh tokens rotate, and it
// locks and saves them. Never refresh here, that would log Claude Code out.
// Warns only when Claude Code is logged out, everything else it retries silently. Nothing when never logged in.
import { mkdirSync } from "node:fs";
import { usageStatus } from "../lib/claude-usage.ts";
import { ageOf, readText } from "../lib/files.ts";
import { home, runtimeDir, stateDir } from "../lib/paths.ts";

const credentials = `${home}/.claude/.credentials.json`;
const cache = `${stateDir}/workstation/claude-usage.json`;
// The last attempt the server answered, whatever the answer; no answer (offline) is tried again on the next run
const tried = `${runtimeDir}/workstation-claude-usage.tried`;

const oauth = () => JSON.parse(readText(credentials) || "{}").claudeAiOauth;

// Claude Code empties a refresh token the server refused
const loggedOut = () => !oauth().refreshToken;

const request = (path: string, headers = {}) =>
  fetch(`https://api.anthropic.com${path}`, { headers, signal: AbortSignal.timeout(10_000) });

const requestUsage = () => request("/api/oauth/usage",
  { Authorization: `Bearer ${oauth().accessToken}`, "anthropic-beta": "oauth-2025-04-20" });

// Claude Code refreshes the token first, never reaches the model. Not `claude auth status`: that only does so on a new config
const refreshToken = () =>
  Bun.spawn(["claude", "-p", "--no-session-persistence", "--strict-mcp-config", "--setting-sources", "", "/usage"],
    { stdio: ["ignore", "ignore", "ignore"], timeout: 60_000 }).exited;

async function refresh(): Promise<void> {
  try {
    if ((oauth().expiresAt ?? 0) < Date.now()) {
      await request("/");
      await refreshToken();
    }
    let response = await requestUsage();
    if (response.status === 401) {
      await refreshToken();
      response = await requestUsage();
    }
    if (response.ok) {
      mkdirSync(`${stateDir}/workstation`, { recursive: true });
      await Bun.write(cache, `${await response.text()}\n`);
    }
    await Bun.write(tried, "\n");
  } catch {
    // Offline: the old numbers stay
  }
}

if (!oauth()) process.exit(0);

// New credentials (login, refresh by a running Claude Code) end the wait
const due = ageOf(tried) >= 5 * 60_000 || ageOf(credentials) < ageOf(tried);
if (due && !loggedOut()) await refresh();

const usage = readText(cache);
const status = usageStatus(loggedOut(), usage ? JSON.parse(usage) : null);
if (status) console.log(JSON.stringify(status));
