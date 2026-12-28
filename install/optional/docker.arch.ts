import { $ } from "bun";

// Docker writes its own iptables rules, which skip ufw: published container ports would be open to everyone
export default async function ufwDocker(): Promise<void> {
  await $`sudo ufw-docker install`;
  await $`sudo ufw reload`;
}
