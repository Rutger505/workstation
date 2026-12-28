#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Tailscale state as bar JSON, nothing when it isn't installed
import { $ } from "bun";
import { output } from "../lib/shell.ts";

interface Status {
  BackendState?: string;
  Self?: { HostName: string };
  Peer?: Record<string, { HostName: string; ExitNode: boolean }> | null;
}

if (!Bun.which("tailscale")) process.exit(0);
const status = JSON.parse(await output($`tailscale status --json`) || "{}") as Status;
const on = status.BackendState === "Running";
const exitNode = Object.values(status.Peer ?? {}).find((peer) => peer.ExitNode)?.HostName;
const lines = [`Tailscale: ${status.Self?.HostName}`, ...(exitNode ? [`Exit node: ${exitNode}`] : [])];
console.log(JSON.stringify({ text: "󰖂", class: on ? "on" : "off", tooltip: on ? lines.join("\n") : "Tailscale off" }));
