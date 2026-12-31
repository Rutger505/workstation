#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Claude subscription limits (5h session, week) as bar JSON, from the endpoint behind Claude Code's /usage.
// Borrows Claude Code's OAuth token and lets Claude Code itself refresh an expired one: refresh tokens rotate, and it
// locks and saves them. Never refresh here, that would log Claude Code out.
// --refresh (click on the module): try now, or open the login when logged out. Nothing when never logged in.
import { mkdirSync } from "node:fs";
import { type Login, usageStatus } from "../lib/claude-usage.ts";
import { ageOf, readText } from "../lib/files.ts";
import { home, runtimeDir, stateDir } from "../lib/paths.ts";
import { launchApp } from "../lib/shell.ts";

const credentials = `${home}/.claude/.credentials.json`;
const cache = `${stateDir}/workstation/claude-usage.json`;
// The last attempt the server answered, whatever the answer; no answer (offline) is tried again on the next run
const tried = `${runtimeDir}/workstation-claude-usage.tried`;

const oauth = () => JSON.parse(readText(credentials) || "{}").claudeAiOauth;

function loginState(): Login {
  const { refreshToken, expiresAt = 0 } = oauth() ?? {};
  if (!refreshToken) return "loggedout";
  return expiresAt > Date.now() ? "valid" : "expired";
}

const request = (path: string, headers = {}) =>
  fetch(`https://api.anthropic.com${path}`, { headers, signal: AbortSignal.timeout(10_000) });

async function refresh(): Promise<void> {
  try {
    if (loginState() === "expired") {
      await request("/");
      // Refreshes the token first, never reaches the model. Not `claude auth status`: that only does so on a new config
      await Bun.spawn(["claude", "-p", "--no-session-persistence", "--strict-mcp-config", "--setting-sources", "", "/usage"],
        { stdio: ["ignore", "ignore", "ignore"], timeout: 60_000 }).exited;
    }
    if (loginState() === "valid") {
      const response = await request("/api/oauth/usage",
        { Authorization: `Bearer ${oauth().accessToken}`, "anthropic-beta": "oauth-2025-04-20" });
      if (response.ok) {
        mkdirSync(`${stateDir}/workstation`, { recursive: true });
        await Bun.write(cache, `${await response.text()}\n`);
      }
    }
    await Bun.write(tried, "\n");
  } catch {
    // Offline: the old numbers stay
  }
}

if (!oauth()) process.exit(0);

const force = process.argv[2] === "--refresh";
if (force && loginState() === "loggedout") launchApp("ghostty", "-e", "claude", "auth", "login");

// New credentials (login, refresh by a running Claude Code) end the wait
const due = ageOf(tried) >= 5 * 60_000 || ageOf(credentials) < ageOf(tried);
if (loginState() !== "loggedout" && (force || due)) await refresh();

const usage = readText(cache);
const status = usageStatus(loginState(), usage ? JSON.parse(usage) : null, ageOf(cache));
if (status) console.log(JSON.stringify(status));
