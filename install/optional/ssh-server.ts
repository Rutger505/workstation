import { $ } from "bun";
import { home } from "../../src/lib/paths.ts";
import { download } from "../lib/fetch.ts";
import { installFile } from "../lib/files.ts";
import { setupTailscale } from "../lib/tailscale.ts";
import { enable } from "../lib/units.ts";

export default async function sshServer(): Promise<void> {
  // Rewritten on every run, so keys added or removed on GitHub follow on the next install.sh
  await download("https://github.com/rutger505.keys", `${home}/.ssh/authorized_keys`, 0o600);
  await installFile("ssh-server/sshd.conf", "/etc/ssh/sshd_config.d/10-workstation.conf");

  // Open to the home LAN and the tailnet only
  await $`sudo ufw allow from 192.168.178.0/24 to any port 22 proto tcp comment ssh`;
  await $`sudo ufw allow in on tailscale0 to any port 22 proto tcp comment ssh`;

  // The ssh alias reaches this machine by its Tailscale name, whatever network or DHCP lease it is on
  await setupTailscale();

  enable("sshd.service");
  await $`sudo systemctl restart sshd.service`;
}
