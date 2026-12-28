import { dataDir } from "../../src/lib/paths.ts";

// The portal reads the app ID from the systemd unit, so D-Bus activation must start kdeconnectd in its app unit too
export default async function kdeconnect(): Promise<void> {
  await Bun.write(`${dataDir}/dbus-1/services/org.kde.kdeconnect.service`, `[D-BUS Service]
Name=org.kde.kdeconnect
Exec=/usr/bin/kdeconnectd
SystemdService=app-org.kde.kdeconnect.daemon@autostart.service
`);
}
