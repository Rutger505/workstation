import { $ } from "bun";
import { writeSystemFile } from "../lib/files.ts";
import { enable } from "../lib/units.ts";

// Same as archiso's, which archinstall's "Copy ISO network configuration" copies and its NetworkManager profile doesn't
const network = (match: string, metric: number) => `[Match]
${match}

[Link]
RequiredForOnline=routable

[Network]
DHCP=yes
MulticastDNS=yes

[DHCPv4]
RouteMetric=${metric}

[IPv6AcceptRA]
RouteMetric=${metric}
`;

// iwd only authenticates, systemd-networkd does DHCP on every link, systemd-resolved does DNS.
// NetworkManager from archinstall is removed through packages-removed.arch.lst; its still running process keeps the
// connection until the reboot, so nothing here is started now except resolved (fallback DNS until networkd hands it servers).
export default async function networkd(): Promise<void> {
  await writeSystemFile("/etc/systemd/network/20-ethernet.network", network("Name=en*\nName=eth*", 100));
  await writeSystemFile("/etc/systemd/network/20-wlan.network", network("Name=wl*", 600));
  enable("iwd.service", "systemd-networkd.service", "bluetooth.service");
  await $`sudo systemctl enable --now systemd-resolved.service`;
  await $`sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf`;
}
