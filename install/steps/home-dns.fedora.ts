import { installFile } from "../lib/files.ts";

// Home DNS goes through AdGuard Home on the LAN, everywhere else the network's own DNS stays.
// Applied per activation (device modify), so leaving home falls back to the profile's DHCP DNS.
export default async function homeDns(): Promise<void> {
  await installFile("home-dns/workstation-home-network", "/usr/local/bin/workstation-home-network", 0o755);
  await installFile("home-dns/networkmanager-dispatcher", "/etc/NetworkManager/dispatcher.d/50-home-dns", 0o755);
}
