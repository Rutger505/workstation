import { $ } from "bun";
import { output, succeeds } from "../../src/lib/shell.ts";

// Nothing in, everything out; optional groups open their ports on top
export default async function firewall(): Promise<void> {
  // One question instead of four commands: ufw takes a second each
  const status = await output($`sudo ufw status verbose`);
  const active = /^Status: active$/m.test(status) && /^Default: deny \(incoming\), allow \(outgoing\)/m.test(status);
  if (active && await succeeds($`systemctl is-enabled ufw.service`)) return;

  await $`sudo ufw default deny incoming`;
  await $`sudo ufw default allow outgoing`;
  await $`sudo ufw --force enable`;
  await $`sudo systemctl enable --now ufw.service`;
}
