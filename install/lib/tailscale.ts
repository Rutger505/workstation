import { $ } from "bun";
import { isLaptop } from "../../src/lib/machine.ts";
import { run, succeeds } from "../../src/lib/shell.ts";
import { hasDisplay } from "./session.ts";

let ready: Promise<void> | undefined;

/** Shared by the optional groups that need the tailnet (tailscale, ssh-server, sunshine, workstation-connect) */
export function setupTailscale(): Promise<void> {
  ready ??= setup();
  return ready;
}

async function setup(): Promise<void> {
  await $`sudo systemctl enable --now tailscaled.service`;
  // login instead of up: up refuses once other groups set non-default flags
  if (!(await succeeds($`tailscale status`))) {
    // A TTY has no browser: approve the login on the phone instead
    await run`sudo tailscale login ${hasDisplay ? [] : ["--qr"]}`;
  }
  // The groups' tailscale set calls run without sudo. Only sticks once logged in.
  await $`sudo tailscale set --operator=${process.env.USER}`;
  // Tailscale's routing table is looked up before main, so an accepted LAN route sends a machine's own LAN
  // traffic through the subnet router. Only the laptop leaves home (tailscale.ts), the desktop never accepts it.
  if (!isLaptop()) await $`tailscale set --accept-routes=false`;
  // Tailscale's firewall rules drop all of 100.64.0.0/10 from other interfaces, which includes NetBird's DNS server
  // on this machine. ufw filters tailscale0 instead: the groups open their own ports.
  await $`tailscale set --netfilter-mode=off`;
}
