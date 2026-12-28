import { isLaptop } from "../../src/lib/machine.ts";
import { writeSystemFile } from "../lib/files.ts";

export default async function wakeOnLan(): Promise<void> {
  if (isLaptop()) return;
  // A drop-in on 99-default.link, not an own .link: the first matching .link wins and would drop its naming policies
  await writeSystemFile("/etc/systemd/network/99-default.link.d/wake-on-lan.conf", "[Link]\nWakeOnLan=magic\n");
  // Fixed address next to the DHCP one, so whatever wakes it (zeroclaw VM) can check it's up; .181-.198 is outside AdGuard's DHCP pools
  await writeSystemFile("/etc/systemd/network/20-ethernet.network.d/static.conf", "[Network]\nAddress=192.168.178.190/24\n");
}
