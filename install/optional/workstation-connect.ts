import { existsSync } from "node:fs";
import { $ } from "bun";
import { configDir } from "../../src/lib/paths.ts";
import { download, fetchKey, fetchRelease } from "../lib/fetch.ts";
import { setupTailscale } from "../lib/tailscale.ts";
import { enableUser } from "../lib/units.ts";

const raw = "https://raw.githubusercontent.com/Rutger505/workstation-connect/main/laptop/dist";

export default async function workstationConnect(): Promise<void> {
  // Later updates go through workstation-connect update
  await fetchRelease("Rutger505/workstation-connect", "workstation-connect", `${process.env.CARGO_HOME}/bin/workstation-connect`);

  await download(`${raw}/workstation-connect.service`, `${configDir}/systemd/user/workstation-connect.service`);
  const config = `${configDir}/workstation-connect/config.toml`;
  if (!existsSync(config)) await download(`${raw}/config.example.toml`, config);

  // Without this key the daemon uploads no logs
  await fetchKey("workstation-connect log uploads", ".config/workstation-connect-logs/env", `${configDir}/workstation-connect/logs.env`);
  enableUser("workstation-connect.service");

  // The KDE Connect trackpad needs a RemoteDesktop portal, which xdg-desktop-portal-hyprland lacks.
  // The whitelist skips luminous' permission dialog for KDE Connect only.
  await Bun.write(`${configDir}/xdg-desktop-portal/hyprland-portals.conf`,
    "[preferred]\ndefault=hyprland;gtk\norg.freedesktop.impl.portal.RemoteDesktop=luminous\n");
  await Bun.write(`${configDir}/xdg-desktop-portal-luminous/whitelist.json`, '{"remote": ["org.kde.kdeconnect.daemon"]}\n');

  // KDE Connect over a shared LAN and over Tailscale (no shared LAN). Only paired devices get in (TLS).
  await setupTailscale();
  await $`sudo ufw allow 1714:1764/tcp comment kdeconnect`;
  await $`sudo ufw allow 1714:1764/udp comment kdeconnect`;
}
