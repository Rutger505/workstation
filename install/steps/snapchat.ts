import { $ } from "bun";
import { repo } from "../../src/lib/paths.ts";

export default async function snapchat(): Promise<void> {
  await $`${repo}/bin/workstation-webapp-install Snapchat https://www.snapchat.com/web https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/snapchat.png`;
}
