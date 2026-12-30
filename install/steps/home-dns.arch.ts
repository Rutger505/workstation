import { $ } from "bun";
import { installFile } from "../lib/files.ts";
import { enable } from "../lib/units.ts";

// Home DNS goes through AdGuard Home on the LAN, everywhere else the network's own DNS stays.
// The drop-in lives in /run and is checked on every routable link, so leaving home drops it again.
// The rocky VM runs this step on its own (homelab-infrastructure, role rocky), so it can't rely on anything install.sh does around it.
export default async function homeDns(): Promise<void> {
  await installFile("home-dns/workstation-home-network", "/usr/local/bin/workstation-home-network", 0o755);
  await installFile("home-dns/networkd-dispatcher", "/etc/networkd-dispatcher/routable.d/50-home-dns", 0o755);
  // At boot the link is often routable before the dispatcher runs, which then never sees that event
  if (await installFile("home-dns/startup-triggers.conf", "/etc/systemd/system/networkd-dispatcher.service.d/startup-triggers.conf")) {
    await $`sudo systemctl daemon-reload`;
  }
  enable("networkd-dispatcher.service");
}
