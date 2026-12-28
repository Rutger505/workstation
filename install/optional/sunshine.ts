import { $ } from "bun";
import { installFile } from "../lib/files.ts";
import { setupTailscale } from "../lib/tailscale.ts";
import { enableUser } from "../lib/units.ts";

const lan = "192.168.178.0/24";
const tcp = "47984,47989,48010";

export default async function sunshine(): Promise<void> {
  // The package ships the unit under its app id, sunshine.service is only an alias that exists once it is enabled
  enableUser("app-dev.lizardbyte.app.Sunshine.service");

  // On the tailnet itself, so Moonlight connects to the host directly instead of through the subnet router
  await setupTailscale();

  // Streaming is reachable from the home LAN and the tailnet, the web UI on 47990 stays local.
  // mDNS lets Moonlight find the host on the LAN.
  await $`sudo ufw allow from ${lan} to any port ${tcp} proto tcp comment sunshine`;
  await $`sudo ufw allow from ${lan} to any port 5353,47998:48000 proto udp comment sunshine`;
  await $`sudo ufw allow in on tailscale0 to any port ${tcp} proto tcp comment sunshine`;
  await $`sudo ufw allow in on tailscale0 to any port 47998:48000 proto udp comment sunshine`;

  // Sunshine sends each frame as a gigabit burst, the home upload is 30 Mbit/s and the router drops what doesn't
  // fit in its queue, so remote streams never get a full keyframe. Pace tailnet traffic below the upload instead.
  await installFile("sunshine/tailscale-pacing.rules", "/etc/udev/rules.d/90-tailscale-pacing.rules");
  await $`sudo tc qdisc replace dev tailscale0 root fq maxrate 25mbit`;
}
