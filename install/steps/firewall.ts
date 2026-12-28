import { $ } from "bun";

// Nothing in, everything out; optional groups open their ports on top
export default async function firewall(): Promise<void> {
  await $`sudo ufw default deny incoming`;
  await $`sudo ufw default allow outgoing`;
  await $`sudo ufw --force enable`;
  await $`sudo systemctl enable --now ufw.service`;
}
