import { $ } from "bun";
import { isLaptop } from "../../src/lib/machine.ts";
import { setupTailscale } from "../lib/tailscale.ts";

export default async function tailscale(): Promise<void> {
  await setupTailscale();
  await $`tailscale set --accept-dns`;
  // Split DNS resolves homelab.rutgerpronk.com through AdGuard Home, the LAN route reaches it away from home.
  // Only on the laptop: lib/tailscale.ts explains why a machine at home must not accept it.
  if (isLaptop()) await $`tailscale set --accept-routes`;
}
