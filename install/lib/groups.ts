import { $ } from "bun";

export async function addToGroup(group: string): Promise<void> {
  await $`sudo usermod -aG ${group} ${process.env.USER}`;
}
